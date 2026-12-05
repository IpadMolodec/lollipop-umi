#include "gralloc_handle.h"

#include <assert.h>
#include <limits.h>
#include <stdlib.h>

static native_handle_t* make_handle(int width, int height, int format,
                                    int size) {
    native_handle_t* h = static_cast<native_handle_t*>(
            calloc(1, sizeof(native_handle_t) +
                     (1 + UMI_HANDLE_NUM_INTS) * sizeof(int)));
    assert(h != NULL);
    h->version = sizeof(native_handle_t);
    h->numFds = 1;
    h->numInts = UMI_HANDLE_NUM_INTS;
    h->data[0] = 7;
    h->data[1 + UMI_HANDLE_MAGIC] = UMI_GRALLOC_HANDLE_MAGIC;
    h->data[1 + UMI_HANDLE_WIDTH] = width;
    h->data[1 + UMI_HANDLE_HEIGHT] = height;
    h->data[1 + UMI_HANDLE_STRIDE] = width;
    h->data[1 + UMI_HANDLE_FORMAT] = format;
    h->data[1 + UMI_HANDLE_USAGE] = 0;
    h->data[1 + UMI_HANDLE_SIZE] = size;
    return h;
}

int main() {
    // Exact window-buffer usage requested by Android 5.0 libagl/egl.cpp:
    // native_window_set_usage(SW_READ_OFTEN | SW_WRITE_OFTEN), followed by
    // gralloc_module_t::lock() with the same combined access flags.
    const int libagl_window_usage =
            GRALLOC_USAGE_SW_READ_OFTEN | GRALLOC_USAGE_SW_WRITE_OFTEN;
    assert(umi_gralloc_usage_supported(libagl_window_usage));
    assert(umi_gralloc_lock_usage_supported(libagl_window_usage));
    assert(umi_gralloc_allocation_allows_lock(
            libagl_window_usage, libagl_window_usage));
    assert(!umi_gralloc_usage_supported(
            libagl_window_usage | GRALLOC_USAGE_HW_COMPOSER));
    assert(umi_gralloc_usage_supported(GRALLOC_USAGE_SW_READ_OFTEN));
    assert(umi_gralloc_usage_supported(GRALLOC_USAGE_SW_WRITE_OFTEN));
    assert(umi_gralloc_usage_supported(GRALLOC_USAGE_HW_FB));
    assert(umi_gralloc_usage_supported(
            GRALLOC_USAGE_HW_FB | GRALLOC_USAGE_SW_READ_OFTEN));
    const int fb_target_usage = GRALLOC_USAGE_HW_FB |
            GRALLOC_USAGE_SW_READ_OFTEN | GRALLOC_USAGE_SW_WRITE_OFTEN;
    const int fb_target_lock = GRALLOC_USAGE_SW_READ_OFTEN |
            GRALLOC_USAGE_SW_WRITE_OFTEN;
    assert(umi_gralloc_usage_supported(fb_target_usage));
    assert(umi_gralloc_lock_usage_supported(fb_target_lock));
    assert(umi_gralloc_allocation_allows_lock(
            fb_target_usage, fb_target_lock));
    const int surfaceflinger_fb_usage = fb_target_usage |
            GRALLOC_USAGE_HW_RENDER | GRALLOC_USAGE_HW_COMPOSER;
    assert(umi_gralloc_usage_supported(surfaceflinger_fb_usage));
    assert(umi_gralloc_usage_supported(
            GRALLOC_USAGE_HW_FB | GRALLOC_USAGE_HW_RENDER |
            GRALLOC_USAGE_HW_COMPOSER));
    assert(!umi_gralloc_usage_supported(
            fb_target_usage | GRALLOC_USAGE_HW_TEXTURE));
    assert(!umi_gralloc_usage_supported(
            fb_target_usage | GRALLOC_USAGE_PROTECTED));
    assert(!umi_gralloc_usage_supported(GRALLOC_USAGE_HW_TEXTURE));
    assert(!umi_gralloc_usage_supported(GRALLOC_USAGE_HW_RENDER));
    assert(!umi_gralloc_usage_supported(GRALLOC_USAGE_HW_COMPOSER));
    assert(!umi_gralloc_usage_supported(
            GRALLOC_USAGE_HW_RENDER | GRALLOC_USAGE_HW_COMPOSER));
    assert(!umi_gralloc_usage_supported(0));

    assert(umi_gralloc_lock_usage_supported(0));
    assert(umi_gralloc_lock_usage_supported(GRALLOC_USAGE_SW_READ_OFTEN));
    assert(!umi_gralloc_lock_usage_supported(GRALLOC_USAGE_HW_FB));
    assert(!umi_gralloc_lock_usage_supported(GRALLOC_USAGE_HW_TEXTURE));

    assert(umi_gralloc_allocation_allows_lock(
            GRALLOC_USAGE_HW_FB, GRALLOC_USAGE_SW_READ_OFTEN));
    assert(umi_gralloc_allocation_allows_lock(
            GRALLOC_USAGE_HW_FB, GRALLOC_USAGE_SW_WRITE_OFTEN));
    assert(!umi_gralloc_allocation_allows_lock(
            GRALLOC_USAGE_SW_READ_OFTEN, GRALLOC_USAGE_SW_WRITE_OFTEN));
    assert(!umi_gralloc_allocation_allows_lock(
            GRALLOC_USAGE_SW_WRITE_OFTEN, GRALLOC_USAGE_SW_READ_OFTEN));

    native_handle_t* h = make_handle(
            2, 2, HAL_PIXEL_FORMAT_RGBA_8888, 16);
    assert(umi_gralloc_handle_valid(h));

    h->data[1 + UMI_HANDLE_SIZE] = 15;
    assert(!umi_gralloc_handle_valid(h));
    h->data[1 + UMI_HANDLE_SIZE] = 16;

    h->data[1 + UMI_HANDLE_STRIDE] = 3;
    assert(!umi_gralloc_handle_valid(h));
    h->data[1 + UMI_HANDLE_STRIDE] = 2;

    h->data[0] = -1;
    assert(!umi_gralloc_handle_valid(h));
    h->data[0] = 7;

    h->data[1 + UMI_HANDLE_FORMAT] = 0x7fffffff;
    assert(!umi_gralloc_handle_valid(h));
    h->data[1 + UMI_HANDLE_FORMAT] = HAL_PIXEL_FORMAT_RGBA_8888;

    h->data[1 + UMI_HANDLE_WIDTH] = 8192;
    h->data[1 + UMI_HANDLE_HEIGHT] = 131072;
    h->data[1 + UMI_HANDLE_STRIDE] = 8192;
    h->data[1 + UMI_HANDLE_SIZE] = INT_MAX;
    assert(!umi_gralloc_handle_valid(h));

    h->data[1 + UMI_HANDLE_WIDTH] = INT_MAX;
    h->data[1 + UMI_HANDLE_HEIGHT] = 1;
    h->data[1 + UMI_HANDLE_STRIDE] = INT_MAX;
    h->data[1 + UMI_HANDLE_SIZE] = INT_MAX;
    assert(!umi_gralloc_handle_valid(h));

    h->data[1 + UMI_HANDLE_WIDTH] = 2;
    h->data[1 + UMI_HANDLE_HEIGHT] = 2;
    h->data[1 + UMI_HANDLE_STRIDE] = 2;
    h->data[1 + UMI_HANDLE_SIZE] = 16;
    h->numInts = UMI_HANDLE_NUM_INTS - 1;
    assert(!umi_gralloc_handle_valid(h));
    h->numInts = UMI_HANDLE_NUM_INTS;
    h->version = 0;
    assert(!umi_gralloc_handle_valid(h));
    h->version = sizeof(native_handle_t);

    h->numFds = 0;
    assert(!umi_gralloc_handle_valid(h));
    h->numFds = 1;

    h->data[1 + UMI_HANDLE_FORMAT] = HAL_PIXEL_FORMAT_RGB_565;
    h->data[1 + UMI_HANDLE_WIDTH] = 3;
    h->data[1 + UMI_HANDLE_HEIGHT] = 2;
    h->data[1 + UMI_HANDLE_STRIDE] = 3;
    h->data[1 + UMI_HANDLE_SIZE] = 12;
    assert(umi_gralloc_handle_valid(h));

    free(h);
    return 0;
}
