# Feasibility audit: Android 5.0 on Xiaomi Mi 10 (umi)

Date: 2026-12-04  
Status: desk research only; no build or device modification has been performed.

## Executive conclusion

A Lollipop port is not a normal device-tree adaptation. The available Mi 10 software stack is from the Android 10+ era, while Android 5.0 predates Treble, HIDL, Soong, dynamic partitions, and AVB. The modern sources are useful as a hardware reference, but their product configuration and vendor integration cannot be copied into AOSP 5.0.

A first milestone should be a reproducible **generic AOSP 5.0 build**, followed by a separate feasibility prototype for the Mi 10 boot chain and minimum hardware. A generic build would not prove that the phone can boot it.

## Confirmed hardware facts

The LineageOS device page identifies the phone as:
- codename: `umi`
- SoC: Qualcomm SM8250 / Snapdragon 865
- CPU architecture: arm64
- GPU: Adreno 650
- display: 1080 × 2340, up to 90 Hz
- currently maintained LineageOS kernel source version: 4.19

Source: https://lineageos.github.io/lineage_wiki/devices/umi/

The current Xiaomi device tree is split into device-specific and common SM8250 configuration:
- device-specific tree: https://github.com/xiaomi-sm8250-devs/android_device_xiaomi_umi
- common tree: https://github.com/LineageOS/android_device_xiaomi_sm8250-common
- kernel: https://github.com/xiaomi-sm8250-devs/android_kernel_xiaomi_sm8250

The inspected kernel Makefile identifies Linux 4.19.312.

## Direct comparison

| Area | Android 5.0 baseline | Current Mi 10 sources | Consequence |
|---|---|---|---|
| Build system | Make-based Android build; legacy product/device makefiles | Mix of Makefiles and Soong `Android.bp` namespaces | Keep only compatible legacy declarations; rewrite or replace modern build metadata |
| Vendor boundary | Pre-Treble, no stable vendor/system split | Treble-era vendor configuration and VINTF manifests | Modern vendor stack is not a drop-in match |
| HAL interfaces | Legacy native HAL interfaces | HIDL/AIDL-era services and modern Qualcomm interfaces | Hardware services need legacy-compatible implementations or substantial shims |
| Partition layout | Traditional system/vendor-era assumptions | Dynamic partition configuration is present in common tree; modern boot image metadata | Need map actual stock partition layout and produce a boot image compatible with the phone's bootloader |
| Verified boot | Predates Android Verified Boot 2.0 | AVB configuration in modern common tree | Do not copy AVB settings; understand bootloader acceptance and rollback behavior separately |
| Kernel | Android 5.0-era kernel/userspace expectations | Linux 4.19.312 SM8250 kernel | Kernel is not automatically incompatible, but Android binder/ashmem/sync/ION interfaces and required drivers must be audited |
| Graphics | Legacy gralloc/EGL/HWC expectations | Adreno 650 with modern Qualcomm display stack | One of the highest-risk areas; modern proprietary graphics blobs are unlikely to work unchanged |
| Camera/audio/radio | Legacy camera, audio, and RIL interfaces | Device-specific Qualcomm/Xiaomi vendor stack from much newer Android | Expect major compatibility work; do not assume blobs are reusable |

## What the inspected device files tell us

### Device-specific tree

The `lineage_umi.mk` product file inherits:
- `core_64_bit.mk`
- `full_base_telephony.mk`
- LineageOS's modern common phone product
- `device/xiaomi/umi/device.mk`

It identifies the product as `lineage_umi`, device `umi`, manufacturer Xiaomi, model Mi 10.

The device `BoardConfig.mk` inherits `device/xiaomi/sm8250-common/BoardConfigCommon.mk`, selects a Xiaomi vendor kernel config, and includes generated proprietary vendor configuration.

The device `device.mk` inherits the SM8250 common product, copies audio and display calibration files, installs device init configuration, and inherits `vendor/xiaomi/umi/umi-vendor.mk`.

### Common SM8250 tree

The inspected common board configuration includes:
- `TARGET_ARCH := arm64`
- Qualcomm platform `kona`
- kernel source path `kernel/xiaomi/sm8250`
- kernel image name `Image`
- boot image header version 2 or 3 depending on virtual A/B
- dynamic partition definitions for product/system/system_ext/odm/vendor
- AVB configuration
- VINTF compatibility matrices and manifests
- modern Qualcomm audio, display, Wi-Fi, and other hardware service integration

These are useful hardware and boot-layout clues, but several of these frameworks did not exist in Android 5.0.

## Build environment constraint

AOSP's archived build documentation lists Ubuntu 12.044 for Android 5.x and OpenJDK 7 for Lollipop. That is a legacy environment, not the current default Android build environment.

Source: https://source.android.com/docs/setup/start/older-versions

This creates a separate build-host problem. The old build should be isolated in a reproducible container or VM rather than contaminating the user's Termux environment. A modern cloud runner may need compatibility patches and is not guaranteed to build the historical tree unchanged.

## Risks and unknowns

1. **Boot chain and image format:** exact bootloader expectations, boot image header, DTB/DTBO placement, kernel command line, and verified-boot behavior still need direct evidence from stock firmware and device documentation.
2. **Kernel compatibility:** audit Binder, ashmem, sync framework, ION, SELinux, and required Qualcomm drivers in the selected 4.19 kernel. Do not assume that compiling the kernel proves framework compatibility.
3. **Graphics/display:** identify whether any usable legacy Adreno 650 userspace stack exists. This may be a hard blocker for a usable graphical system.
4. **Vendor services:** map camera, audio, radio, sensors, Wi-Fi, Bluetooth, fingerprint, NFC, and power services to interfaces available in AOSP 5.0.
5. **Storage layout:** verify the exact retail `umi` partition table and boot metadata from documented stock firmware before generating any flashable image.
6. **Panel variants:** verify the exact display panel and touch controller on the target handset; device trees may contain panel-specific configuration.

## Recommended work order

1. Pin an exact AOSP 5.0 tag and verify the source manifest.
2. Reproduce a generic AOSP 5.0 build in an isolated x86_64 Linux environment.
3. Freeze copies/commit IDs of the Mi 10 device tree, common tree, and kernel used for research.
4. Create a compatibility matrix for kernel interfaces and every hardware subsystem.
5. Inspect stock firmware metadata without writing to device partitions.
6. Only after the above, decide whether to attempt a boot-only prototype. No flashing or partition changes are authorized by this research plan.

## Current decision

**Feasibility: unproven, high difficulty.**  
The source material is sufficient to begin a structured audit, but not sufficient to claim a bootable Lollipop image. The most sensible next technical target is the generic AOSP 5.0 build plus source-level kernel/HAL compatibility inventory.
