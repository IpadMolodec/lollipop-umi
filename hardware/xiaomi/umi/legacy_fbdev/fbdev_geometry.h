#ifndef UMI_FBDEV_GEOMETRY_H
#define UMI_FBDEV_GEOMETRY_H

#include <limits.h>
#include <stddef.h>
#include <stdint.h>
#include <linux/fb.h>

static inline int umi_fbdev_supports_32bpp_layout(
        const struct fb_var_screeninfo* var) {
    if (!var || var->bits_per_pixel != 32) return 0;

    const struct fb_bitfield* rgb[] = {
        &var->red, &var->green, &var->blue
    };
    uint64_t masks[3] = {0, 0, 0};
    for (size_t i = 0; i < 3; ++i) {
        const struct fb_bitfield* field = rgb[i];
        if (field->length != 8 || field->msb_right != 0 ||
            field->offset > 24)
            return 0;
        masks[i] = UINT64_C(0xff) << field->offset;
    }

    if ((masks[0] & masks[1]) || (masks[0] & masks[2]) ||
        (masks[1] & masks[2]))
        return 0;

    if (var->transp.length == 0) {
        if (var->transp.msb_right != 0 || var->transp.offset > 32)
            return 0;
    } else {
        if (var->transp.length != 8 || var->transp.msb_right != 0 ||
            var->transp.offset > 24)
            return 0;
        const uint64_t alpha_mask = UINT64_C(0xff) << var->transp.offset;
        if ((alpha_mask & masks[0]) || (alpha_mask & masks[1]) ||
            (alpha_mask & masks[2]))
            return 0;
    }

    return 1;
}


static inline int umi_fbdev_checked_add_u64(uint64_t a, uint64_t b,
                                             uint64_t* out) {
    if (!out || b > UINT64_MAX - a) return -1;
    *out = a + b;
    return 0;
}

/*
 * Validate a packed framebuffer viewport and calculate the byte offset of
 * its visible origin and the exclusive end of the last visible scanline.
 * Returns zero on success, -1 for invalid or unrepresentable geometry.
 */
static inline int umi_fbdev_compute_bounds(
        uint32_t xres, uint32_t yres,
        uint32_t xres_virtual, uint32_t yres_virtual,
        uint32_t xoffset, uint32_t yoffset,
        uint32_t bits_per_pixel, uint32_t line_length,
        uint64_t smem_len, size_t* visible_offset,
        size_t* visible_end) {
    if (!visible_offset || !visible_end || !xres || !yres ||
        !line_length || !smem_len ||
        (bits_per_pixel != 16 && bits_per_pixel != 32))
        return -1;

    const uint64_t bytes_per_pixel = bits_per_pixel / 8;
    if (xres_virtual < xres || yres_virtual < yres ||
        xoffset > xres_virtual - xres ||
        yoffset > yres_virtual - yres ||
        line_length % bytes_per_pixel != 0 ||
        (uint64_t)xres_virtual * bytes_per_pixel > line_length)
        return -1;

    const uint64_t row_offset = (uint64_t)yoffset * line_length;
    const uint64_t column_offset = (uint64_t)xoffset * bytes_per_pixel;
    uint64_t origin = 0;
    if (umi_fbdev_checked_add_u64(row_offset, column_offset, &origin) != 0)
        return -1;

    const uint64_t preceding_rows = (uint64_t)(yres - 1) * line_length;
    const uint64_t visible_row_bytes = (uint64_t)xres * bytes_per_pixel;
    uint64_t last_row = 0;
    uint64_t end = 0;
    if (umi_fbdev_checked_add_u64(origin, preceding_rows, &last_row) != 0 ||
        umi_fbdev_checked_add_u64(last_row, visible_row_bytes, &end) != 0)
        return -1;

    if (origin > smem_len || end > smem_len ||
        origin > SIZE_MAX || end > SIZE_MAX)
        return -1;

    *visible_offset = (size_t)origin;
    *visible_end = (size_t)end;
    return 0;
}

#endif
