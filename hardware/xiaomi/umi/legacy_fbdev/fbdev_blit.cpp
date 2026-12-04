#include "fbdev_blit.h"

#include <limits.h>
#include <string.h>

static int valid_field(const struct fb_bitfield* f, uint32_t bpp,
                       int required) {
    if (!f) return 0;
    if (f->msb_right != 0 || f->length > 8) return 0;
    if (required && f->length == 0) return 0;
    if (f->length == 0) return f->offset <= bpp;
    return f->offset < bpp && f->length <= bpp - f->offset;
}

static uint32_t pack_channel(uint8_t value, const struct fb_bitfield* f) {
    if (f->length == 0) return 0;
    const uint32_t max_value = (1u << f->length) - 1u;
    const uint32_t scaled = ((uint32_t)value * max_value + 127u) / 255u;
    return scaled << f->offset;
}

static int checked_mul_size(size_t a, size_t b, size_t* result) {
    if (!result || (b != 0 && a > SIZE_MAX / b)) return 0;
    *result = a * b;
    return 1;
}

static int range_fits(size_t size, size_t stride, uint32_t height,
                      size_t row_bytes) {
    if (height == 0) return 1;
    if (stride < row_bytes) return 0;
    if ((size_t)(height - 1u) > (SIZE_MAX - row_bytes) / stride)
        return 0;
    return (size_t)(height - 1u) * stride + row_bytes <= size;
}

extern "C" int umi_fbdev_copy_rgb565(
        const uint8_t* src, size_t src_size,
        uint32_t width, uint32_t height, size_t src_stride_bytes,
        uint8_t* dst, size_t dst_size, size_t dst_stride_bytes) {
    if (!src || !dst || width == 0 || height == 0)
        return -1;

    size_t row_bytes = 0;
    if (!checked_mul_size((size_t)width, 2u, &row_bytes))
        return -1;
    if (!range_fits(src_size, src_stride_bytes, height, row_bytes) ||
        !range_fits(dst_size, dst_stride_bytes, height, row_bytes))
        return -1;

    for (uint32_t y = 0; y < height; ++y) {
        memcpy(dst + (size_t)y * dst_stride_bytes,
               src + (size_t)y * src_stride_bytes, row_bytes);
    }
    return 0;
}

extern "C" int umi_fbdev_blit_rgba8888(
        const uint8_t* src, size_t src_size,
        uint32_t src_width, uint32_t src_height, size_t src_stride_bytes,
        uint8_t* dst, size_t dst_size,
        uint32_t dst_width, uint32_t dst_height, size_t dst_stride_bytes,
        uint32_t bits_per_pixel,
        const struct fb_bitfield* red,
        const struct fb_bitfield* green,
        const struct fb_bitfield* blue,
        const struct fb_bitfield* transp) {
    if (!src || !dst || !red || !green || !blue || !transp ||
        src_width == 0 || src_height == 0 ||
        src_width != dst_width || src_height != dst_height)
        return -1;

    if (bits_per_pixel != 16 && bits_per_pixel != 32) return -1;
    if (!valid_field(red, bits_per_pixel, 1) ||
        !valid_field(green, bits_per_pixel, 1) ||
        !valid_field(blue, bits_per_pixel, 1) ||
        !valid_field(transp, bits_per_pixel, 0))
        return -1;

    const size_t bytes_per_pixel = bits_per_pixel / 8u;
    size_t src_row = 0;
    size_t dst_row = 0;
    if (!checked_mul_size((size_t)src_width, 4u, &src_row) ||
        !checked_mul_size((size_t)dst_width, bytes_per_pixel, &dst_row))
        return -1;
    if (!range_fits(src_size, src_stride_bytes, src_height, src_row) ||
        !range_fits(dst_size, dst_stride_bytes, dst_height, dst_row))
        return -1;

    /* Reject overlapping channel fields rather than silently corrupt pixels. */
    const uint64_t rm = red->length ? (((uint64_t)1 << red->length) - 1) << red->offset : 0;
    const uint64_t gm = green->length ? (((uint64_t)1 << green->length) - 1) << green->offset : 0;
    const uint64_t bm = blue->length ? (((uint64_t)1 << blue->length) - 1) << blue->offset : 0;
    const uint64_t am = transp->length ? (((uint64_t)1 << transp->length) - 1) << transp->offset : 0;
    if ((rm & gm) || (rm & bm) || (gm & bm) ||
        (am & (rm | gm | bm)))
        return -1;

    for (uint32_t y = 0; y < src_height; ++y) {
        const uint8_t* s = src + (size_t)y * src_stride_bytes;
        uint8_t* d = dst + (size_t)y * dst_stride_bytes;
        for (uint32_t x = 0; x < src_width; ++x) {
            const uint8_t* p = s + (size_t)x * 4u;
            const uint32_t pixel =
                pack_channel(p[0], red) |
                pack_channel(p[1], green) |
                pack_channel(p[2], blue) |
                pack_channel(p[3], transp);
            if (bits_per_pixel == 16) {
                const uint16_t v = (uint16_t)pixel;
                memcpy(d + (size_t)x * 2u, &v, sizeof(v));
            } else {
                memcpy(d + (size_t)x * 4u, &pixel, sizeof(pixel));
            }
        }
    }
    return 0;
}
