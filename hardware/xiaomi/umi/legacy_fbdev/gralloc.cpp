#define LOG_TAG "umi_gralloc"

#include "gralloc_handle.h"

#include <hardware/gralloc.h>
#include <hardware/hardware.h>
#include <system/graphics.h>
#include <cutils/ashmem.h>

#include <errno.h>
#include <limits.h>
#include <map>
#include <new>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>

namespace {

struct Mapping {
    void* address;
    size_t size;
    unsigned int lock_count;
    bool write_locked;
};

pthread_mutex_t g_lock = PTHREAD_MUTEX_INITIALIZER;
std::map<const native_handle_t*, Mapping> g_mappings;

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

static int map_handle_locked(const native_handle_t* h) {
    std::map<const native_handle_t*, Mapping>::iterator it = g_mappings.find(h);
    if (it != g_mappings.end()) return 0;
    if (!umi_gralloc_handle_valid(h)) return -EINVAL;

    const size_t size = (size_t)h->data[1 + UMI_HANDLE_SIZE];
    const int region_size = ashmem_get_size_region(h->data[0]);
    if (region_size < 0 || (size_t)region_size != size) return -EINVAL;
    void* address = mmap(NULL, size, PROT_READ | PROT_WRITE, MAP_SHARED,
                         h->data[0], 0);
    if (address == MAP_FAILED) return -errno;

    Mapping mapping = { address, size, 0, false };
    try {
        g_mappings.insert(std::make_pair(h, mapping));
    } catch (const std::bad_alloc&) {
        munmap(address, size);
        return -ENOMEM;
    }
    return 0;
}

static void unmap_handle_locked(const native_handle_t* h) {
    std::map<const native_handle_t*, Mapping>::iterator it = g_mappings.find(h);
    if (it == g_mappings.end()) return;
    munmap(it->second.address, it->second.size);
    g_mappings.erase(it);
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
    std::map<const native_handle_t*, Mapping>::iterator it = g_mappings.find(handle);
    if (it == g_mappings.end()) {
        pthread_mutex_unlock(&g_lock);
        return -EINVAL;
    }
    if (it->second.lock_count != 0) {
        pthread_mutex_unlock(&g_lock);
        return -EBUSY;
    }
    unmap_handle_locked(handle);
    pthread_mutex_unlock(&g_lock);
    return 0;
}

static int gralloc_lock(const gralloc_module_t*, buffer_handle_t handle,
                        int usage, int left, int top, int width, int height,
                        void** vaddr) {
    if (!vaddr || !umi_gralloc_handle_valid(handle)) return -EINVAL;
    *vaddr = NULL;

    const int alloc_usage = handle->data[1 + UMI_HANDLE_USAGE];
    const int cpu_backed_usage = GRALLOC_USAGE_HW_TEXTURE | GRALLOC_USAGE_HW_RENDER | GRALLOC_USAGE_HW_COMPOSER | GRALLOC_USAGE_HW_FB;
    if ((usage & GRALLOC_USAGE_SW_READ_MASK) && !(alloc_usage & (GRALLOC_USAGE_SW_READ_MASK | cpu_backed_usage))) return -EINVAL;
    if ((usage & GRALLOC_USAGE_SW_WRITE_MASK) && !(alloc_usage & (GRALLOC_USAGE_SW_WRITE_MASK | cpu_backed_usage))) return -EINVAL;

    const int bw = handle->data[1 + UMI_HANDLE_WIDTH];
    const int bh = handle->data[1 + UMI_HANDLE_HEIGHT];
    if (left < 0 || top < 0 || width <= 0 || height <= 0 ||
        left > bw - width || top > bh - height) return -EINVAL;

    pthread_mutex_lock(&g_lock);
    int result = map_handle_locked(handle);
    if (result == 0) {
        std::map<const native_handle_t*, Mapping>::iterator it =
                g_mappings.find(handle);
        const bool write_access = (usage & GRALLOC_USAGE_SW_WRITE_MASK) ||
                                  (usage & (GRALLOC_USAGE_HW_RENDER | GRALLOC_USAGE_HW_FB));
        if (it->second.lock_count != 0 &&
            (write_access || it->second.write_locked)) {
            result = -EBUSY;
        } else {
            ++it->second.lock_count;
            it->second.write_locked = write_access;
            *vaddr = it->second.address;
        }
    }
    pthread_mutex_unlock(&g_lock);
    return result;
}

static int gralloc_unlock(const gralloc_module_t*, buffer_handle_t handle) {
    if (!umi_gralloc_handle_valid(handle)) return -EINVAL;
    pthread_mutex_lock(&g_lock);
    std::map<const native_handle_t*, Mapping>::iterator it = g_mappings.find(handle);
    if (it == g_mappings.end() || it->second.lock_count == 0) {
        pthread_mutex_unlock(&g_lock);
        return -EINVAL;
    }
    --it->second.lock_count;
    if (it->second.lock_count == 0) it->second.write_locked = false;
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

    /* Only software-visible buffers are implemented in this first allocator. */
    const int allowed = GRALLOC_USAGE_SW_READ_MASK |
                        GRALLOC_USAGE_SW_WRITE_MASK |
                        GRALLOC_USAGE_HW_TEXTURE |
                        GRALLOC_USAGE_HW_RENDER |
                        GRALLOC_USAGE_HW_COMPOSER |
                        GRALLOC_USAGE_HW_FB;
    if (usage & ~allowed) return -EINVAL;
    const int cpu_backed_usage = GRALLOC_USAGE_HW_TEXTURE | GRALLOC_USAGE_HW_RENDER | GRALLOC_USAGE_HW_COMPOSER | GRALLOC_USAGE_HW_FB;
    if (!(usage & (GRALLOC_USAGE_SW_READ_MASK | GRALLOC_USAGE_SW_WRITE_MASK | cpu_backed_usage))) return -EINVAL;

    size_t size = 0;
    int stride = 0;
    int result = checked_size(width, height, format, &stride, &size);
    if (result != 0) return result;

    char name[ASHMEM_NAME_LEN];
    snprintf(name, sizeof(name), "umi-gralloc-%dx%d", width, height);
    const int fd = ashmem_create_region(name, size);
    if (fd < 0) return -errno;

    native_handle_t* h = native_handle_create(1, UMI_HANDLE_NUM_INTS);
    if (!h) {
        close(fd);
        return -ENOMEM;
    }
    h->data[0] = fd;
    h->data[1 + UMI_HANDLE_MAGIC] = UMI_GRALLOC_HANDLE_MAGIC;
    h->data[1 + UMI_HANDLE_WIDTH] = width;
    h->data[1 + UMI_HANDLE_HEIGHT] = height;
    h->data[1 + UMI_HANDLE_STRIDE] = stride;
    h->data[1 + UMI_HANDLE_FORMAT] = format;
    h->data[1 + UMI_HANDLE_USAGE] = usage;
    h->data[1 + UMI_HANDLE_SIZE] = (int)size;

    *out_handle = h;
    *out_stride = stride;
    return 0;
}

static int free_buffer(alloc_device_t*, buffer_handle_t handle) {
    if (!umi_gralloc_handle_valid(handle)) return -EINVAL;
    pthread_mutex_lock(&g_lock);
    std::map<const native_handle_t*, Mapping>::iterator it = g_mappings.find(handle);
    if (it != g_mappings.end() && it->second.lock_count != 0) {
        pthread_mutex_unlock(&g_lock);
        return -EBUSY;
    }
    unmap_handle_locked(handle);
    pthread_mutex_unlock(&g_lock);

    native_handle_t* h = const_cast<native_handle_t*>(handle);
    const int close_result = native_handle_close(h);
    const int delete_result = native_handle_delete(h);
    return close_result != 0 ? close_result : delete_result;
}

static void dump_alloc(alloc_device_t*, char* buffer, int length) {
    if (!buffer || length <= 0) return;
    snprintf(buffer, length, "umi-gralloc: ashmem CPU buffers (RGBA8888/RGB565)");
}

static int open_device(const hw_module_t* module, const char* name,
                       hw_device_t** out_device) {
    if (!name || !out_device || strcmp(name, GRALLOC_HARDWARE_GPU0) != 0)
        return -EINVAL;
    *out_device = NULL;

    alloc_device_t* dev = (alloc_device_t*)calloc(1, sizeof(alloc_device_t));
    if (!dev) return -ENOMEM;
    dev->common.tag = HARDWARE_DEVICE_TAG;
    dev->common.version = GRALLOC_DEVICE_API_VERSION_0_1;
    dev->common.module = const_cast<hw_module_t*>(module);
    dev->common.close = alloc_close;
    dev->alloc = alloc_buffer;
    dev->free = free_buffer;
    dev->dump = dump_alloc;
    *out_device = &dev->common;
    return 0;
}

static hw_module_methods_t g_methods = {
    open_device
};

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
