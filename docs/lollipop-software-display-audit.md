# Android 5.0 software display path audit

Date: 2026-12-04
AOSP baseline: `android-5.0.0_r1`

## Verified from exact AOSP source

- HWC1 does not require a physical HWC implementation when a framebuffer HAL is available. In `HWComposer::HWComposer`, the code loads the framebuffer HAL and then HWC. If there is no HWC (or it is older than HWC 1.1), a framebuffer device is mandatory; startup aborts only when both the usable HWC path and framebuffer device are absent. This makes the project's legacy fbdev HAL a valid candidate for the display-device side of the fallback, subject to runtime validation.
- `HWComposer::initCheck()` returns `NO_INIT` when `mHwc` is absent. This is not equivalent to a full display failure if the framebuffer device was opened successfully; SurfaceFlinger still needs its EGL/RenderEngine path.
- `RenderEngine::create` selects GLES 1.0, GLES 1.1, GLES 2.0, or GLES 3.0 based on the implementation's reported GL version. It constructs the corresponding RenderEngine class. Therefore a software GLES 1.x renderer is not automatically disqualified, but its advertised version and required entrypoints must match the selected engine.
- Exact Lollipop source builds the software renderer as module `libGLES_android` under the `egl` module-relative path. Its build includes `libagl/egl.cpp` and the software rasterizer sources.
- The EGL loader's automatic software-renderer special case is tied to the Android emulator check (`ro.kernel.qemu=1`, with GLES emulation status 0). A physical Mi 10 will not take that automatic branch. Normal physical-device lookup searches vendor/system EGL driver paths and skips `libGLES_android.so` during wildcard discovery.
- The project's framebuffer HAL opens and maps fb0 and presents CPU buffers by copying them to the mapped framebuffer. Its paired gralloc allocates ashmem-backed CPU buffers; it rejects standalone GPU/HWC allocation requests, while accepting the legacy `HW_RENDER`/`HW_COMPOSER` compatibility bits only when combined with `HW_FB` for framebuffer-target requests.

## Consequences

The current framebuffer/gralloc prototype is not yet a complete SurfaceFlinger graphics stack. It covers framebuffer presentation and CPU buffer storage only. The remaining integration must prove all of the following before claiming a usable display:

1. Select the Lollipop software renderer on a physical device without relying on emulator-only detection.
2. Confirm which EGL and GLES entrypoints are supplied by `libGLES_android` and how the EGL dispatcher loads them on ARM64.
3. Confirm the software renderer's required gralloc usage flags, buffer locking, pixel formats, and native-window behavior against this CPU-only allocator.
4. Ensure SurfaceFlinger requests only capabilities the software path truly supports; do not make the gralloc falsely advertise GPU or HWC support.
5. Confirm framebuffer format/stride and the no-HWC framebuffer fallback against the actual Mi 10 kernel's exported fbdev interface.

## Next implementation order

1. **Added:** `patches/frameworks-native/0001-umi-select-libagl-software-renderer.patch` adds a device-scoped `ro.umi.software_renderer=1` opt-in to the Lollipop EGL loader. GitHub Actions #30 and #31 successfully applied it to the exact `android-5.0.0_r1` source and checked the resulting loader code. The product property is configured in `aosp_umi.mk`; runtime selection remains unverified.
2. Build the exact AOSP software EGL/GLES module for ARM64 and inspect its exported symbols and undefined dependencies.
3. Build a minimal native-window/gralloc compatibility test for the actual libagl usage contract.
4. Integrate the SurfaceFlinger buffer-usage policy and framebuffer presentation path only after the preceding checks pass.
5. Keep the first device test limited to temporary `fastboot boot`; do not flash partitions.

## Validation boundary

The current GitHub Actions checks prove host tests, exact-header compilation, ARM64 object compilation of the framebuffer/gralloc prototype, and clean application of the EGL-loader patch to the exact Lollipop source. They do not prove a linked Android shared library, a complete AOSP build, a boot image, or successful display on the phone.


## Patch validation

The opt-in EGL-loader patch was checked with `git apply --check` and applied cleanly against the exact AOSP `android-5.0.0_r1` frameworks/native checkout in CI #30 and #31. The patch preserves default behavior unless `ro.umi.software_renderer=1` is set. The product now opts into the software-renderer property; this is product wiring only and does not prove that the renderer has been built or loaded on-device.


## libagl window-buffer contract validation

Exact `android-5.0.0_r1` source inspection of `opengl/libagl/egl.cpp` confirms:

