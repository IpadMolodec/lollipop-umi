# Android 5.0 graphics HAL dependency map for Mi 10

Date: 2026-12-04  
Pinned AOSP source: `android-5.0.0_r1`

## Components required before Launcher2 can be visible

| Component | AOSP 5.0 contract | Current state | Work needed |
|---|---|---|---|
| Kernel display | fbdev or DRM/KMS presentation path | Same-device mainline project documents simpledrm and MSM DPU/DSI | Confirm selected runtime node, ownership and mode after kernel handoff |
| Gralloc module | `gralloc_module_t`, `alloc_device_t` | Not implemented | Shareable FD-backed handles, allocation, registration, CPU lock/unlock |
| Framebuffer device | `framebuffer_device_t` | Mainline simpledrm precedent only | Query fb geometry/bitfields, map memory, implement post and blank |
| EGL | EGL loader + a compatible EGL implementation | Not proven | Test software EGL from the exact AOSP tag with selected buffer format |
| GLES | GLES implementation compatible with Lollipop | Not proven | Prefer software renderer for first experiment; confirm available AOSP modules |
| HWC | Legacy libhardware HWC interface if selected by SurfaceFlinger | Not implemented | Inspect exact SurfaceFlinger fallback behavior; implement only if required |
| Sync | Fence semantics accepted by gralloc/HWC | Kernel sync_file exists; userspace contract unresolved | Begin with synchronous CPU path; do not fabricate fences |
| BufferQueue | Framework buffer transport and metadata | AOSP framework component exists | Ensure gralloc handles survive Binder transport and match consumer expectations |

## Critical distinction

The framebuffer HAL and gralloc allocator are related but separate interfaces.
A framebuffer device's `post()` consumes a buffer allocated with
`GRALLOC_USAGE_HW_FB`; it does not allocate the general GraphicBuffers used
by SurfaceFlinger. A framebuffer-only shim is therefore not a complete gralloc
implementation.

Likewise, a software renderer does not remove the need for gralloc. It still
needs compatible buffers and a valid way to present the composed frame.

## Chosen prototype boundary

The first adapter is intentionally CPU-only:

- no Adreno EGL blobs;
- no QTI Composer HIDL service;
- no camera/video/protected allocations;
- no asynchronous fence claims until a real sync implementation exists;
- no fixed assumption about framebuffer pixel format or stride.

The proposed implementation is documented in
[`hardware/xiaomi/umi/README.md`](../hardware/xiaomi/umi/README.md).
No HAL source has been compiled or integrated yet.

## Source evidence

AOSP Android 5.0.0_r1 headers:
- `hardware/libhardware/include/hardware/gralloc.h`
- `hardware/libhardware/include/hardware/fb.h`
- `hardware/libhardware/include/hardware/hardware.h`
- `hardware/libhardware/include/hardware/hwcomposer.h`

Same-device kernel display reference:
- https://github.com/colorgarden/umi-mainline
- https://github.com/colorgarden/umi-mainline/blob/main/docs/DISPLAY.md
- https://github.com/colorgarden/umi-mainline/blob/main/docs/TESTLOG.md

## CPU framebuffer conversion core

Added `hardware/xiaomi/umi/legacy_fbdev/fbdev_blit.cpp` and its header. This is a standalone pixel-conversion primitive, not yet wired to a gralloc/framebuffer HAL. It accepts RGBA8888 source pixels and converts to 16-bit or 32-bit fbdev layouts described by the kernel's channel bitfields. It checks dimensions, strides, buffer lengths, unsupported bitfields and overlapping channels before writing. Row padding is preserved.

Added `tests/fbdev_blit_test.cpp` and Android build targets. The host test was compiled locally with `g++ -std=c++11 -Wall -Wextra -Werror -fsanitize=address,undefined` and passed the RGBA-to-XRGB8888, RGBA-to-RGB565, row-padding, short-buffer and overlapping-channel cases. This validates only the conversion helper; it does not validate Android's build integration or device framebuffer behavior.

## SurfaceFlinger fallback requirement (Lollipop-era source)

