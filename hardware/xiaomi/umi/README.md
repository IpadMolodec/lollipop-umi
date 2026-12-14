# Xiaomi Mi 10 legacy framebuffer path (Android 5.0)

Status: experimental source implementation. All three HAL translation units
now cross-compile to AArch64 ELF objects with the exact AOSP Android 5.0 GCC
4.9 toolchain and matching Bionic headers. They are not yet linked into a
working `gralloc.umi.so` and are not device-tested. An explicitly invoked
`umi-fbdev-smoke` diagnostic client exists in the source tree, but is
deliberately excluded from the default first-boot product package list.
There is no bootable image.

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

The `umi-fbdev-smoke` executable is available as an optional diagnostic
target but is deliberately excluded from the default `PRODUCT_PACKAGES`.
It is not registered as an init service and must be invoked manually only
after a reviewed diagnostic image has booted.
No framebuffer mode, panel command sequence, kernel driver, or device
partition is modified by this source code.

## Required invariants and limitations

- Buffer handles must be valid across Binder process boundaries.
- `registerBuffer`, `unregisterBuffer`, `lock`, `unlock`, allocation and
  freeing must agree on FD ownership and mapping lifetime.
- Framebuffer dimensions, virtual dimensions, stride, bpp and channel offsets
  must come from the kernel ioctls, not hardcoded Mi 10 assumptions.
- Unsupported pixel formats, protected buffers, camera/video usages, and
  `HW_TEXTURE` are rejected. The allocator accepts software read/write flags
  and `HW_FB`. For the legacy SurfaceFlinger framebuffer-target request it
  also accepts `HW_RENDER` and `HW_COMPOSER` only when `HW_FB` is present.
  Those compatibility bits do not provide GPU import or hardware composition:
  the buffers remain CPU-backed and are copied synchronously to fbdev.
- The 32-bit path accepts non-overlapping 8-bit RGB fields with optional 8-bit transparency, including DRM XRGB/ARGB8888 and RGBA byte order. The 16-bit path accepts RGB565.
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
CI passes host pixel tests and gralloc-handle metadata tests under
ASan/UBSan, exact-header host compilation plus a host shared-object link using
test stubs, and ARM64/ARMv7 cross-compilation of the HAL translation units
with the pinned AOSP Android 5.0 GCC prebuilts and matching Bionic headers.
CI run #101 produced ARM64 and ARMv7 gralloc ELF shared objects with
the expected `gralloc.umi.so` SONAME. CI run #103 then compiled the Android
5.0 `ashmem-dev.c` and `native_handle.c` sources for both target ABIs and
linked them as a focused `libcutils.so` subset. It linked the gralloc
objects against that subset and checked the ELF machine type, SONAME,
DT_NEEDED entry, and absence of unresolved Ashmem/Native Handle imports.
This is still not the complete platform `libcutils.so`: it contains only
the two required source files, and Bionic/liblog/C++ runtime imports remain
for the final AOSP link.

**Important boundary:** this focused job does not build the real Android
`libc.so`/`libcutils.so` platform libraries. The ELF link-shape check
intentionally leaves platform imports unresolved, so it is not proof that the
module will load on Android. The full AOSP Android.mk link, product packaging,
SurfaceFlinger integration, runtime framebuffer behavior, and device testing
remain incomplete.

## Explicit first-display smoke client

`fbdev_smoke.cpp` is a small target executable that exercises the complete
HAL posting chain without requiring SurfaceFlinger:

1. Resolve the product's `gralloc` module through `hw_get_module`.
2. Open the allocator (`gpu0`) and framebuffer (`fb0`) devices.
3. Allocate a full-screen `HW_FB | SW_WRITE_OFTEN` buffer using the detected
   framebuffer dimensions and format.
4. Draw eight color bars into the CPU-mapped buffer.
5. Post the buffer through `framebuffer_device_t::post`, then release the
   buffer and both devices.

The utility is deliberately not included in the default `PRODUCT_PACKAGES`
and is not an init service. It must not be launched
until the framebuffer HAL has been built into a reviewed test image and the
actual framebuffer device has been verified. A successful color-bar display
would validate the gralloc-to-fbdev presentation path only; it would not mean
Android framework, SurfaceFlinger, or Launcher2 has booted.

## Validation still required

1. Link a real Android ARM64 `gralloc.umi.so` using the Lollipop target
   toolchain and real target `libcutils`. All three HAL sources now compile to
   AArch64 objects; only host stub-linking has been done so far.
2. Extend framebuffer metadata tests to cover all supported bitfield layouts,
   virtual geometry and offset boundaries. Gralloc handle and allocation-size
   overflow tests now pass under ASan/UBSan.
3. Verify that the target kernel exposes a compatible `/dev/graphics/fb0`
   and the exact supported pixel bitfields without changing display mode.
4. Validate that Lollipop's software rendering path can allocate and render
   into these buffers.
5. Only then assess HWC requirements and SurfaceFlinger integration.

This is not boot-ready and must not be installed or tested on the phone yet.


## Latest safety correction: gralloc usage contract

The ashmem allocator no longer accepts `GRALLOC_USAGE_HW_TEXTURE`, `GRALLOC_USAGE_HW_RENDER`, or `GRALLOC_USAGE_HW_COMPOSER`. Those flags would imply GPU import or hardware composition that this implementation does not provide. It accepts software read/write usage and `GRALLOC_USAGE_HW_FB`, for buffers copied by the fbdev device. The lock interface accepts software access flags only and checks that the allocation usage permits the requested access.

This narrows the prototype's advertised capabilities instead of pretending that CPU ashmem is a GPU allocator. It still does not prove that the AOSP 5.0 SurfaceFlinger/EGL software path requests compatible usage flags.
