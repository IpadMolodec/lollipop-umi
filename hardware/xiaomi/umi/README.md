# Xiaomi Mi 10 legacy framebuffer path (Android 5.0)

Status: interface design only. This directory is deliberately not included in
PRODUCT_PACKAGES yet. There is no working HAL binary.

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

## Proposed first implementation

1. Start with a CPU-only gralloc allocator using shareable file-descriptor
   backed buffers and a stable native_handle layout.
2. Expose a framebuffer device that reads the actual fbdev geometry, stride,
   bitfields and memory size from kernel ioctls. Never hardcode 1080x2340 or
   assume a pixel byte order.
3. Present CPU-rendered buffers by converting supported pixel formats into
   the framebuffer's reported bitfield layout.
4. Implement conservative synchronization: wait for CPU writes to finish
   before posting; do not invent fence FDs. Return unsupported for usages and
   formats that cannot be handled safely.
5. Separately prove that the Android 5.0 software EGL/GLES path can render
   into buffers returned by this allocator. A gralloc module alone is not a
   complete SurfaceFlinger display path.
6. Only then add a legacy HWC module if the exact SurfaceFlinger path requires
   one. Do not wrap the modern QTI Composer HIDL service.

## Required invariants

- Buffer handles must be valid across Binder process boundaries.
- `registerBuffer`, `unregisterBuffer`, `lock`, `unlock`, allocation and
  freeing must agree on FD ownership and mapping lifetime.
- Framebuffer dimensions, virtual dimensions, stride, bpp and channel offsets
  must come from `FBIOGET_FSCREENINFO` / `FBIOGET_VSCREENINFO`.
- Reject unsupported pixel formats, protected buffers, camera/video usages,
  and GPU-only usage flags instead of pretending they work.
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
This directory is a design/implementation boundary, not a claim that the
adapter has been implemented or compiled.

## Implemented gralloc prototype

Added `legacy_fbdev/gralloc.cpp` and `gralloc_handle.h`, with a build target named `gralloc.umi`. The prototype uses Android ashmem-backed shared buffers and native handles containing one FD plus validated metadata. It currently supports RGBA8888 and RGB565, CPU mapping through `registerBuffer`/`lock`, and lock/unlock/unregister lifetime checks. The module is not added to `PRODUCT_PACKAGES` and is not yet a complete display solution.

Important limitations: this is a CPU-memory allocator, not a GPU allocator. It does not provide EGL/GLES, a framebuffer device, HWC, cache maintenance for GPU access, or fence synchronization. Its build target has not been compiled against the full Android 5.0 tree. Do not treat it as boot-ready.
