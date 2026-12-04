#include "gralloc_handle.h"

#include <hardware/gralloc.h>
#include <hardware/fb.h>
#include <hardware/hardware.h>
#include <system/graphics.h>
#include <cutils/ashmem.h>

#include <errno.h>
#include <limits.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>

extern "C" int umi_fbdev_open(const hw_module_t* module, const char* name,
                               hw_device_t** out_device);

namespace {

struct Mapping {
    const native_handle_t* handle;
    void* address;
    size_t size;
    unsigned int lock_count;
    bool write_locked;
    Mapping* next;
};

pthread_mutex_t g_lock = PTHREAD_MUTEX_INITIALIZER;
Mapping* g_mappings = NULL;

static Mapping* find_mapping_locked(const native_handle_t* handle) {
    for (Mapping* item = g_mappings; item; item = item->next)
        if (item->handle == handle) return item;
    return NULL;
}

static int checked_size(int width, int height, int format,
                        int* stride, size_t* size) {
    if (width <= 0 || height <= 0 || !stride || !size) return -EINVAL;
    size_t bpp;
    switch (format) {
        case HAL_PIXEL_FORMAT_RGBA_8888: bpp = 4; break;
        case HAL_PIXEL_FORMAT_RGB_565: bpp = 2; break;
        default: return -EINVAL;
    }
    if ((size_t)width > (size_t)INT_MAX / bpp) return -EOVERFLOW;
    const size_t row = (size_t)width * bpp;
    if ((size_t)height > (size_t)INT_MAX / row) return -EOVERFLOW;
    *stride = width;
    *size = row * (size_t)height;
    return 0;
}

static int map_handle_locked(const native_handle_t* handle) {
    if (find_mapping_locked(handle)) return 0;
    if (!umi_gralloc_handle_valid(handle)) return -EINVAL;
    const size_t size = (size_t)handle->data[1 + UMI_HANDLE_SIZE];
    const int region_size = ashmem_get_size_region(handle->data[0]);
    if (region_size < 0 || (size_t)region_size != size) return -EINVAL;
    void* address = mmap(NULL, size, PROT_READ | PROT_WRITE, MAP_SHARED,
                         handle->data[0], 0);
    if (address == MAP_FAILED) return -errno;
    Mapping* mapping = (Mapping*)calloc(1, sizeof(Mapping));
    if (!mapping) {
        munmap(address, size);
        return -ENOMEM;
    }
    mapping->handle = handle;
    mapping->address = address;
    mapping->size = size;
    mapping->next = g_mappings;
    g_mappings = mapping;
    return 0;
}

static int unmap_handle_locked(const native_handle_t* handle) {
    Mapping** link = &g_mappings;
    while (*link && (*link)->handle != handle) link = &(*link)->next;
    if (!*link) return -EINVAL;
    Mapping* mapping = *link;
    if (mapping->lock_count != 0) return -EBUSY;
    *link = mapping->next;
    munmap(mapping->address, mapping->size);
    free(mapping);
    return 0;
}

static int gralloc_register(const gralloc_module_t*, buffer_handle_t handle) {
    if (!umi_gralloc_handle_valid(handle)) return -EINVAL;
    pthread_mutex_lock(&g_lock);
    const int result = map_handle_locked(handle);
    pthread_mutex_unlock(&g_lock);
    return result;
}

static int gralloc_unregister(const gralloc_module_t*, buffer_handle_t handle) {
    if (!umi_gralloc_handle_valid(handle)) return -EINVAL;
    pthread_mutex_lock(&g_lock);
    const int result = unmap_handle_locked(handle);
    pthread_mutex_unlock(&g_lock);
    return result;
}

static int gralloc_lock(const gralloc_module_t*, buffer_handle_t handle,
                        int usage, int left, int top, int width, int height,
                        void** vaddr) {
    if (!vaddr || !umi_gralloc_handle_valid(handle)) return -EINVAL;
    *vaddr = NULL;
    const int allowed = GRALLOC_USAGE_SW_READ_MASK |
                        GRALLOC_USAGE_SW_WRITE_MASK |
                        GRALLOC_USAGE_HW_TEXTURE |
                        GRALLOC_USAGE_HW_RENDER |
                        GRALLOC_USAGE_HW_COMPOSER |
                        GRALLOC_USAGE_HW_FB;
    if (usage & ~allowed) return -EINVAL;

    const int alloc_usage = handle->data[1 + UMI_HANDLE_USAGE];
    const int cpu_backed = GRALLOC_USAGE_HW_TEXTURE |
                           GRALLOC_USAGE_HW_RENDER |
                           GRALLOC_USAGE_HW_COMPOSER |
                           GRALLOC_USAGE_HW_FB;
    if ((usage & GRALLOC_USAGE_SW_READ_MASK) &&
        !(alloc_usage & (GRALLOC_USAGE_SW_READ_MASK | cpu_backed)))
        return -EINVAL;
    if ((usage & GRALLOC_USAGE_SW_WRITE_MASK) &&
        !(alloc_usage & (GRALLOC_USAGE_SW_WRITE_MASK | cpu_backed)))
        return -EINVAL;

    const int buffer_width = handle->data[1 + UMI_HANDLE_WIDTH];
    const int buffer_height = handle->data[1 + UMI_HANDLE_HEIGHT];
    if (left < 0 || top < 0 || width <= 0 || height <= 0 ||
        left > buffer_width - width || top > buffer_height - height)
        return -EINVAL;

    pthread_mutex_lock(&g_lock);
    int result = map_handle_locked(handle);
    if (result == 0) {
        Mapping* mapping = find_mapping_locked(handle);
        const bool write_access =
                (usage & GRALLOC_USAGE_SW_WRITE_MASK) ||
                (usage & (GRALLOC_USAGE_HW_RENDER | GRALLOC_USAGE_HW_FB));
        if (mapping->lock_count != 0 &&
            (write_access || mapping->write_locked)) {
            result = -EBUSY;
        } else {
            ++mapping->lock_count;
            mapping->write_locked = write_access;
            *vaddr = mapping->address;
        }
    }
    pthread_mutex_unlock(&g_lock);
    return result;
}

static int gralloc_unlock(const gralloc_module_t*, buffer_handle_t handle) {
    if (!umi_gralloc_handle_valid(handle)) return -EINVAL;
    pthread_mutex_lock(&g_lock);
    Mapping* mapping = find_mapping_locked(handle);
    if (!mapping || mapping->lock_count == 0) {
        pthread_mutex_unlock(&g_lock);
        return -EINVAL;
    }
    --mapping->lock_count;
    if (mapping->lock_count == 0) mapping->write_locked = false;
    pthread_mutex_unlock(&g_lock);
    return 0;
}

static int alloc_close(hw_device_t* device) {
    free(device);
    return 0;
}

static int alloc_buffer(alloc_device_t*, int width, int height, int format,
                        int usage, buffer_handle_t* out_handle, int* out_stride) {
    if (!out_handle || !out_stride) return -EINVAL;
    *out_handle = NULL;
    *out_stride = 0;
    /* GPU-only, protected, camera and video allocations are not supported. */
    const int allowed = GRALLOC_USAGE_SW_READ_MASK |
                        GRALLOC_USAGE_SW_WRITE_MASK |
                        GRALLOC_USAGE_HW_TEXTURE |
                        GRALLOC_USAGE_HW_RENDER |
                        GRALLOC_USAGE_HW_COMPOSER |
                        GRALLOC_USAGE_HW_FB;
    if (usage & ~allowed) return -EINVAL;
    if (!(usage & allowed)) return -EINVAL;

    size_t size = 0;
    int stride = 0;
    const int result = checked_size(width, height, format, &stride, &size);
    if (result != 0) return result;
    char name[ASHMEM_NAME_LEN];
    snprintf(name, sizeof(name), "umi-gralloc-%dx%d", width, height);
    const int fd = ashmem_create_region(name, size);
    if (fd < 0) return -errno;

    native_handle_t* handle = native_handle_create(1, UMI_HANDLE_NUM_INTS);
    if (!handle) {
        close(fd);
        return -ENOMEM;
    }
    handle->data[0] = fd;
    handle->data[1 + UMI_HANDLE_MAGIC] = UMI_GRALLOC_HANDLE_MAGIC;
    handle->data[1 + UMI_HANDLE_WIDTH] = width;
    handle->data[1 + UMI_HANDLE_HEIGHT] = height;
    handle->data[1 + UMI_HANDLE_STRIDE] = stride;
    handle->data[1 + UMI_HANDLE_FORMAT] = format;
    handle->data[1 + UMI_HANDLE_USAGE] = usage;
    handle->data[1 + UMI_HANDLE_SIZE] = (int)size;
    *out_handle = handle;
    *out_stride = stride;
    return 0;
}

static int free_buffer(alloc_device_t*, buffer_handle_t handle) {
    if (!umi_gralloc_handle_valid(handle)) return -EINVAL;
    pthread_mutex_lock(&g_lock);
    Mapping* mapping = find_mapping_locked(handle);
    if (mapping && mapping->lock_count != 0) {
        pthread_mutex_unlock(&g_lock);
        return -EBUSY;
    }
    if (mapping) unmap_handle_locked(handle);
    pthread_mutex_unlock(&g_lock);
    native_handle_t* mutable_handle = const_cast<native_handle_t*>(handle);
    const int close_result = native_handle_close(mutable_handle);
    const int delete_result = native_handle_delete(mutable_handle);
    return close_result != 0 ? close_result : delete_result;
}

static void dump_alloc(alloc_device_t*, char* buffer, int length) {
    if (!buffer || length <= 0) return;
    snprintf(buffer, length, "umi-gralloc: ashmem CPU buffers (RGBA8888/RGB565)");
}

static int open_device(const hw_module_t* module, const char* name,
                       hw_device_t** out_device) {
    if (!name || !out_device) return -EINVAL;
    if (strcmp(name, GRALLOC_HARDWARE_FB0) == 0)
        return umi_fbdev_open(module, name, out_device);
    if (strcmp(name, GRALLOC_HARDWARE_GPU0) != 0) return -EINVAL;
    *out_device = NULL;
    alloc_device_t* device =
            (alloc_device_t*)calloc(1, sizeof(alloc_device_t));
    if (!device) return -ENOMEM;
    device->common.tag = HARDWARE_DEVICE_TAG;
    device->common.version = GRALLOC_DEVICE_API_VERSION_0_1;
    device->common.module = const_cast<hw_module_t*>(module);
    device->common.close = alloc_close;
    device->alloc = alloc_buffer;
    device->free = free_buffer;
    device->dump = dump_alloc;
    *out_device = &device->common;
    return 0;
}

static hw_module_methods_t g_methods = { open_device };

}  // namespace

extern "C" {
gralloc_module_t HAL_MODULE_INFO_SYM = {};
}

__attribute__((constructor))
static void initialize_gralloc_module() {
    HAL_MODULE_INFO_SYM.common.tag = HARDWARE_MODULE_TAG;
    HAL_MODULE_INFO_SYM.common.module_api_version = GRALLOC_MODULE_API_VERSION_0_1;
    HAL_MODULE_INFO_SYM.common.hal_api_version = HARDWARE_HAL_API_VERSION;
    HAL_MODULE_INFO_SYM.common.id = GRALLOC_HARDWARE_MODULE_ID;
    HAL_MODULE_INFO_SYM.common.name = "Xiaomi Mi 10 CPU gralloc";
    HAL_MODULE_INFO_SYM.common.author = "lollipop-umi";
    HAL_MODULE_INFO_SYM.common.methods = &g_methods;
    HAL_MODULE_INFO_SYM.registerBuffer = gralloc_register;
    HAL_MODULE_INFO_SYM.unregisterBuffer = gralloc_unregister;
    HAL_MODULE_INFO_SYM.lock = gralloc_lock;
    HAL_MODULE_INFO_SYM.unlock = gralloc_unlock;
}
