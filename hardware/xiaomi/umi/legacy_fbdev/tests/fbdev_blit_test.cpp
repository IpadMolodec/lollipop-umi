#include "fbdev_blit.h"

#include <assert.h>
#include <stdint.h>
#include <string.h>

static struct fb_bitfield field(uint32_t offset, uint32_t length) {
    struct fb_bitfield f = {};
    f.offset = offset;
    f.length = length;
    return f;
}

int main() {
    /* RGBA input -> little-endian XRGB8888 memory (B,G,R,X). */
    const uint8_t rgba[] = {255, 0, 0, 255, 0, 255, 0, 255};
    uint8_t out32[8] = {};
    const struct fb_bitfield r32 = field(16, 8);
    const struct fb_bitfield g32 = field(8, 8);
    const struct fb_bitfield b32 = field(0, 8);
    const struct fb_bitfield a32 = field(24, 8);
    assert(umi_fbdev_blit_rgba8888(rgba, sizeof(rgba), 2, 1, 8,
        out32, sizeof(out32), 2, 1, 8, 32,
        &r32, &g32, &b32, &a32) == 0);
    const uint8_t expected32[] = {0, 0, 255, 255, 0, 255, 0, 255};
    assert(memcmp(out32, expected32, sizeof(out32)) == 0);

    /* RGB565 destination, including row padding. */
    uint8_t out16[6] = {0, 0, 0xCC, 0, 0xCC, 0xCC};
    const struct fb_bitfield r16 = field(11, 5);
    const struct fb_bitfield g16 = field(5, 6);
    const struct fb_bitfield b16 = field(0, 5);
    const struct fb_bitfield no_alpha = field(0, 0);
    assert(umi_fbdev_blit_rgba8888(rgba, sizeof(rgba), 2, 1, 8,
        out16, sizeof(out16), 2, 1, 6, 16,
        &r16, &g16, &b16, &no_alpha) == 0);
    uint16_t red = 0, green = 0;
    memcpy(&red, out16, 2);
    memcpy(&green, out16 + 2, 2);
    assert(red == 0xF800);
    assert(green == 0x07E0);
    assert(out16[4] == 0xCC && out16[5] == 0xCC);

    /* RGB565 input copy preserves destination row padding. */
    const uint8_t src16[] = {1, 2, 3, 4, 5, 6, 7, 8};
    uint8_t dst16[12];
    memset(dst16, 0xCC, sizeof(dst16));
    assert(umi_fbdev_copy_rgb565(src16, sizeof(src16), 2, 2, 4,
        dst16, sizeof(dst16), 6) == 0);
    const uint8_t expected16[] = {
        1, 2, 3, 4, 0xCC, 0xCC,
        5, 6, 7, 8, 0xCC, 0xCC
    };
    assert(memcmp(dst16, expected16, sizeof(dst16)) == 0);
    assert(umi_fbdev_copy_rgb565(src16, 7, 2, 2, 4,
        dst16, sizeof(dst16), 6) == -1);

    /* Reject size mismatch and overlapping channels. */
    assert(umi_fbdev_blit_rgba8888(rgba, 4, 2, 1, 8,
        out32, sizeof(out32), 2, 1, 8, 32,
        &r32, &g32, &b32, &a32) == -1);
    const struct fb_bitfield overlap = field(16, 8);
    assert(umi_fbdev_blit_rgba8888(rgba, sizeof(rgba), 2, 1, 8,
        out32, sizeof(out32), 2, 1, 8, 32,
        &r32, &overlap, &b32, &a32) == -1);
    return 0;
}
