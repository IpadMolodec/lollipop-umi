#ifndef UMI_GRALLOC_HANDLE_H
#define UMI_GRALLOC_HANDLE_H

#include <cutils/native_handle.h>
#include <hardware/gralloc.h>
#include <limits.h>
#include <stddef.h>
#include <stdint.h>
#include <system/graphics.h>

#define UMI_GRALLOC_HANDLE_MAGIC 0x554D4947

enum {
    UMI_HANDLE_MAGIC = 0,
    UMI_HANDLE_WIDTH,
    UMI_HANDLE_HEIGHT,
    UMI_HANDLE_STRIDE,
    UMI_HANDLE_FORMAT,
    UMI_HANDLE_USAGE,
    UMI_HANDLE_SIZE,
    UMI_HANDLE_NUM_INTS
};

/*
 * This prototype is a CPU/ashmem allocator. HW_FB is supported because the
 * framebuffer HAL copies its contents to fb0. GPU texture/render and HWC
 * allocations must be rejected until a real GPU allocator/import path exists.
 */
static inline int umi_gralloc_usage_supported(int usage) {
    const int software = GRALLOC_USAGE_SW_READ_MASK |
                         GRALLOC_USAGE_SW_WRITE_MASK;
    const int framebuffer_compat = GRALLOC_USAGE_HW_FB |
                                   GRALLOC_USAGE_HW_RENDER |
                                   GRALLOC_USAGE_HW_COMPOSER;
    const int allowed = software | framebuffer_compat;
    if (usage == 0 || (usage & ~allowed) != 0) return 0;

    /*
     * SurfaceFlinger’s Lollipop FramebufferSurface requests HW_FB together
     * with HW_RENDER and HW_COMPOSER. This CPU allocator can satisfy that
     * legacy framebuffer-copy path, but must not advertise texture, protected
     * or standalone GPU allocations.
     */
    if ((usage & (GRALLOC_USAGE_HW_RENDER | GRALLOC_USAGE_HW_COMPOSER)) &&
        !(usage & GRALLOC_USAGE_HW_FB))
        return 0;
    return 1;
}

static inline int umi_gralloc_lock_usage_supported(int usage) {
    const int allowed = GRALLOC_USAGE_SW_READ_MASK |
                        GRALLOC_USAGE_SW_WRITE_MASK;
    return (usage & ~allowed) == 0;
}

static inline int umi_gralloc_allocation_allows_lock(int allocation_usage,
                                                       int lock_usage) {
    if ((lock_usage & GRALLOC_USAGE_SW_READ_MASK) &&
        !(allocation_usage & (GRALLOC_USAGE_SW_READ_MASK |
                             GRALLOC_USAGE_HW_FB)))
        return 0;
    if ((lock_usage & GRALLOC_USAGE_SW_WRITE_MASK) &&
        !(allocation_usage & (GRALLOC_USAGE_SW_WRITE_MASK |
                             GRALLOC_USAGE_HW_FB)))
        return 0;
    return 1;
}

/*
 * Validate both the native_handle envelope and the CPU buffer metadata.
 * The size field is an int in this ABI, so reject dimensions whose byte
 * count cannot be represented before doing the multiplication.
 */
static inline int umi_gralloc_handle_valid(const native_handle_t* h) {
    if (!h || h->version != (int)sizeof(native_handle_t) ||
        h->numFds != 1 || h->numInts != UMI_HANDLE_NUM_INTS ||
        h->data[0] < 0 ||
        h->data[1 + UMI_HANDLE_MAGIC] != UMI_GRALLOC_HANDLE_MAGIC)
        return 0;

    const int width = h->data[1 + UMI_HANDLE_WIDTH];
    const int height = h->data[1 + UMI_HANDLE_HEIGHT];
    const int stride = h->data[1 + UMI_HANDLE_STRIDE];
    const int format = h->data[1 + UMI_HANDLE_FORMAT];
    const int size = h->data[1 + UMI_HANDLE_SIZE];

    if (width <= 0 || height <= 0 || stride != width || size <= 0)
        return 0;

    int bytes_per_pixel;
    if (format == HAL_PIXEL_FORMAT_RGBA_8888) {
        bytes_per_pixel = 4;
    } else if (format == HAL_PIXEL_FORMAT_RGB_565) {
        bytes_per_pixel = 2;
    } else {
        return 0;
    }

    if (width > INT_MAX / bytes_per_pixel)
        return 0;
    const int row_bytes = width * bytes_per_pixel;
    if (height > INT_MAX / row_bytes)
        return 0;

    return row_bytes * height == size;
}

#endif