- Window surfaces call `native_window_set_usage()` with `GRALLOC_USAGE_SW_READ_OFTEN | GRALLOC_USAGE_SW_WRITE_OFTEN`.
- The initial buffer lock and the `eglSwapBuffers()` lock use the same combined software read/write flags.
- Buffer locks call the gralloc module's `lock()` with the full buffer width and height; unlock calls the module's `unlock()`.
- Preserved-swap handling additionally locks the previous buffer with software-read-only usage.
- The project's CPU allocator accepts the combined read/write allocation and lock flags, supports read-only access to the prior buffer, and continues to reject GPU texture/render and HWC allocation flags.

A dedicated test for the exact combined libagl usage contract was added to `tests/gralloc_handle_test.cpp`. GitHub Actions #32 and #33 passed, including ASan/UBSan host tests, exact Android 5.0 header checks, and ARM64 object compilation.

## Remaining integration blockers

This validates the EGL window-buffer usage contract only. It does **not** make the complete SurfaceFlinger/application buffer path compatible:

- Stock Lollipop `Layer::getEffectiveUsage()` adds `GRALLOC_USAGE_HW_COMPOSER`; patch `0002-umi-software-layer-buffer-usage.patch` now omits that bit only when the UMI software-renderer property is enabled. The patch has been apply-checked against the exact AOSP tag, but the patched SurfaceFlinger has not been built into a complete system or run on-device.
- Application producers may request GPU texture/render usage, which the CPU allocator also correctly rejects.
- The software libagl path is GLES 1.x; app/HWUI software-rendering compatibility and Launcher2's actual rendering path still need source-level validation.
- No target `libGLES_android.so`, complete system image, or device boot has been produced.


## End-to-end software display patch set (2026-12-04)

Exact `android-5.0.0_r1` source inspection now confirms a viable GLES 1.0 composition route in principle:

- `libagl` advertises `OpenGL ES-CM 1.0`; SurfaceFlinger's RenderEngine factory selects `GLES10RenderEngine` for GLES 1.0.
- `libagl` implements `eglCreateImageKHR` for `EGL_NATIVE_BUFFER_ANDROID`. It validates native-buffer metadata and accepts RGBA8888, RGBX8888, RGB888, RGB565 and BGRA8888. Its texture path locks imported buffers with software-read usage.
- The software EGL window path uses `SW_READ_OFTEN | SW_WRITE_OFTEN`, matching the project's CPU allocator.
- Launcher2 is present at the exact Android 5.0.0_r1 tag. Its manifest originally forces hardware acceleration; a dedicated patch changes this to `false` so Launcher2 uses software Canvas rather than HWUI's GLES 2.0 context path.

### Applied patches

1. `patches/frameworks-native/0001-umi-select-libagl-software-renderer.patch`: opt-in physical-device selection of `libGLES_android` via `ro.umi.software_renderer=1`.
2. `patches/frameworks-native/0002-umi-software-layer-buffer-usage.patch`: omits `HW_COMPOSER` from layer consumer usage only in software-renderer mode.
3. `patches/frameworks-native/0003-umi-software-framebuffer-usage.patch`: in software mode, framebuffer target usage becomes `HW_FB | SW_READ_OFTEN | SW_WRITE_OFTEN`; normal HWC mode keeps the stock `HW_FB | HW_RENDER | HW_COMPOSER` flags.
4. `patches/launcher2/0001-disable-hwui-for-software-first-boot.patch`: disables Launcher2's manifest-level hardware acceleration.

A regression test now verifies the exact framebuffer-target allocation and lock combination `HW_FB | SW_READ_OFTEN | SW_WRITE_OFTEN`, and confirms unsupported GPU flags remain rejected.

