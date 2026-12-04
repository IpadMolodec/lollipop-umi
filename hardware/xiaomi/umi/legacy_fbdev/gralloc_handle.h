#ifndef UMI_GRALLOC_HANDLE_H
#define UMI_GRALLOC_HANDLE_H

#include <cutils/native_handle.h>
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

static inline int umi_gralloc_handle_valid(const native_handle_t* h) {
    return h && h->version == sizeof(native_handle_t) &&
           h->numFds == 1 && h->numInts == UMI_HANDLE_NUM_INTS &&
           h->data[1 + UMI_HANDLE_MAGIC] == UMI_GRALLOC_HANDLE_MAGIC &&
           h->data[1 + UMI_HANDLE_WIDTH] > 0 &&
           h->data[1 + UMI_HANDLE_HEIGHT] > 0 &&
           h->data[1 + UMI_HANDLE_STRIDE] == h->data[1 + UMI_HANDLE_WIDTH] &&
           h->data[1 + UMI_HANDLE_SIZE] > 0 && h->data[0] >= 0 && (h->data[1 + UMI_HANDLE_FORMAT] == HAL_PIXEL_FORMAT_RGBA_8888 || h->data[1 + UMI_HANDLE_FORMAT] == HAL_PIXEL_FORMAT_RGB_565) && (uint64_t)h->data[1 + UMI_HANDLE_WIDTH] * (uint64_t)h->data[1 + UMI_HANDLE_HEIGHT] * (h->data[1 + UMI_HANDLE_FORMAT] == HAL_PIXEL_FORMAT_RGBA_8888 ? 4u : 2u) == (uint64_t)h->data[1 + UMI_HANDLE_SIZE];
}

#endif
