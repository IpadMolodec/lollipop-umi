# Graphics compatibility audit: Android 5.0 vs Xiaomi Mi 10

Date: 2026-12-04  
Scope: source-level comparison of the current Mi 10 device/vendor configuration with Android 5.0 graphics interfaces. No binaries have been built or run.

## Executive finding

The graphics stack is a major porting boundary, not a matter of copying modern vendor files into an Android 5.0 image.

The current SM8250 product packages modern Qualcomm display allocator/composer services and mapper 3.0/4.0 implementations. A separate Mi 10 vendor makefile also exposes the proprietary Adreno EGL/GLES libraries and QTI composer service. This gives us a more concrete blob inventory, but not a proven Lollipop-compatible stack.

## Confirmed from Mi 10 source trees

### Device product
Repository: https://github.com/xiaomi-sm8250-devs/android_device_xiaomi_umi

- `device.mk` inherits `device/xiaomi/sm8250-common/kona.mk`.
- Device product uses vendor blobs through `vendor/xiaomi/umi/umi-vendor.mk`.
- Screen dimensions are 1080 x 2340.
- Device-specific display calibration XML files are copied to vendor.

### SM8250 common product
Repository: https://github.com/LineageOS/android_device_xiaomi_sm8250-common

The common product packages:
- `vendor.qti.hardware.display.allocator-service`
- `vendor.qti.hardware.display.composer-service`
- `android.hardware.graphics.mapper@3.0-impl-qti-display`
- `android.hardware.graphics.mapper@4.0-impl-qti-display`

These are part of a modern Qualcomm display stack. The current product configuration is not a legacy Android 5.0 graphics configuration.

### Proprietary Mi 10 graphics inventory
A publicly indexed Mi 10 vendor makefile was inspected:
https://github.com/markakash/vendor_xiaomi_umi/blob/rippa-vendor/umi-vendor.mk

It lists the following proprietary components for both 32-bit and 64-bit vendor library locations where applicable:

- EGL: `libEGL_adreno.so`, `eglSubDriverAndroid.so`
- OpenGL ES: `libGLESv1_CM_adreno.so`, `libGLESv2_adreno.so`
- Qualcomm tools/runtime support: `libq3dtools_adreno.so`, `libq3dtools_esx.so`, `libadreno_utils.so`, `libgsl.so`
- Vulkan: `vulkan.adreno.so`
- Display service: `vendor.qti.hardware.display.composer-service`
- Display interface library: `vendor.qti.hardware.display.composer@3.0.so`
- Xiaomi display-feature service and related libraries.

Important limitation: this is a file-copy manifest, not the binary files themselves. It does not provide ELF dependency tables, exported symbols, Bionic compatibility, or proof that these blobs work with Android 5.0. It also does not by itself establish the exact gralloc/mapper implementation or prove that a legacy HWC module is available.

## Android graphics concepts relevant to this port

The graphics path has several distinct contracts:

1. **Gralloc / mapper** allocates graphics buffers and returns handles shared between processes.
2. **EGL and GLES** provide the userspace rendering path used by apps and SurfaceFlinger.
3. **SurfaceFlinger** coordinates composition.
4. **Hardware Composer (HWC)** optionally handles display composition and synchronization with display hardware.
5. **Kernel GPU/display drivers** provide memory, command submission, synchronization, and display interfaces.

A working GPU driver alone is not enough. The framework, gralloc, EGL/GLES driver, HWC, buffer-handle layout, pixel formats, and fence semantics must agree.

## Main compatibility risks

| Component | Current Mi 10 stack evidence | Lollipop requirement / concern | Assessment |
|---|---|---|---|
| Composer | QTI composer service and composer@3.0 | Legacy HWC module interface expected by old framework | Major adaptation required |
| Gralloc / mapper | Modern QTI mapper 3.0/4.0 in common product | Legacy gralloc HAL contract | Major adaptation required |
| EGL / GLES | Adreno proprietary libraries identified by filename | Must load against Lollipop linker, Bionic and framework expectations | Unknown, high risk |
| Vulkan | Adreno Vulkan library listed | Not required for Lollipop's basic graphics path | Not a bring-up priority |
| Buffer handles | Modern QTI allocator and mapper | Handle layout and usage flags must match all consumers | Unknown, high risk |
| Fences | Kernel has dma-fence/sync_file and KGSL fence source | Lollipop userspace fence behavior must match | Partial kernel support, userspace unknown |
| Panel/display | Device calibration XML and modern display services | Panel init, modes, brightness, vsync and display controls | Unknown, high risk |

