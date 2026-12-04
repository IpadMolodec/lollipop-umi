# Graphics compatibility audit: Android 5.0 vs Xiaomi Mi 10

Date: 2026-12-04  
Scope: comparison of the current Mi 10 device/common product configuration with the Android graphics interfaces documented by AOSP. Source-level research only; no binaries have been built or run.

## Executive finding

The graphics stack is a major porting boundary, not a matter of copying the modern vendor files into an Android 5.0 image.

The current SM8250 common product explicitly packages:
- `vendor.qti.hardware.display.allocator-service`
- `vendor.qti.hardware.display.composer-service`
- `android.hardware.graphics.mapper@3.0-impl-qti-display`
- `android.hardware.graphics.mapper@4.0-impl-qti-display`

These are part of a modern Qualcomm display stack. The current product also inherits modern Qualcomm common configuration and a modern LineageOS base.

Android's graphics documentation describes the basic pipeline as BufferQueue/gralloc, SurfaceFlinger, Hardware Composer, and EGL/OpenGL ES. The modern composer service and mapper interfaces are not the same integration surface as the legacy HAL expected by Android 5.0. The Lollipop framework would need a compatible legacy-facing implementation or a substantial adaptation layer. The modern HIDL composer service cannot simply be assumed to load as a Lollipop HWC module.

## Confirmed from Mi 10 source trees

### Device product
Repository: https://github.com/xiaomi-sm8250-devs/android_device_xiaomi_umi

- `device.mk` inherits `device/xiaomi/sm8250-common/kona.mk`.
- Device product uses vendor blobs through `vendor/xiaomi/umi/umi-vendor.mk`.
- Screen dimensions are 1080 x 2340.
- Device-specific display calibration XML files are copied to vendor.

### SM8250 common product
Repository: https://github.com/LineageOS/android_device_xiaomi_sm8250-common

In `kona.mk`, the product packages the QTI display allocator and composer services and QTI mapper implementations 3.0 and 4.0. This is direct evidence that the currently maintained device configuration expects a newer display HAL stack.

The common board config also enables Qualcomm hardware support, targets platform `kona`, and includes modern partition, AVB, and VINTF configuration. Those details reinforce that the source tree is not a drop-in Lollipop device tree.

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
| Composer | QTI composer service in modern common product | Legacy HWC module interface expected by old framework | Major adaptation required |
| Gralloc / mapper | QTI mapper 3.0 and 4.0 implementations | Legacy gralloc HAL contract | Major adaptation required |
| EGL / GLES | Exact blob and ABI details not yet inventoried | Must load against Lollipop userspace and its EGL/SurfaceFlinger expectations | Unknown, high risk |
| Buffer handles | Modern QTI allocator and mapper | Handle layout and usage flags must match all consumers | Unknown, high risk |
| Fences | Kernel has dma-fence/sync_file and KGSL fence source | Lollipop userspace fence behavior must match | Partial kernel support, userspace unknown |
| Panel/display | Device calibration XML and modern display services | Panel init, modes, brightness, vsync and display controls | Unknown, high risk |

## What is and is not proven

**Proven**
- The current device configuration uses modern QTI display allocator/composer services.
- It packages QTI mapper implementations at versions 3.0 and 4.0.
- The display stack is integrated into the modern product configuration, not supplied as one isolated library.

**Not proven**
- Whether any stock Xiaomi userspace graphics binaries can run on Android 5.0.
- Whether a compatible Adreno 650 EGL/GLES driver exists for Lollipop's userspace ABI.
- Whether the legacy HWC and gralloc interfaces can be implemented by adapting existing open source components.
- Whether the current kernel's fence and buffer interfaces match what a Lollipop graphics stack needs.

## Recommended implementation strategy

Do not start by copying modern vendor display libraries into the Lollipop system.

1. Inventory the exact graphics-related proprietary blobs from the stock Mi 10 firmware: EGL, GLES, gralloc/mapper, composer, display, allocator, and dependent libraries.
2. Record ELF architecture, dependencies, exported symbols, and Android/Bionic assumptions for each blob.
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

## Current conclusion

Graphics compatibility is **not solved**. The modern QTI composer/mapper services create a clear HAL-generation mismatch with the old Android framework. This does not prove a port is impossible, but it means the project needs a legacy graphics implementation or a carefully designed compatibility layer, plus a verified Adreno 650 userspace driver path.

No image has been built and no device partition has been modified.
