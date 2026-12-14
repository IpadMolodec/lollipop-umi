#include "fbdev_geometry.h"

#include <linux/fb.h>

#include <assert.h>
#include <stdint.h>
#include <stddef.h>

int main() {
    /* The DRM fbdev helper's standard 32-bit XRGB/ARGB layouts must be accepted. */
    struct fb_var_screeninfo xrgb = {};
    xrgb.bits_per_pixel = 32;
    xrgb.red.offset = 16; xrgb.red.length = 8;
    xrgb.green.offset = 8; xrgb.green.length = 8;
    xrgb.blue.offset = 0; xrgb.blue.length = 8;
    xrgb.transp.offset = 24; xrgb.transp.length = 8;
    assert(umi_fbdev_supports_32bpp_layout(&xrgb));

    xrgb.transp.length = 0;
    assert(umi_fbdev_supports_32bpp_layout(&xrgb));

    /* The existing RGBA byte-order layout remains supported too. */
    xrgb.red.offset = 0;
    xrgb.blue.offset = 16;
    xrgb.transp.offset = 24;
    xrgb.transp.length = 8;
    assert(umi_fbdev_supports_32bpp_layout(&xrgb));

    xrgb.green.offset = 0;
    assert(!umi_fbdev_supports_32bpp_layout(&xrgb));
    size_t origin = 0;
    size_t end = 0;

    /* 1080x2340, 32bpp, padded scanlines and a non-zero viewport offset. */
    assert(umi_fbdev_compute_bounds(
        1080, 2340, 1088, 2360, 4, 5, 32, 4352,
        4352ULL * 2360, &origin, &end) == 0);
    assert(origin == 5U * 4352U + 4U * 4U);
    assert(end == origin + 2339U * 4352U + 1080U * 4U);

    /* RGB565 with exact memory extent. */
    assert(umi_fbdev_compute_bounds(
        3, 2, 3, 2, 0, 0, 16, 6, 12, &origin, &end) == 0);
    assert(origin == 0 && end == 12);

    /* Reject short memory, bad virtual geometry and invalid pixel depth. */
    assert(umi_fbdev_compute_bounds(
        3, 2, 3, 2, 0, 0, 16, 6, 11, &origin, &end) != 0);
    assert(umi_fbdev_compute_bounds(
        4, 2, 3, 2, 0, 0, 16, 8, 16, &origin, &end) != 0);
    assert(umi_fbdev_compute_bounds(
        3, 2, 3, 2, 0, 0, 24, 9, 18, &origin, &end) != 0);
    assert(umi_fbdev_compute_bounds(
        3, 2, 3, 2, 1, 0, 16, 6, 12, &origin, &end) != 0);

    /* Exercise checked additions directly at the uint64_t boundary. */
    uint64_t sum = 0;
    assert(umi_fbdev_checked_add_u64(UINT64_MAX - 3, 3, &sum) == 0);
    assert(sum == UINT64_MAX);
    assert(umi_fbdev_checked_add_u64(UINT64_MAX - 3, 4, &sum) != 0);

    /* Large, internally consistent dimensions must still respect smem_len. */
    assert(umi_fbdev_compute_bounds(
        UINT32_MAX - 1, UINT32_MAX - 1,
        UINT32_MAX - 1, UINT32_MAX - 1,
        0, 0, 32, UINT32_MAX - 1,
        UINT64_MAX, &origin, &end) != 0);
    return 0;
}
