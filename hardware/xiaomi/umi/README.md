# Xiaomi Mi 10 legacy framebuffer path (Android 5.0)

Status: experimental source implementation. The gralloc module is not included
in `PRODUCT_PACKAGES`, has not been compiled against AOSP 5.0, and is not
device-tested. There is no working HAL binary or bootable image.

## Target architecture

The Android 5.0 source tag uses the legacy libhardware module model:

- gralloc module ID: `gralloc`
- allocation device ID: `gpu0`
- framebuffer device ID: `fb0`
- framebuffer interface: `framebuffer_device_t` from `hardware/fb.h`
- allocation and CPU mapping: `gralloc_module_t` + `alloc_device_t` from
  `hardware/gralloc.h`
- display composition: legacy SurfaceFlinger/EGL/HWC path, not Composer HIDL.

The Mi 10 mainline reference establishes a kernel display route (simpledrm
framebuffer for early output and DRM/MSM + DSI for the native panel path).
It does not establish that Android 5.0 can allocate or present buffers through
that route.

## Current implementation

The experimental `gralloc.umi` module now exposes both `gpu0` and `fb0`:

1. `gralloc.cpp` provides ashmem-backed CPU buffers and routes the `fb0`
   request to `fbdev_device.cpp`.
2. `fbdev_device.cpp` queries fixed and variable framebuffer metadata with
   `FBIOGET_FSCREENINFO` and `FBIOGET_VSCREENINFO`. It does not request a
   mode change or pan the display.
3. It rejects unsupported framebuffer types, channel layouts, geometry,
   offsets, and memory ranges before mapping the framebuffer.
4. `post()` accepts only full-screen `GRALLOC_USAGE_HW_FB` buffers whose
   format matches the detected framebuffer. RGBA8888 is converted using the
   checked CPU blitter; RGB565 is copied row-by-row while preserving line
   padding.
5. The copy is synchronous and the gralloc buffer is unlocked before
   `post()` returns. This avoids retaining a buffer after the copy, but does
   not provide hardware VSYNC scheduling or tear-free page flipping.

The module is intentionally not added to `PRODUCT_PACKAGES`. No framebuffer
mode, panel command sequence, kernel driver, or device partition is modified
by this source code.

## Required invariants and limitations

- Buffer handles must be valid across Binder process boundaries.
- `registerBuffer`, `unregisterBuffer`, `lock`, `unlock`, allocation and
  freeing must agree on FD ownership and mapping lifetime.
- Framebuffer dimensions, virtual dimensions, stride, bpp and channel offsets
  must come from the kernel ioctls, not hardcoded Mi 10 assumptions.
- Unsupported pixel formats, protected buffers, and camera/video usages must
  fail. Legacy `HW_TEXTURE`, `HW_RENDER`, and `HW_COMPOSER` usage bits may be
  passed by Lollipop's allocation path, but the returned ashmem buffers remain
  CPU-only. Accepting those flags does not provide GPU import or hardware
  composition; a software EGL/GLES path must be separately proven.
- The implementation supports only exact RGBA8888 and RGB565 bitfield layouts.
  Other layouts are rejected.
- The implementation is a CPU presentation prototype, not GPU acceleration.
  EGL/GLES, HWC, fences, cache maintenance for GPU access, and real VSYNC
  synchronization remain unresolved.
- Do not use the ABL simple-framebuffer memory as a permanent display target
  after the native DPU/DSI driver takes ownership unless the kernel confirms
  that the mapping remains valid.
- No partition writes are part of this work.

## Exact AOSP 5.0 headers audited

Pinned source tag: `android-5.0.0_r1`

- `hardware/libhardware/include/hardware/gralloc.h`
- `hardware/libhardware/include/hardware/fb.h`
- `hardware/libhardware/include/hardware/hardware.h`
- `hardware/libhardware/include/hardware/hwcomposer.h`

The headers confirm separate allocation and framebuffer-device interfaces.
CI now compiles all three HAL translation units into position-independent host
objects against these exact Android 5.0.0_r1 headers with
`-Wall -Wextra -Werror`, then links a host shared object with test stubs for
the five libcutils entry points. The RGBA8888 and RGB565 host pixel tests pass
under ASan/UBSan. This is a host-side ABI/header and link sanity check, not an
Android ARM64 binary: the stubs do not implement ashmem/native_handle behavior,
and the Android.mk target, real libcutils link, product packaging,
SurfaceFlinger integration, and device test remain incomplete.

## Validation still required

1. Complete a real Android ARM64 build/link of `gralloc.umi` using the
   Lollipop target toolchain and real target `libcutils`. Host object
   compilation and a stub-linked host shared object now pass.
2. Add host-side tests for framebuffer metadata validation, offsets, and
   overflowing geometry. Pixel-copy tests exist, but metadata validation is
   not yet covered.
3. Verify that the target kernel exposes a compatible `/dev/graphics/fb0`
   and the exact supported pixel bitfields without changing display mode.
4. Validate that Lollipop's software rendering path can allocate and render
   into these buffers.
5. Only then assess HWC requirements and SurfaceFlinger integration.

This is not boot-ready and must not be installed or tested on the phone yet.