GitHub Actions [#48](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47350972749) passed: all three frameworks/native patches and the Launcher2 patch applied to exact-tag source checkouts; framebuffer pixel, geometry, gralloc metadata tests, Android 5.0 HAL header checks, and ARM64 HAL object compilation all passed.

### Still not proven

- These patches were apply-checked, not compiled as part of a complete AOSP system build.
- The ARM64 framebuffer/gralloc checks still produce object files, not a final target `gralloc.umi.so` or `libGLES_android.so`.
- The product property `ro.umi.software_renderer=1` is now present in `aosp_umi.mk`; runtime selection remains unverified.
- SystemUI's hardware-acceleration requirements and the exact product package chain are under audit.
- No complete system image, boot image or phone boot exists. The first device test remains temporary `fastboot boot` only.


## Launcher2 and SystemUI first-boot configuration

- Verified the exact Android 5.0.0_r1 Launcher2 module declares `LOCAL_PACKAGE_NAME := Launcher2`. The UMI product now includes it explicitly with `PRODUCT_PACKAGES += Launcher2`.
- Launcher2 manifest hardware acceleration is disabled by the first-boot patch, allowing the app's normal View tree to use software Canvas.
- SystemUI's Android 5.0 manifest enabled hardware acceleration at the application level and on two activities. Patch `patches/frameworks-base/0001-disable-systemui-hwui-for-software-first-boot.patch` changes all three declarations to `false`.
- GitHub Actions [#49](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47351320202) verified the Launcher2 package module name and explicit product inclusion. CI [#51](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47351740819) successfully applied the SystemUI patch and passed the full existing host/sanitizer tests, Android 5.0 HAL header checks, and ARM64 HAL object compilation.

### Remaining SystemUI wallpaper question

The separate `SystemUI/ImageWallpaper.java` service explicitly requests an EGL context client version 2. Disabling manifest HWUI does not change this direct GLES2 path. CI #52 is checking whether Android 5.0's default wallpaper configuration starts this service during first boot. If it does, the minimal software boot needs a safe fallback (for example, no live wallpaper) or a CPU Canvas wallpaper engine. Do not treat wallpaper rendering as solved yet.


## CPU-only default wallpaper

The exact Android 5.0.0_r1 resources set `image_wallpaper_component` to `com.android.systemui/com.android.systemui.ImageWallpaper` by default. That service requests an EGL client context version 2 directly, bypassing the manifest HWUI setting. It would therefore remain a first-boot GLES2 dependency.

Patch `patches/frameworks-base/0002-umi-software-wallpaper-service.patch` adds a minimal `SoftwareWallpaper` service. It draws a solid black background through `SurfaceHolder.lockCanvas()`, registers the service in SystemUI, and changes `image_wallpaper_component` to the new service. The original GLES2 ImageWallpaper remains available but is no longer the default component.

CI [#55](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47352374872) passed the patch-application check and verified that the default component resolves to `SoftwareWallpaper` and that the implementation uses Canvas drawing without EGL/GLES calls.

## Next integration gate

The product already sets `ro.umi.software_renderer=1`. Source audits confirm that the SurfaceFlinger executable is 32-bit and the EGL loader therefore selects `/system/lib/egl/libGLES_android.so`; the UMI product declares both `gralloc.umi` and `libGLES_android`. CI has verified module declarations, package names, source patch application, and selected target compilation/link-shape checks. A complete AOSP product link, final package contents, runtime EGL loading, and device display remain unverified.


## Product wiring and ABI decision

Exact Android 5.0.0_r1 `services/surfaceflinger/Android.mk` sets `LOCAL_32_BIT_ONLY := true` for the `surfaceflinger` executable. Therefore the first-boot compositor uses the 32-bit EGL loader and resolves the software renderer at `/system/lib/egl/libGLES_android.so`. The libagl module declares `LOCAL_MODULE := libGLES_android` and `LOCAL_MODULE_RELATIVE_PATH := egl`.

The UMI product requests `Launcher2`, `gralloc.umi`, `libGLES_android`, SurfaceFlinger, and the explicitly audited software-graphics/runtime dependency set. Diagnostic probes remain excluded from the default first-boot package list.

It also sets:
- `ro.umi.software_renderer=1` to activate the software EGL, SurfaceFlinger layer-usage and framebuffer-target branches.
- `ro.hardware.gralloc=umi` to select `gralloc.umi.so`. Exact Android 5.0 `hardware.c` checks `ro.hardware.<class>` before its generic hardware variant keys, so this is the correct class-specific selector.

CI [#58](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47353039164) passed and verified the module paths, SurfaceFlinger 32-bit-only setting, and HAL class-specific property lookup. A separate ARMv7 cross-compile check has been added because SurfaceFlinger is 32-bit; the existing AArch64 compile alone is not sufficient for the runtime ABI.


## Secondary ABI compile validation

The exact Android 5.0 build configuration uses GCC 4.8 for the ARMv7 secondary ABI. The project CI now cross-compiles `gralloc.cpp`, `fbdev_device.cpp`, and `fbdev_blit.cpp` for `armv7-a-neon` with that compiler, in addition to the existing AArch64 compile. The resulting objects were verified as ELF32 ARM EABI5. CI [#61](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47353825741) passed the full test suite and both ARM64 and ARMv7 object builds.

Important boundary: these are target-architecture object files, not a linked target `gralloc.umi.so`. The CI's separate `gralloc.umi.host.so` is x86-64 and links test stubs; it is not a device artifact.
