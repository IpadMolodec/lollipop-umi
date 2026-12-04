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


## Static ELF audit of actual Mi 10 vendor binaries

Date: 2026-12-04

The previous audit had only a vendor file manifest. This section adds a static inspection of actual ELF files from the public `AndroidBlobs/vendor_xiaomi_umi` repository, branch `qssi-user-10-QKQ1.191117.002-V11.0.5.0.QJBCNXM-release-keys`. This is a Xiaomi Mi 10 Android 10 vendor snapshot. It is not the same firmware package as the candidate Global V12.0.1.0.QJBMIXM image, so regional/build differences remain possible.

### Files inspected

| File | ELF class / machine | File size | SHA-1 blob ID |
|---|---|---:|---|
| [64-bit libEGL_adreno.so](https://github.com/AndroidBlobs/vendor_xiaomi_umi/blob/qssi-user-10-QKQ1.191117.002-V11.0.5.0.QJBCNXM-release-keys/proprietary/vendor/lib64/egl/libEGL_adreno.so) | ELF64 / AArch64 | 43,912 B | `727352b4e9ac3faa84d69de7e916b10ea42c2a44` |
| [64-bit libGLESv2_adreno.so](https://github.com/AndroidBlobs/vendor_xiaomi_umi/blob/qssi-user-10-QKQ1.191117.002-V11.0.5.0.QJBCNXM-release-keys/proprietary/vendor/lib64/egl/libGLESv2_adreno.so) | ELF64 / AArch64 | 4,161,992 B | `8599aee1e6d0204c55e1f778d2c4f41e88bb828c` |
| [32-bit libEGL_adreno.so](https://github.com/AndroidBlobs/vendor_xiaomi_umi/blob/qssi-user-10-QKQ1.191117.002-V11.0.5.0.QJBCNXM-release-keys/proprietary/vendor/lib/egl/libEGL_adreno.so) | ELF32 / ARM | 38,896 B | Retrieved from same branch |
| [32-bit libGLESv2_adreno.so](https://github.com/AndroidBlobs/vendor_xiaomi_umi/blob/qssi-user-10-QKQ1.191117.002-V11.0.5.0.QJBCNXM-release-keys/proprietary/vendor/lib/egl/libGLESv2_adreno.so) | ELF32 / ARM | 3,027,172 B | Retrieved from same branch |
| [64-bit eglSubDriverAndroid.so](https://github.com/AndroidBlobs/vendor_xiaomi_umi/blob/qssi-user-10-QKQ1.191117.002-V11.0.5.0.QJBCNXM-release-keys/proprietary/vendor/lib64/egl/eglSubDriverAndroid.so) | ELF64 / AArch64 | 75,280 B | `5295551b23b94c08e9b11d97b441070d719f40e1` |
| [64-bit libgsl.so](https://github.com/AndroidBlobs/vendor_xiaomi_umi/blob/qssi-user-10-QKQ1.191117.002-V11.0.5.0.QJBCNXM-release-keys/proprietary/vendor/lib64/libgsl.so) | ELF64 / AArch64 | 1,370,776 B | `c7612f519ecb4078406a8a43eced4385d18a03a5` |
| [64-bit libllvm-glnext.so](https://github.com/AndroidBlobs/vendor_xiaomi_umi/blob/qssi-user-10-QKQ1.191117.002-V11.0.5.0.QJBCNXM-release-keys/proprietary/vendor/lib64/libllvm-glnext.so) | ELF64 / AArch64 | 15,748,672 B | `fe89ac28a7922b457caeb97b76d1da4f7da086ab` |

### Confirmed Android 5.0 dynamic-linker blocker

All five 64-bit files inspected (`libEGL_adreno.so`, `libGLESv2_adreno.so`, `eglSubDriverAndroid.so`, `libgsl.so`, and `libllvm-glnext.so`) contain `DT_GNU_HASH` and do **not** contain the older SysV `DT_HASH` entry.

The exact AOSP Android 5.0.0_r1 linker source only handles `DT_HASH` in its dynamic-tag switch and later rejects an object when `nbucket == 0`, with the explicit error that the library may have been built using `--hash-style=gnu`. See [AOSP android-5.0.0_r1 linker.cpp, DT_HASH handling](https://github.com/aosp-mirror/platform_bionic/blob/android-5.0.0_r1/linker/linker.cpp#L1713) and [the mandatory hash-table check](https://github.com/aosp-mirror/platform_bionic/blob/android-5.0.0_r1/linker/linker.cpp#L1893).

This is a concrete static incompatibility: the unmodified Android 10 Adreno binaries cannot pass the stock Android 5.0 dynamic linker's required hash-table check. This conclusion is about the inspected vendor snapshot and the stock Lollipop linker; it does not prove that the binaries are unusable after a deliberate linker/ELF compatibility change.

### Confirmed newer graphics-framework dependencies

The inspected 64-bit `eglSubDriverAndroid.so` has direct dependencies on:

- `vendor.qti.hardware.display.mapper@2.0.so`
- `android.hardware.graphics.mapper@2.0.so`
- `vendor.qti.hardware.display.mapper@3.0.so`
- `android.hardware.graphics.mapper@3.0.so`
- `vendor.qti.hardware.display.mapperextensions@1.1.so`
- `libhidlbase.so`

This ties the subdriver to the newer HIDL mapper stack. Android 5.0 predates HIDL, so these dependencies are not satisfied by a stock Lollipop userspace. A compatibility design would have to replace or bridge this mapper interaction; merely adding the missing hash table would not solve the complete graphics stack.

The 64-bit EGL library also needs `libadreno_utils.so`, `libgsl.so`, and standard Android runtime libraries. The GLESv2 library additionally needs `libllvm-glnext.so`. The latter support libraries are present in the same vendor tree, but their ABI against Lollipop has not yet been proven.

### What this changes

- The question is no longer simply whether Adreno 650 blobs exist: actual 32-bit and 64-bit blobs are available in a public Android 10 Mi 10 vendor snapshot.
- The unmodified 64-bit binaries have a verified ELF hash-format incompatibility with the stock Android 5.0 linker.
- The EGL platform subdriver also has direct dependencies on HIDL-era mapper interfaces absent from Lollipop.
- A practical first-desktop route may therefore require a small legacy gralloc/HWC implementation and either an ELF/linker compatibility solution or a different graphics userspace. The feasibility of adapting the proprietary driver remains open.

### Limits of this audit

This was static ELF parsing only. No library was loaded on a device or run against a Lollipop userspace. No symbol-by-symbol comparison against the Android 5.0 Bionic exports has been completed. The 32-bit binaries were confirmed as ARM ELF files, but their dynamic-tag compatibility has not yet been fully enumerated. The Android 10 Chinese vendor snapshot may differ from the candidate Global firmware. No binary was modified, no image was built, and no device partition was touched.


Additional check: the 32-bit `libEGL_adreno.so` and `libGLESv2_adreno.so` were also parsed. Both are ARM ELF32 files with `DT_GNU_HASH` and without `DT_HASH`. Therefore the same stock-Lollipop dynamic-linker hash-table blocker applies to the 32-bit Adreno EGL/GLES pair, not only the 64-bit pair.
