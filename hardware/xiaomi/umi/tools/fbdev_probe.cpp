/*
 * Read-only framebuffer capability probe for Xiaomi Mi 10 bring-up.
 *
 * This does not write pixels, change modes, blank the display, or alter any
 * device state. It only opens the fbdev node read-only and issues GET ioctls.
 */
#include <errno.h>
#include <fcntl.h>
#include <linux/fb.h>
#include <stdio.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

static void print_bitfield(const char* name, const struct fb_bitfield& f) {
    printf("  %s: offset=%u length=%u msb_right=%u\n",
           name, f.offset, f.length, f.msb_right);
}

int main() {
    const char* paths[] = {"/dev/graphics/fb0", "/dev/fb0"};
    int fd = -1;
    const char* selected = NULL;

    for (size_t i = 0; i < sizeof(paths) / sizeof(paths[0]); ++i) {
        fd = open(paths[i], O_RDONLY | O_CLOEXEC);
        if (fd >= 0) {
            selected = paths[i];
            break;
        }
    }

    if (fd < 0) {
        fprintf(stderr, "No readable fbdev node: %s\n", strerror(errno));
        return 2;
    }

    struct fb_fix_screeninfo fix;
    struct fb_var_screeninfo var;
    memset(&fix, 0, sizeof(fix));
    memset(&var, 0, sizeof(var));

    if (ioctl(fd, FBIOGET_FSCREENINFO, &fix) < 0) {
        fprintf(stderr, "FBIOGET_FSCREENINFO failed: %s\n", strerror(errno));
        close(fd);
        return 3;
    }
    if (ioctl(fd, FBIOGET_VSCREENINFO, &var) < 0) {
        fprintf(stderr, "FBIOGET_VSCREENINFO failed: %s\n", strerror(errno));
        close(fd);
        return 4;
    }

    printf("device=%s\n", selected);
    printf("id=%.*s\n", (int)sizeof(fix.id), fix.id);
    printf("smem_start=0x%llx smem_len=%u\n",
           (unsigned long long)fix.smem_start, fix.smem_len);
    printf("type=%u visual=%u line_length=%u mmio_len=%u\n",
           fix.type, fix.visual, fix.line_length, fix.mmio_len);
    printf("resolution=%ux%u virtual=%ux%u offset=%u,%u\n",
           var.xres, var.yres, var.xres_virtual, var.yres_virtual,
           var.xoffset, var.yoffset);
    printf("bpp=%u grayscale=%u rotate=%u\n",
           var.bits_per_pixel, var.grayscale, var.rotate);
    print_bitfield("red", var.red);
    print_bitfield("green", var.green);
    print_bitfield("blue", var.blue);
    print_bitfield("transp", var.transp);

    close(fd);
    return 0;
}
