# Boot image compatibility audit: Xiaomi Mi 10 (umi)

Date: 2026-12-04  
Scope: source-level review of the current SM8250 common board configuration and AOSP boot image format documentation. No boot image has been built or tested on hardware.

## Executive finding

The current LineageOS SM8250 common board configuration gives a concrete modern build target:
- boot header version 2 for the non-Virtual-A/B configuration, or version 3 for Virtual A/B;
- 4096-byte kernel page size;
- DTB included in the boot image;
- kernel image name `Image`;
- DTBO kept separate.

This is useful evidence for understanding the current device family build, but it is **not proof of the exact stock Xiaomi bootloader's accepted format or the exact original stock boot image layout**. It is also not sufficient to choose a header for a Lollipop test image without inspecting the actual stock boot image and device firmware.

## Confirmed from the current SM8250 common board configuration

Source: https://github.com/LineageOS/android_device_xiaomi_sm8250-common/blob/lineage-23.2/BoardConfigCommon.mk

Relevant settings:
- `BOARD_BOOT_HEADER_VERSION := 2` when `TARGET_IS_VAB` is not true.
- `BOARD_BOOT_HEADER_VERSION := 3` when `TARGET_IS_VAB` is true.
- `BOARD_KERNEL_PAGESIZE := 4096`.
- `BOARD_KERNEL_IMAGE_NAME := Image`.
- `BOARD_INCLUDE_DTB_IN_BOOTIMG := true`.
- `BOARD_KERNEL_SEPARATED_DTBO := true`.
- `BOARD_MKBOOTIMG_ARGS += --header_version $(BOARD_BOOT_HEADER_VERSION)`.
- The non-VAB branch declares a 128 MiB boot image partition; the VAB branch also declares a vendor_boot partition.

These values belong to the inspected modern LineageOS common configuration. They must not be copied blindly into an Android 5.0 bring-up configuration.

## AOSP format facts

AOSP documents that:
- Legacy boot header version 0 is used by devices launched before Android 9.
- Header version 2 adds recovery-DTB information.
- Header version 3 removes the DTB from boot.img and moves it to vendor_boot.
- For Android 10, a DTB may be included in boot.img; the exact layout and bootloader expectations must match the target device.

References:
- https://source.android.com/docs/core/architecture/bootloader/boot-image-header
- https://source.android.com/docs/core/architecture/bootloader/dtb-images

The device's current common build configuration chooses v2 or v3 depending on partition scheme. That is a build-time configuration fact, not a substitute for reading the boot image actually shipped on the target firmware.

## Implications for a temporary diagnostic boot

The intended first test remains:

```sh
fastboot boot boot.img
```

No `fastboot flash`, `fastboot update`, OTA package, or partition-writing script is part of the first test.

Before producing a testable image, the project must:
1. Obtain and inspect the exact stock boot image from a known Mi 10 firmware build.
2. Record its header version, page size, kernel/ramdisk sizes, command line, DTB placement, and relevant boot metadata.
3. Compare the image with the current device tree and kernel build settings.
4. Build a minimal diagnostic image using only verified target-specific parameters.
5. Inspect the ramdisk and fstab so the diagnostic image does not intentionally mount user data or other device partitions read-write.
6. Verify that the exact image is intended for temporary boot and document what it can and cannot test.

Important: `fastboot boot` avoids writing the supplied boot image to the boot partition, but does not make the rest of the operating system read-only. A kernel or ramdisk can still access and potentially modify mounted partitions. The test image therefore needs explicit safeguards and review.

## Current conclusion

We now know the modern SM8250 common build's boot image settings, including page size and DTB handling. We do **not** yet know the exact stock image metadata or have a validated boot image for the device. Therefore, no command should be run on the phone yet.

No image has been built, no temporary boot has been attempted, and no partition has been modified.