## What is and is not proven

**Proven**
- The current device configuration uses modern QTI display allocator/composer services.
- It packages QTI mapper implementations at versions 3.0 and 4.0.
- A public Mi 10 vendor makefile lists Adreno EGL/GLES/Vulkan libraries and a QTI composer service/interface library.
- The graphics stack is integrated into the modern product configuration, not supplied as one isolated library.

**Not proven**
- Whether any stock Xiaomi userspace graphics binaries can run on Android 5.0.
- Whether a compatible Adreno 650 EGL/GLES driver exists for Lollipop's userspace ABI.
- Whether the legacy HWC and gralloc interfaces can be implemented by adapting existing open source components.
- Exact ELF dependencies, exported symbols, required Android linker symbols, and Bionic assumptions of the proprietary blobs.
- Whether the current kernel's fence and buffer interfaces match what a Lollipop graphics stack needs.

## Recommended implementation strategy

Do not start by copying modern vendor display libraries into the Lollipop system.

1. Obtain the exact stock Mi 10 graphics binaries and record their source firmware/build.
2. Inspect ELF architecture, dependencies, exported symbols, and Android/Bionic assumptions for each blob.
3. Compare those dependencies with the Android 5.0 linker, libc, libhardware, SurfaceFlinger, and graphics HAL APIs.
4. Determine whether the legacy HWC/gralloc side can be implemented as a thin adapter around compatible lower-level components.
5. Keep a software-rendering boot path as a diagnostic fallback only; it would not demonstrate Adreno acceleration.
6. Only claim hardware acceleration after EGL initialization, GLES rendering, buffer allocation, composition, and fence handling all pass on the target device.

## Sources

- Android graphics architecture: https://source.android.com/docs/core/graphics/architecture
- AOSP Hardware Composer implementation overview: https://source.android.com/docs/core/graphics/implement-hwc
- AOSP BufferQueue and Gralloc: https://source.android.google.cn/docs/core/graphics/arch-bq-gralloc
- Mi 10 device tree: https://github.com/xiaomi-sm8250-devs/android_device_xiaomi_umi
- SM8250 common device tree: https://github.com/LineageOS/android_device_xiaomi_sm8250-common
- Mi 10 proprietary vendor makefile: https://github.com/markakash/vendor_xiaomi_umi/blob/rippa-vendor/umi-vendor.mk

## Current conclusion

Graphics compatibility is **not solved**. The Adreno EGL/GLES filenames and modern QTI composer/mapper components are now identified at manifest level, but their binary ABI compatibility with Android 5.0 remains unknown. The project still needs a legacy graphics implementation or a carefully designed compatibility layer, plus a verified Adreno 650 userspace driver path.

No image has been built and no device partition has been modified.


## Legacy HWC boundary confirmed by AOSP interface history

Android 8.0 and later uses a HIDL Composer HAL for the binderized display-composition interface; AOSP explicitly describes it as replacing the legacy `hwcomposer2.h` path. The current Mi 10 vendor manifest lists `vendor.qti.hardware.display.composer-service` and `vendor.qti.hardware.display.composer@3.0.so`, whereas Lollipop predates HIDL and expects the older libhardware module model.

This confirms an architectural interface gap. It does not prove that the lower-level display driver is unusable: a new legacy HWC implementation could potentially call compatible kernel/display primitives, but it would need to be written and validated. The modern composer service itself is not a drop-in Lollipop HWC module.

AOSP also describes Gralloc as a distinct buffer allocation/handle contract. The exact modern mapper binaries have not been parsed, so the buffer ABI remains unverified.

References:
- https://source.android.com/docs/core/graphics/implement-hwc
- https://source.android.google.cn/docs/core/graphics/arch-bq-gralloc
