/*
 * Minimal end-to-end framebuffer smoke test for the Mi 10 Lollipop port.
 *
 * This is an explicitly invoked diagnostic, not an init service. It opens
 * the product gralloc HAL, allocates a CPU-written framebuffer buffer, fills
 * it with color bars, and posts it through the fbdev HAL. It does not change
 * display mode, mount partitions, or write persistent storage.
 */

#include <hardware/fb.h>
#include <hardware/gralloc.h>
#include <hardware/hardware.h>
#include <system/graphics.h>

#include <errno.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

namespace {

struct Color {
    uint8_t r;
    uint8_t g;
    uint8_t b;
};

const Color kBars[] = {
    {255, 255, 255}, {255, 255, 0}, {0, 255, 255}, {0, 255, 0},
    {255, 0, 255}, {255, 0, 0}, {0, 0, 255}, {0, 0, 0},
};

static int open_hal_device(const hw_module_t* module, const char* id,
                           hw_device_t** device) {
    if (!module || !module->methods || !module->methods->open || !device)
        return -EINVAL;
    *device = NULL;
    return module->methods->open(module, id, device);
}

static void fill_rgba(uint8_t* pixels, int width, int height, int stride) {
    for (int y = 0; y < height; ++y) {
        uint32_t* row = reinterpret_cast<uint32_t*>(pixels) +
                        static_cast<size_t>(y) * stride;
        for (int x = 0; x < width; ++x) {
            const Color& c = kBars[(static_cast<uint64_t>(x) * 8) /
                                   static_cast<uint64_t>(width)];
            row[x] = 0xff000000u |
                     (static_cast<uint32_t>(c.b) << 16) |
                     (static_cast<uint32_t>(c.g) << 8) | c.r;
        }
    }
}

static void fill_rgb565(uint8_t* pixels, int width, int height, int stride) {
    for (int y = 0; y < height; ++y) {
        uint16_t* row = reinterpret_cast<uint16_t*>(pixels) +
                        static_cast<size_t>(y) * stride;
        for (int x = 0; x < width; ++x) {
            const Color& c = kBars[(static_cast<uint64_t>(x) * 8) /
                                   static_cast<uint64_t>(width)];
            row[x] = static_cast<uint16_t>(
                    ((c.r >> 3) << 11) |
                    ((c.g >> 2) << 5) |
                    (c.b >> 3));
        }
    }
}

}  // namespace

int main() {
    const hw_module_t* module = NULL;
    int result = hw_get_module(GRALLOC_HARDWARE_MODULE_ID, &module);
    if (result != 0 || !module) {
        fprintf(stderr, "umi-fbdev-smoke: gralloc module unavailable (%d)\n",
                result);
        return 1;
    }

    hw_device_t* alloc_common = NULL;
    result = open_hal_device(module, GRALLOC_HARDWARE_GPU0, &alloc_common);
    if (result != 0 || !alloc_common) {
        fprintf(stderr, "umi-fbdev-smoke: allocator open failed (%d)\n",
                result);
        return 2;
    }
    alloc_device_t* allocator =
            reinterpret_cast<alloc_device_t*>(alloc_common);

    hw_device_t* fb_common = NULL;
    result = open_hal_device(module, GRALLOC_HARDWARE_FB0, &fb_common);
    if (result != 0 || !fb_common) {
        fprintf(stderr, "umi-fbdev-smoke: framebuffer open failed (%d)\n",
                result);
        allocator->common.close(&allocator->common);
        return 3;
    }
    framebuffer_device_t* framebuffer =
            reinterpret_cast<framebuffer_device_t*>(fb_common);

    const int width = static_cast<int>(framebuffer->width);
    const int height = static_cast<int>(framebuffer->height);
    const int format = framebuffer->format;
    if (width <= 0 || height <= 0 ||
        (format != HAL_PIXEL_FORMAT_RGBA_8888 &&
         format != HAL_PIXEL_FORMAT_RGB_565)) {
        fprintf(stderr,
                "umi-fbdev-smoke: unsupported framebuffer %dx%d format=%d\n",
                width, height, format);
        framebuffer->common.close(&framebuffer->common);
        allocator->common.close(&allocator->common);
        return 4;
    }

    buffer_handle_t buffer = NULL;
    int stride = 0;
    const int usage = GRALLOC_USAGE_HW_FB | GRALLOC_USAGE_SW_WRITE_OFTEN;
    result = allocator->alloc(allocator, width, height, format, usage,
                              &buffer, &stride);
    if (result != 0 || !buffer) {
        fprintf(stderr, "umi-fbdev-smoke: buffer allocation failed (%d)\n",
                result);
        framebuffer->common.close(&framebuffer->common);
        allocator->common.close(&allocator->common);
        return 5;
    }

    gralloc_module_t* gralloc =
            reinterpret_cast<gralloc_module_t*>(
                    const_cast<hw_module_t*>(module));
    void* address = NULL;
    result = gralloc->lock(gralloc, buffer, GRALLOC_USAGE_SW_WRITE_OFTEN,
                           0, 0, width, height, &address);
    if (result == 0 && address) {
        if (format == HAL_PIXEL_FORMAT_RGBA_8888)
            fill_rgba(static_cast<uint8_t*>(address), width, height, stride);
        else
            fill_rgb565(static_cast<uint8_t*>(address), width, height, stride);
        result = gralloc->unlock(gralloc, buffer);
    } else if (result == 0) {
        result = -EINVAL;
        gralloc->unlock(gralloc, buffer);
    }

    if (result == 0) result = framebuffer->post(framebuffer, buffer);
    if (result == 0) {
        fprintf(stdout,
                "umi-fbdev-smoke: posted %dx%d format=%d stride=%d\n",
                width, height, format, stride);
    } else {
        fprintf(stderr, "umi-fbdev-smoke: render/post failed (%d)\n",
                result);
    }

    const int free_result = allocator->free(allocator, buffer);
    framebuffer->common.close(&framebuffer->common);
    allocator->common.close(&allocator->common);
    return result == 0 && free_result == 0 ? 0 : 6;
}
