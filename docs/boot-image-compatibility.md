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


## Original Mi 10 launch generation: stronger header-version inference

Xiaomi's Mi 10 India FAQ states that Mi 10 runs MIUI 11 based on Android 10:
- https://www.mi.com/in/mi-10/faq/

The firmware index independently lists early Global Mi 10 packages as Android 10:
- V11.0.2.0.QJBMIXM, dated 2020-03-28
- V11.0.5.0.QJBMIXM, dated 2020-05-25
- V12.0.1.0.QJBMIXM, dated 2020-07-09
- https://findmyrom.com/devices/umi?page=2&region=Global&variant=all

AOSP's boot-image documentation says Android 10 devices must use boot header version 2:
- https://source.android.com/docs/core/architecture/bootloader/boot-image-header

**Inference:** the original Android 10 Mi 10 boot image should be expected to use header v2. This is a much stronger target than guessing v0 or v1. However, the actual bytes of an original stock `boot.img` have not yet been obtained and parsed, so the exact stock header, page size, ramdisk size, DTB placement and command line remain unverified.

The archive exposes separate extracted-image entries for the Android 10 releases, but its verification/download endpoint was inaccessible to the research interface. This is an access limitation, not evidence that the image is missing.

Do not generalize this original-launch inference to later Android 11/12/13 firmware. Later firmware can use a changed boot-image arrangement, and the current LineageOS board configuration itself has a v2/v3 branch depending on the selected partition scheme.


## 7. Original Android 10 Global firmware identified

The Global firmware index lists the Mi 10 release `V12.0.1.0.QJBMIXM` as Android 10, dated 2020-07-09, and identifies both a Fastboot ROM and Recovery ZIP. Its linked Fastboot archive filename is:

`umi_global_images_V12.0.1.0.QJBMIXM_20200709.0000.00_10.0_global_277de8c03d.tgz`

The independent firmware index also lists an on-demand extracted `boot.img` for this exact release. The archive is approximately 4.5 GB, so the correct next step is to obtain only the extracted boot partition image and inspect it, rather than downloading the full Fastboot archive.

Important: the extracted-image endpoint was visible in the index but could not be opened by the research browser in this pass. No boot.img bytes were retrieved, hashed, or parsed. Therefore header version, page size, kernel/ramdisk sizes, DTB placement, cmdline, and AVB metadata remain unknown.

Sources:
- Global Mi 10 firmware version list: https://mirom.ezbox.idv.tw/en/phone/umi/roms-global-stable/
- FindMyROM Mi 10 Global archive index, page 2: https://findmyrom.com/devices/umi?page=2&region=Global&variant=all

## Retrieval attempt: extracted stock boot image

Date: 2026-12-04

The FindMyROM index was opened at its second page and the exact Global release `V12.0.1.0.QJBMIXM` was located. It identifies the release as Android 10, dated 2020-07-09, and lists an on-demand `boot.img` partition-image download separately from the 4.5 GB Fastboot archive. The image link resolves to a verification endpoint (`/verify/fw_g1c4JYlxxXQd?partition=boot`), which the available retrieval environment cannot access. No attempt was made to bypass that verification gate.

The official Xiaomi Fastboot archive filename and matching release metadata are independently listed by firmware indexes, but the archive itself was not downloaded. The current research runtime also has no outbound DNS/network access for direct archive retrieval. Consequently, no binary bytes, file size, checksum, header fields, kernel, ramdisk, or DTB have yet been inspected. The previous header-v2 expectation remains an inference from the Android 10 launch generation, not a parsed result.

Sources:
- FindMyROM release index, page 2: https://findmyrom.com/devices/umi?page=2&region=Global&variant=all
- Firmware release metadata and Xiaomi CDN package name: https://rom.123wen.cn/en/firmware/mi-10-umi/global/v12.0.1.0.qjbmixm/

**Next input needed for binary analysis:** the extracted `boot.img` file itself, or a direct, accessible download of that exact partition image. Once its bytes are available, record SHA-256 and parse the header, kernel/ramdisk sizes, page size, command line, and DTB placement before changing any board settings.

## Cross-check against independent firmware indexes

A second independent firmware index confirms the exact Global Fastboot package identity: `umi_global_images_V12.0.1.0.QJBMIXM_20200709.0000.00_10.0_global_277de8c03d.tgz`, listed at approximately 4.5 GB. Another index confirms the same release is Android 10 and identifies the Recovery package separately. These checks reduce the risk of selecting the wrong region/build, but they do not expose the extracted boot partition bytes.

The index at BlackSharkUnlock also lists a `Partition` action for this build, but the page's extracted partition payload was not returned in the accessible search result. This is not sufficient evidence to parse the image.

Cross-checks:
- https://fwatlas.com/xiaomi/mi-10 (release table lists Global Fastboot 2020-07-09)
- https://xmfirmwareupdater.com/miui/umi/stable/V12.0.1.0.QJBMIXM/ (release metadata and Recovery package)
- https://blacksharkunlock.com/miui.php?d=umi&page=device (partition index)


## Local inspection utility added

The repository now includes `tools/inspect_bootimg.py`. It parses legacy Android boot header versions 0, 1, and 2, reports the image SHA-256, page size, command line, kernel/ramdisk/DTB offsets and sizes, and can extract those sections for inspection.

Example on a downloaded image:

