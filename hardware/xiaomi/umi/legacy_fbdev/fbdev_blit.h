#ifndef UMI_FBDEV_BLIT_H
#define UMI_FBDEV_BLIT_H

#include <linux/fb.h>
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/*
 * Copy an RGBA8888 software-rendered image into a mapped Linux fbdev surface.
 *
 * Source bytes are R,G,B,A in that order. Destination layout is described by
 * FBIOGET_VSCREENINFO bitfields and FBIOGET_FSCREENINFO line_length.
 *
 * Returns 0 on success, -1 for invalid/unsupported layouts. No allocation,
 * ioctls, mode changes, or device writes outside the supplied mapping.
 */
int umi_fbdev_copy_rgb565(
        const uint8_t* src, size_t src_size,
        uint32_t width, uint32_t height, size_t src_stride_bytes,
        uint8_t* dst, size_t dst_size, size_t dst_stride_bytes);

int umi_fbdev_blit_rgba8888(
        const uint8_t* src, size_t src_size,
        uint32_t src_width, uint32_t src_height, size_t src_stride_bytes,
        uint8_t* dst, size_t dst_size,
        uint32_t dst_width, uint32_t dst_height, size_t dst_stride_bytes,
        uint32_t bits_per_pixel,
        const struct fb_bitfield* red,
        const struct fb_bitfield* green,
        const struct fb_bitfield* blue,
        const struct fb_bitfield* transp);

#ifdef __cplusplus
}
#endif

#endif