The `LineageOS/android_frameworks_native` `cm-12.1` implementation of `HWComposer.cpp` was inspected as a close Lollipop-era reference. It attempts to open the gralloc module and its `fb0` device before HWC. If there is no HWC (or only HWC 1.0) and no framebuffer device, SurfaceFlinger aborts initialization. `FramebufferSurface.cpp` requests buffers with `GRALLOC_USAGE_HW_FB | GRALLOC_USAGE_HW_RENDER | GRALLOC_USAGE_HW_COMPOSER`. Therefore a framebuffer-only path still needs a gralloc allocator that supports the actual usage combination, not merely a working `/dev/fb0` probe. This is corroborating Lollipop-branch evidence, not asserted as an exact `android-5.0.0_r1` source checkout.

## Initial gralloc source implementation

A first source implementation now exists at `hardware/xiaomi/umi/legacy_fbdev/gralloc.cpp`:

- allocates shared ashmem regions and exports a native handle with one FD plus width, height, stride, format, usage and byte-size metadata;
- validates imported handle metadata and checks the ashmem region size before mapping;
- supports only `HAL_PIXEL_FORMAT_RGBA_8888` and `HAL_PIXEL_FORMAT_RGB_565`;
- implements the Android 5.0 gralloc module callbacks `registerBuffer`, `unregisterBuffer`, `lock`, `unlock`, plus `gpu0` allocation-device open/close;
- tracks mappings and rejects conflicting write locks or unregistration/free while locked.

The `gralloc.umi` shared-library build target is in `legacy_fbdev/Android.mk`. It is intentionally not added to the product packages. No full Android build or device test has been done. In particular, this allocator does not yet provide the framebuffer device required by the SurfaceFlinger fallback, nor does it implement GPU rendering, EGL/GLES, or sync fences.


## Exact Android 5.0 framebuffer HAL boundary

The exact AOSP android-5.0.0_r1 hardware/libhardware/include/hardware/fb.h was fetched and inspected. It defines a separate GRALLOC_HARDWARE_FB0 open path (fb0) and a framebuffer_device_t contract with:

- immutable display metadata: width, height, stride, format, DPI, FPS, swap interval and framebuffer count;
- setSwapInterval;
- post(buffer_handle_t), which must present an unlocked full-screen buffer allocated with GRALLOC_USAGE_HW_FB;
- compositionComplete, optional dump, and enableScreen.

The current gralloc.umi source opens only GRALLOC_HARDWARE_GPU0 (gpu0) and supplies an ashmem allocator plus register/unregister/lock/unlock. It does not open fb0, define a framebuffer_device_t, map /dev/graphics/fb0, or implement post(). The existing RGBA8888-to-fbdev blitter is only a conversion helper. Thus the current source cannot yet satisfy the legacy SurfaceFlinger framebuffer fallback, even if the kernel exposes fb0.

### Next implementation unit

Implement a separate framebuffer-device path in the same HAL module:
1. open fbdev read-only for initial discovery; query FBIOGET_FSCREENINFO and FBIOGET_VSCREENINFO;
2. validate geometry, pixel bitfields, line length and mapped memory size without changing display mode;
3. map the framebuffer only after validation;
4. implement post() for supported buffer formats and GRALLOC_USAGE_HW_FB, using the existing checked blitter and preserving row padding;
5. implement swap interval / screen blank callbacks conservatively, with no unsupported ioctl assumptions;
6. add host tests for format conversion and a compile-only test against the exact Android 5.0 headers;
7. only then connect the module's fb0 open route and add it to the product.

Do not claim this is a working display path until the exact HAL compiles and a real fbdev post is verified. HWC, EGL/GLES and fence support remain separate blockers.


## SurfaceFlinger framebuffer allocation usage compatibility

The CPU ashmem allocator now accepts the exact legacy framebuffer usage family HW_FB | HW_RENDER | HW_COMPOSER (optionally combined with software read/write bits). This is a compatibility allowance for the Lollipop framebuffer-copy path: the allocator still does not provide GPU textures, protected buffers or standalone GPU allocations. HW_RENDER and HW_COMPOSER are rejected unless HW_FB is also present. The gralloc handle test covers the accepted combination and rejects texture/protected and standalone render/composer requests.

This removes a known usage-mask mismatch, but does not prove that the complete SurfaceFlinger BufferQueue lifecycle or first display frame works on the phone.