```sh
python3 tools/inspect_bootimg.py boot.img --extract-dir out/boot-inspected
```

The parser intentionally rejects header versions 3 and 4 rather than treating `vendor_boot` layouts as legacy images. It has been exercised against a synthetic version-2 image with a 4096-byte page and known kernel, ramdisk, and DTB section sizes. This validates parser arithmetic only; it is not evidence about the stock Mi 10 image.

The exact stock `boot.img` is still not present in the repository or available working files. The next binary milestone remains inspection of the original Mi 10 Global Android 10 image, followed by a comparison against the live device tree and kernel/DTB arrangement. No device image has been assembled or booted.

## AOSP 5.0.0_r1 boot-image build-rule audit

After the real `lunch aosp_umi-eng` milestone, the next blocker was checked against the exact AOSP r1 `core/Makefile` rather than inferred from modern Android documentation.

Source: [AOSP android-5.0.0_r1 core/Makefile](https://android.googlesource.com/platform/build/+/android-5.0.0_r1/core/Makefile)

The relevant build logic establishes:

- `TARGET_NO_BOOTLOADER := true` suppresses the bootloader output target. It does **not** disable kernel or boot-image generation.
- Unless `TARGET_NO_KERNEL := true`, AOSP sets `INSTALLED_KERNEL_TARGET := $(PRODUCT_OUT)/kernel`.
- The boot-image argument list includes both `--kernel $(INSTALLED_KERNEL_TARGET)` and `--ramdisk $(INSTALLED_RAMDISK_TARGET)`.
- `BOARD_KERNEL_CMDLINE`, `BOARD_KERNEL_BASE`, and `BOARD_KERNEL_PAGESIZE` are appended to mkbootimg arguments only when defined.
- `BOARD_MKBOOTIMG_ARGS` is appended to the mkbootimg invocation. The build then applies the configured boot-image partition-size assertion.

The current UMI tree has only `AndroidProducts.mk`, `BoardConfig.mk`, `aosp_umi.mk`, and `vendorsetup.sh`; it has no `device.mk`, kernel source integration, kernel defconfig declaration, or verified prebuilt kernel. The current `TARGET_NO_BOOTLOADER := true` is therefore not a substitute for kernel integration.

**Decision:** do not set `TARGET_NO_KERNEL := true` just to make a nominal boot target appear. In AOSP r1 that changes the boot-image target into a ramdisk-only placeholder, not a bootable Android kernel image. Do not invent kernel command line, base address, page size, header arguments, or partition sizes from a different firmware generation.

The next real boot-image milestone is blocked on obtaining and validating the exact stock Mi 10 boot image and identifying a compatible kernel source/configuration. The Android 10 launch-generation header-v2 expectation documented above remains an inference until the image bytes are inspected. The first-boot target remains a temporary diagnostic boot only; no partition writes are part of this project.


## Xiaomi kernel-source candidate now used for the kernel-only CI probe

An official Xiaomi open-source kernel branch for Mi 10 was located and inspected:

- Repository: [MiCode/Xiaomi_Kernel_OpenSource](https://github.com/MiCode/Xiaomi_Kernel_OpenSource/tree/umi-q-oss)
- Branch: `umi-q-oss`
- Inspected branch commit: `db67ca6001320efc1f945c270635434fc403a9d4`
- Kernel Makefile version: Linux `4.19.81`
- Device defconfig: `arch/arm64/configs/umi_user_defconfig` (also present under `vendor/`)

The inspected defconfig enables `CONFIG_ASHMEM`, `CONFIG_ION`, `CONFIG_ANDROID_BINDER_IPC`, and `CONFIG_QCOM_KGSL`. The branch's Android kernel build configuration identifies an AArch64 GCC 4.9 prebuilt directory and the `aarch64-linux-androidkernel-` cross-compiler prefix; it also records a Clang-based build configuration.

The project now uses this exact source commit for a kernel-only GCC 4.9 CI probe. The probe has reached compilation but has not yet produced a successful `Image` artifact. This is not a kernel integrated into an Android boot image and has not been tested on the phone. The branch is based on the Android Q generation; its Binder, sync, memory allocator, init, and boot-image interfaces still require comparison against the exact Android 5.0 userspace and target stock firmware. Its `AndroidKernel.mk` integration settings are not yet wired into the UMI product build.

A separate Mi 10 recovery device tree from [simonsmh/android_device_xiaomi_umi](https://github.com/simonsmh/android_device_xiaomi_umi/blob/master/BoardConfig.mk) uses a prebuilt kernel and DTB, declares boot header version 2 and a 4096-byte page size, and supplies its own offsets and command line. This is corroborating build-tree evidence for the previously documented header-v2 expectation, but it is a recovery configuration, not the exact stock boot image. Its command line, offsets, DTB packaging, partition sizes, and AVB settings are not copied into this project.

**Current decision:** keep the kernel-only probe pinned to this source commit. The UMI first-boot display path also requires `CONFIG_DRM_FBDEV_EMULATION=y`; patch `patches/kernel/0002-enable-fbdev-emulation-umi-defconfig.patch` now enables that option in the real `vendor/umi_user_defconfig` file; the top-level `umi_user_defconfig` is a symlink to it. This still does not establish a correct stock boot-image layout or a successful device boot. The exact stock boot image is still required to establish the actual image layout and validate the intended kernel/DTB pairing.

