#include "fbdev_blit.h"
#include "gralloc_handle.h"

#include <hardware/fb.h>
#include <hardware/gralloc.h>
#include <hardware/hardware.h>
#include <system/graphics.h>

#include <errno.h>
#include <limits.h>
#include <linux/fb.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <fcntl.h>
#include <unistd.h>

namespace {

struct FbdevContext {
    framebuffer_device_t device;
    int fd;
    uint8_t* mapping;
    size_t mapping_size;
    size_t visible_offset;
    struct fb_fix_screeninfo fix;
    struct fb_var_screeninfo var;
    gralloc_module_t* gralloc;
    pthread_mutex_t post_lock;
};

static bool field_is(const struct fb_bitfield& field,
                     uint32_t offset, uint32_t length) {
    return field.offset == offset && field.length == length &&
           field.msb_right == 0;
}

static int framebuffer_format(const struct fb_var_screeninfo& var) {
    if (var.bits_per_pixel == 32 &&
        field_is(var.red, 0, 8) &&
        field_is(var.green, 8, 8) &&
        field_is(var.blue, 16, 8) &&
        field_is(var.transp, 24, 8))
        return HAL_PIXEL_FORMAT_RGBA_8888;

    if (var.bits_per_pixel == 16 &&
        field_is(var.red, 11, 5) &&
        field_is(var.green, 5, 6) &&
        field_is(var.blue, 0, 5) &&
        var.transp.length == 0 && var.transp.msb_right == 0)
        return HAL_PIXEL_FORMAT_RGB_565;

    return -EINVAL;
}

static int validate_framebuffer(FbdevContext* ctx) {
    if (!ctx || ctx->fix.type != FB_TYPE_PACKED_PIXELS ||
        ctx->fix.visual != FB_VISUAL_TRUECOLOR ||
        ctx->var.grayscale != 0 || ctx->var.nonstd != 0 ||
        ctx->var.rotate != 0 || ctx->var.xres == 0 ||
        ctx->var.yres == 0 || ctx->var.xres > INT_MAX ||
        ctx->var.yres > INT_MAX || ctx->fix.smem_len == 0 ||
        ctx->fix.line_length == 0 ||
        ctx->fix.line_length > INT_MAX)
        return -EINVAL;

    const uint32_t bytes_per_pixel = ctx->var.bits_per_pixel / 8;
    if ((ctx->var.bits_per_pixel != 16 &&
         ctx->var.bits_per_pixel != 32) ||
        bytes_per_pixel == 0 ||
        ctx->var.xres_virtual < ctx->var.xres ||
        ctx->var.yres_virtual < ctx->var.yres ||
        ctx->var.xoffset > ctx->var.xres_virtual - ctx->var.xres ||
        ctx->var.yoffset > ctx->var.yres_virtual - ctx->var.yres)
        return -EINVAL;

    if ((uint64_t)ctx->var.xres_virtual * bytes_per_pixel >
        ctx->fix.line_length)
        return -EINVAL;

    if (framebuffer_format(ctx->var) < 0) return -EINVAL;

    const uint64_t row_offset =
            (uint64_t)ctx->var.yoffset * ctx->fix.line_length;
    const uint64_t column_offset =
            (uint64_t)ctx->var.xoffset * bytes_per_pixel;
    const uint64_t visible_offset = row_offset + column_offset;
    const uint64_t last_row_end =
            visible_offset +
            (uint64_t)(ctx->var.yres - 1) * ctx->fix.line_length +
            (uint64_t)ctx->var.xres * bytes_per_pixel;

    if (visible_offset > ctx->fix.smem_len ||
        last_row_end > ctx->fix.smem_len ||
        last_row_end < visible_offset)
        return -EINVAL;

    ctx->visible_offset = (size_t)visible_offset;
    return 0;
}

static int fbdev_close(hw_device_t* device) {
    if (!device) return -EINVAL;
    FbdevContext* ctx = reinterpret_cast<FbdevContext*>(device);
    if (ctx->mapping && ctx->mapping != MAP_FAILED)
        munmap(ctx->mapping, ctx->mapping_size);
    if (ctx->fd >= 0) close(ctx->fd);
    pthread_mutex_destroy(&ctx->post_lock);
    free(ctx);
    return 0;
}

static int fbdev_set_swap_interval(framebuffer_device_t*, int interval) {
    return interval == 1 ? 0 : -EINVAL;
}

static int fbdev_composition_complete(framebuffer_device_t*) {
    return 0;
}

static void fbdev_dump(framebuffer_device_t* device, char* buffer, int length) {
    if (!device || !buffer || length <= 0) return;
    FbdevContext* ctx = reinterpret_cast<FbdevContext*>(device);
    snprintf(buffer, length,
             "umi-fbdev: %ux%u, %u bpp, stride=%u, mapped=%zu",
             ctx->var.xres, ctx->var.yres, ctx->var.bits_per_pixel,
             ctx->fix.line_length, ctx->mapping_size);
}

static int fbdev_post(framebuffer_device_t* device, buffer_handle_t buffer) {
    if (!device || !buffer) return -EINVAL;
    FbdevContext* ctx = reinterpret_cast<FbdevContext*>(device);
    if (!umi_gralloc_handle_valid(buffer)) return -EINVAL;

    const int width = buffer->data[1 + UMI_HANDLE_WIDTH];
    const int height = buffer->data[1 + UMI_HANDLE_HEIGHT];
    const int format = buffer->data[1 + UMI_HANDLE_FORMAT];
    const int usage = buffer->data[1 + UMI_HANDLE_USAGE];
    const size_t source_size =
            (size_t)buffer->data[1 + UMI_HANDLE_SIZE];

    if (!(usage & GRALLOC_USAGE_HW_FB) ||
        format != ctx->device.format ||
        width != (int)ctx->var.xres ||
        height != (int)ctx->var.yres)
        return -EINVAL;

    void* pixels = NULL;
    int result = ctx->gralloc->lock(
            ctx->gralloc, buffer, GRALLOC_USAGE_SW_READ_OFTEN,
            0, 0, width, height, &pixels);
    if (result != 0) return result;
    if (!pixels) {
        ctx->gralloc->unlock(ctx->gralloc, buffer);
        return -EINVAL;
    }

    pthread_mutex_lock(&ctx->post_lock);
    uint8_t* destination = ctx->mapping + ctx->visible_offset;
    const size_t destination_size =
            ctx->mapping_size - ctx->visible_offset;
    if (format == HAL_PIXEL_FORMAT_RGBA_8888) {
        result = umi_fbdev_blit_rgba8888(
                static_cast<const uint8_t*>(pixels), source_size,
                (uint32_t)width, (uint32_t)height,
                (size_t)width * 4,
                destination, destination_size,
                ctx->var.xres, ctx->var.yres,
                ctx->fix.line_length, ctx->var.bits_per_pixel,
                &ctx->var.red, &ctx->var.green,
                &ctx->var.blue, &ctx->var.transp);
    } else if (format == HAL_PIXEL_FORMAT_RGB_565 &&
               ctx->var.bits_per_pixel == 16) {
        const size_t row_bytes = (size_t)width * 2;
        if (destination_size < row_bytes ||
            (size_t)height > source_size / row_bytes ||
            (size_t)(height - 1) >
                    (destination_size - row_bytes) / ctx->fix.line_length) {
            result = -EINVAL;
        } else {
            const uint8_t* source =
                    static_cast<const uint8_t*>(pixels);
            for (int y = 0; y < height; ++y) {
                memcpy(destination + (size_t)y * ctx->fix.line_length,
                       source + (size_t)y * row_bytes, row_bytes);
            }
            result = 0;
        }
    } else {
        result = -EINVAL;
    }
    pthread_mutex_unlock(&ctx->post_lock);

    const int unlock_result = ctx->gralloc->unlock(ctx->gralloc, buffer);
    return result != 0 ? -EINVAL : unlock_result;
}

static int open_fbdev(const hw_module_t* module, hw_device_t** out_device) {
    if (!module || !out_device) return -EINVAL;
    *out_device = NULL;

    int fd = open("/dev/graphics/fb0", O_RDWR | O_CLOEXEC);
    if (fd < 0) fd = open("/dev/fb0", O_RDWR | O_CLOEXEC);
    if (fd < 0) return -errno;

    FbdevContext* ctx =
            static_cast<FbdevContext*>(calloc(1, sizeof(FbdevContext)));
    if (!ctx) {
        close(fd);
        return -ENOMEM;
    }
    ctx->fd = fd;
    ctx->mapping = NULL;
    ctx->gralloc = reinterpret_cast<gralloc_module_t*>(
            const_cast<hw_module_t*>(module));
    pthread_mutex_init(&ctx->post_lock, NULL);

    int result = ioctl(fd, FBIOGET_FSCREENINFO, &ctx->fix) < 0
            ? -errno : 0;
    if (result == 0 &&
        ioctl(fd, FBIOGET_VSCREENINFO, &ctx->var) < 0)
        result = -errno;
    if (result == 0) result = validate_framebuffer(ctx);

    if (result == 0) {
        ctx->mapping_size = (size_t)ctx->fix.smem_len;
        ctx->mapping = static_cast<uint8_t*>(mmap(
                NULL, ctx->mapping_size, PROT_READ | PROT_WRITE,
                MAP_SHARED, fd, 0));
        if (ctx->mapping == MAP_FAILED) {
            ctx->mapping = NULL;
            result = -errno;
        }
    }

    if (result != 0) {
        fbdev_close(&ctx->device.common);
        return result;
    }

    framebuffer_device_t* dev = &ctx->device;
    dev->common.tag = HARDWARE_DEVICE_TAG;
    dev->common.version = 0;
    dev->common.module = const_cast<hw_module_t*>(module);
    dev->common.close = fbdev_close;

    const_cast<uint32_t&>(dev->flags) = 0;
    const_cast<uint32_t&>(dev->width) = ctx->var.xres;
    const_cast<uint32_t&>(dev->height) = ctx->var.yres;
    const_cast<int&>(dev->stride) =
            (int)(ctx->fix.line_length /
                  (ctx->var.bits_per_pixel / 8));
    const_cast<int&>(dev->format) = framebuffer_format(ctx->var);
    const_cast<float&>(dev->xdpi) = 0.0f;
    const_cast<float&>(dev->ydpi) = 0.0f;
    const_cast<float&>(dev->fps) = 0.0f;
    const_cast<int&>(dev->minSwapInterval) = 1;
    const_cast<int&>(dev->maxSwapInterval) = 1;
    const_cast<int&>(dev->numFramebuffers) = 1;

    dev->setSwapInterval = fbdev_set_swap_interval;
    dev->setUpdateRect = NULL;
    dev->post = fbdev_post;
    dev->compositionComplete = fbdev_composition_complete;
    dev->dump = fbdev_dump;
    dev->enableScreen = NULL;

    *out_device = &dev->common;
    return 0;
}

}  // namespace

extern "C" int umi_fbdev_open(const hw_module_t* module, const char* name,
                               hw_device_t** out_device) {
    if (!name || strcmp(name, GRALLOC_HARDWARE_FB0) != 0)
        return -EINVAL;
    return open_fbdev(module, out_device);
}
