# Minimal first-boot plan: reach the Lollipop home screen

Date: 2026-12-04

## Primary success criterion

The first meaningful Android bring-up milestone is **the Android 5.0 home screen appearing on the Xiaomi Mi 10 (umi) display**.

This project is not targeting a fully functional daily-driver ROM in its first prototype. Camera, cellular radio, IMS, fingerprint, GNSS, Bluetooth, advanced sensors, and production power management are explicitly deferred.

A kernel boot, a boot animation, or an ADB shell alone does not count as success. The milestone is reached only when the framework starts, ActivityManager launches the home activity, and the launcher is visibly rendered.

## Minimum boot chain

The first image should be designed around this dependency chain:

1. **Bootloader accepts a temporary image.** Use the device's temporary boot path only. The exact stock image format and bootloader expectations still need to be verified.
2. **Kernel starts and exposes diagnostics.** Confirm console/early logs, required device nodes, Binder, memory allocator interfaces, and display-related kernel devices.
3. **Minimal ramdisk and init run.** Start only the essential services, create required device nodes/permissions, and mount only the minimum required partitions.
4. **Binder and servicemanager work.** This is a hard prerequisite for core Android services. Resolve the Lollipop-vs-kernel Binder UAPI compatibility question before framework bring-up.
5. **SurfaceFlinger starts.** It must initialize a usable display path and accept composition buffers.
6. **Zygote starts and launches system_server.** Core framework services must reach a stable state.
7. **ActivityManager launches the home activity.** The Launcher must render on the physical panel. This is the first-boot success criterion.

The expected high-level process roles follow AOSP's architecture. Exact init service definitions, dependencies, and device-specific configuration must be taken from the Android 5.0 source and the verified Mi 10 firmware, not guessed.

## Graphics strategy: get pixels first, optimize later

The display path is likely the largest obstacle after kernel and Binder compatibility.

Priority order:

1. Identify a safe, supported way to initialize the Mi 10 panel and expose a framebuffer or equivalent display target.
2. Determine whether a simple legacy gralloc/HWC implementation can be built against the available kernel interfaces.
3. Keep the first display path deliberately simple. Hardware composition and GPU acceleration are not acceptance criteria for the first visible desktop.
4. If the stock Adreno EGL/GLES stack proves incompatible with Lollipop's linker/Bionic or graphics interfaces, do not block all research on it. Evaluate a software-rendering path, provided it can use a valid buffer allocation and display path on this device.
5. Add Adreno acceleration only after the launcher is visible and the buffer/fence contracts are understood.

Important limitation: software rendering is not automatically a working fallback. SurfaceFlinger still needs buffers, a compatible allocator/mapper path, and a way to present frames to the panel. A software GLES library cannot by itself solve the device's gralloc/HWC/display integration.

Android 8.0 and later uses the HIDL Composer HAL, which replaced the legacy HWC interface path. The current Mi 10 vendor manifest lists modern QTI composer/mapper components; they are not direct Lollipop drop-ins. A legacy adapter or a separate display implementation remains necessary.

## Deliberately deferred components

These are not first-desktop blockers unless source testing proves a dependency:

- Camera and camera provider
- Cellular modem, RIL, IMS, and telephony
- Fingerprint, face authentication, and Gatekeeper
- GNSS
- Bluetooth
- Advanced sensor features
- Audio enhancements and sound-trigger services
- Vulkan
- Production thermal, charging, and power-management integration

The first image should not start modern HIDL vendor services merely because their binaries are present in a newer vendor package. Add only services with a demonstrated dependency and a compatible interface.

## Engineering gates before producing a device-test image

### Gate A: exact target firmware facts

- Obtain the extracted stock Mi 10 boot image for a known Android 10 firmware.
- Parse boot header, page size, kernel/ramdisk sizes, DTB placement, command line, and relevant boot metadata.
- Identify the matching DTB/DTBO and verify how the bootloader expects them.
- Record hashes and source URLs for all inputs.

### Gate B: kernel/userspace contract

- Compare the exact Android 5.0 Binder UAPI with the SM8250 kernel UAPI.
- Align Binder headers, protocol version, structures, and ioctl definitions consistently.
- Verify Ashmem, ION, sync_file, SW_SYNC, and required device nodes against the final merged kernel configuration.
- Build a small userspace diagnostic for the interfaces before launching the Android framework.

### Gate C: reproducible Lollipop userspace

- Establish an isolated build environment compatible with the Android 5.0 build system and host tools.
- Build an unmodified or minimally patched AOSP 5.0 baseline for ARM64.
- Record exact source tag, manifests, patches, host image, tool versions, and build outputs.
- Do not claim device compatibility from a generic successful build.

### Gate D: minimum display and framework

- Identify a viable display-buffer allocation and panel-presentation path.
- Implement or adapt the required legacy gralloc/HWC boundary.
- Start servicemanager and SurfaceFlinger, then Zygote and system_server.
- Launch the stock Lollipop Launcher and capture logs for every failure.
- Keep optional vendor services disabled until the home screen is stable.

### Gate E: safe temporary test

The first device-side test must use temporary boot only:

    fastboot boot boot.img

No flash, OTA, installer, partition-writing script, or modification of the phone's partitions is part of the first test.

Temporary boot does not guarantee that the running kernel or ramdisk cannot write to other mounted partitions. Before a phone test, inspect every fstab entry and startup script, avoid mounting user data read-write, and review the image contents. Do not test an image until its purpose and limitations are documented.

## Current state

- No Android 5.0 image has been built.
- No stock Mi 10 boot.img has been retrieved or parsed.
- No Binder compatibility patch has been implemented or tested.
- No Lollipop display adapter exists yet.
- No phone-side test has been attempted.
- No device partition has been modified.

The project-wide progress estimate remains 20%. This plan changes the order and acceptance criteria; it does not represent completed implementation work.

## References

- AOSP Android 5.0.0_r1 source tag: https://android.googlesource.com/platform/system/core/+/refs/tags/android-5.0.0_r1
- AOSP libbinder strict Binder version check: https://android.googlesource.com/platform/frameworks/base/+/9284dec737da58a92b3aa916a357e700d291a68a/libs/binder/ProcessState.cpp
- SM8250 kernel Binder UAPI: https://android.googlesource.com/kernel/msm/+/00b3ef62c0c960605ec906ab7f3151d79daf0ae5/include/uapi/linux/android/binder.h
- AOSP Hardware Composer interface history: https://source.android.com/docs/core/graphics/implement-hwc
- AOSP graphics architecture: https://source.android.com/docs/core/graphics/architecture


## Product inheritance audit: Launcher2 and the cost of full_base.mk

The exact AOSP `android-5.0.0_r1` product files were inspected: `core_64_bit.mk`, `full_base.mk`, `generic_no_telephony.mk`, `core.mk`, `core_base.mk`, and `core_minimal.mk`.

Confirmed inheritance path for the current product:

```text
aosp_umi.mk
  ├─ core_64_bit.mk  (must be parsed before core_minimal.mk)
  └─ full_base.mk
       └─ generic_no_telephony.mk
            └─ core.mk
                 └─ core_base.mk
                      └─ core_minimal.mk
                           └─ base.mk
```

Findings:

- `core.mk` explicitly includes `Launcher2`; the current inherited chain therefore requests the intended Lollipop launcher without adding a guessed package name.
- `core_64_bit.mk` sets `ro.zygote=zygote64_32` and copies `init.zygote64_32.rc`. It must be inherited before the chain reaches `core_minimal.mk`, which otherwise sets the 32-bit-only zygote property.
- `full_base.mk` is explicitly described by AOSP as a full-featured, US-centric emulator-oriented product. It adds wallpapers, language packs, sounds and other packages.
- `generic_no_telephony.mk` adds Camera2, Gallery2, Bluetooth, audio defaults, video-editor libraries, and additional services. Removing it is not a one-line cleanup: the lower-level chain also contributes framework services, providers, boot jars, and runtime packages needed by the home screen.
- `core_minimal.mk` is not a complete minimal phone image by itself. It still inherits `base.mk`, and the framework/service dependency closure for a visible Launcher2 session has not yet been resolved.

Decision: keep the current product inheritance unchanged for now. It is the known AOSP reference chain and is less speculative than replacing it with a hand-curated package list. A true first-boot-minimal product should be a separate experimental product after the exact required packages, boot jars, system-server jars, permissions and init services are mapped. Do not silently remove packages from `aosp_umi` based on their names alone.

This is source-level product analysis. No `lunch`, make target, generic image build, or device test has been executed.

Exact sources:
- https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/target/product/core_64_bit.mk
- https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/target/product/full_base.mk
- https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/target/product/generic_no_telephony.mk
- https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/target/product/core.mk
- https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/target/product/core_base.mk
- https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/target/product/core_minimal.mk


## Framework dependency audit: the actual route to Launcher2

The exact AOSP `android-5.0.0_r1` sources were checked in `frameworks/base` (product package list, `SystemServer.java`, and `ActivityManagerService.java`). This gives a more concrete minimum boot chain than a package-name guess.

### Confirmed ordering and hard dependencies

1. **servicemanager and Binder** must be usable before the framework's Binder services can register and communicate. Binder ABI compatibility remains an unresolved gate.
2. **SurfaceFlinger / a working default display** must be available before framework package initialization. In `SystemServer.startBootstrapServices()`, Android 5.0 starts ActivityManager and PowerManager, then DisplayManager, waits for `PHASE_WAIT_FOR_DEFAULT_DISPLAY`, and only then starts PackageManager. This makes display initialization an early boot blocker, not a cosmetic task that can be postponed until after Launcher.
3. **PackageManagerService** scans installed system packages and resolves activities. The home activity cannot be selected if package scanning/resources are broken.
4. **ActivityManagerService + WindowManagerService + InputManagerService + DisplayManagerService** form the core activity/window/display path. The exact device-specific implementation still needs to be brought up; these services are not safely removable from a normal Lollipop framework boot.
5. After system services are ready, **ActivityManager resolves the HOME intent**. The inspected `startHomeActivityLocked()` obtains the home intent, resolves its ActivityInfo through PackageManager, and asks the stack supervisor to start that activity.
6. The product chain includes **Launcher2** through `core.mk`. Thus the intended home app is present in the stock AOSP 5.0 product dependency list.

### SystemUI is important, but not the same as the launcher

- `SystemUI` is added by `generic_no_telephony.mk`.
- Its Android.mk builds it as a privileged package, statically links `Keyguard`, and references `telephony-common`.
- In `SystemServer`, SystemUI is started in the callback after ActivityManager's `systemReady()`. The call is wrapped in its own try/catch and reports a failure rather than rethrowing it from that callback.
- Therefore SystemUI supplies the status/navigation/keyguard experience, but the source does not make successful SystemUI startup the same acceptance criterion as resolving and launching the HOME activity. For the first milestone, prioritize the core display/framework path and Launcher2; do not make a working status bar a prerequisite for declaring that the launcher can be displayed. Still retain the stock SystemUI package initially to avoid unnecessary product divergence.

### What this means for trimming the first image

Do not try to remove SystemServer services by deleting package names from `PRODUCT_PACKAGES`: many services are compiled into `services.jar` / `libandroid_servers`, and SystemServer starts a broad fixed set of them. A true minimal framework requires controlled source/build changes and boot-phase testing, not just a smaller package list.

The first practical engineering target should be a stock-like AOSP 5.0 framework with a minimal device-specific display implementation. The biggest early gate is now explicit: provide a default display early enough for DisplayManager and PackageManager to initialize. Only after that should package trimming be considered.

This remains source-level analysis. No framework image has been built, no service has been disabled, and no Mi 10 boot has been attempted.

Exact source references:
- https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/target/product/core.mk
- https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/target/product/generic_no_telephony.mk
- https://github.com/aosp-mirror/platform_frameworks_base/blob/android-5.0.0_r1/services/java/com/android/server/SystemServer.java
- https://github.com/aosp-mirror/platform_frameworks_base/blob/android-5.0.0_r1/services/core/java/com/android/server/am/ActivityManagerService.java
- https://github.com/aosp-mirror/platform_frameworks_base/blob/android-5.0.0_r1/packages/SystemUI/Android.mk
