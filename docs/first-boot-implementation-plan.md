# Android 5.0 first-boot implementation plan for Xiaomi Mi 10

Date: 2026-12-04
Target: `umi` / Snapdragon 865
Release baseline: AOSP `android-5.0.0_r1`
First milestone: reach the Android launcher through a temporary boot path; do not modify persistent device partitions.

## Scope and non-goals

The first milestone is a visible, interactive Lollipop launcher. It is not a daily-driver build. Cellular service, camera, audio, Wi-Fi, fingerprint, encryption, and GPU acceleration are explicitly out of scope until the basic boot path is established.

Do not claim a bootable image until a complete image has been built and tested. Source-level compatibility notes are not runtime validation.

## Critical blockers and their order

### 1. Establish a reproducible AOSP build

- Pin the AOSP manifest to `android-5.0.0_r1`.
- Record the host OS, Java version, repo revision, and all local patches.
- Build an unmodified supported AOSP target first to expose host/toolchain problems separately from device-port problems.
- Keep all generated output and patches reproducible in CI; do not rely on an undocumented interactive shell.

Exit condition: a clean baseline build completes from a fresh checkout.

### 2. Define the device boot contract

Before creating a device boot image, record from the exact Mi 10 firmware being targeted:

- boot image header version and page size;
- kernel image format and compression;
- ramdisk compression and contents;
- DTB/DTBO placement and board selection;
- boot command line and required early init properties;
- verified partition names and sizes.

Do not guess these values from another Xiaomi SM8250 device. Do not write to the phone's partitions during this stage.

Exit condition: a documented image layout and a matching kernel/DTB source revision.

### 2A. Resolve the Android 5.0 init import contract

The exact AOSP `android-5.0.0_r1` `rootdir/init.rc` imports `/init.${ro.hardware}.rc` and `/init.${ro.zygote}.rc` near the top of the file. The device-specific init file must therefore be present at the ramdisk root, and the early `ro.hardware` value must match the intended device config. Do not assume that a property written later in `build.prop` can satisfy this early import.

For this port:
- Keep the stock AOSP `init.rc` as the base; add a small device-specific init file rather than replacing the generic init sequence.
- Determine the exact early hardware property from the target boot command line before deciding whether the file should be named `init.umi.rc` or imported explicitly.
- Keep the first init file free of speculative partition mounts. Only add mounts after the stock boot image and partition map are verified.
- Keep Binder/Ashmem node permissions in the appropriate ueventd configuration, and verify that the matching device-specific ueventd file is actually selected.

Reference: AOSP 5.0.0_r1 [rootdir/init.rc](https://android.googlesource.com/platform/system/core/+/refs/tags/android-5.0.0_r1/rootdir/init.rc).

### 3. Resolve Android 5.0 userspace versus Linux 4.19 interfaces

The inspected Mi 10 kernel source contains Binder, Ashmem, ION, KGSL, and sync_file-related code. This is encouraging but does not establish that the exact AOSP 5.0 userspace can use the selected kernel configuration.

Required checks:

- Exact AOSP 5.0.0_r1 versus Xiaomi kernel Binder UAPI source comparison is complete for protocol v8, the common transaction structures, and the shared ioctl encodings. The ARMv7/ARM64 compile-time probe and device-side ioctl/transaction checks remain separate gates.
- Build a merged kernel config from the actual Kona defconfig and Xiaomi fragments; inspect the final values, not just individual fragments.
- Verify Ashmem and ION device nodes, permissions, and expected ioctl behavior.
- Determine whether Lollipop's sync interfaces can be supported by the selected kernel configuration.

Do not force a legacy Binder protocol version or patch out libbinder's version check without proving structure and ioctl compatibility.

Exit condition: the compile-time ABI probe passes for the target ABIs and the final kernel config/device-node setup is verified. Runtime validation still requires device-side ioctl and Binder transaction tests.

### 4. Bring up display without assuming Adreno acceleration

The Android 10 vendor snapshot is not a drop-in Lollipop graphics stack:

- inspected Adreno ELF files use GNU hash without the SysV hash table required by the stock Android 5.0 linker;
- the inspected EGL subdriver depends on HIDL-era mapper libraries;
- modern QTI Composer/Mapper services do not implement the legacy Lollipop HAL contract.

Therefore split display bring-up into two independent milestones:

**A. First visible launcher**
- Investigate a minimal legacy framebuffer/overlay path suitable for the actual panel and kernel.
- If necessary, use a temporary diagnostic software-rendering path.
- Confirm input events and touch mapping independently.
- Keep the implementation minimal and clearly label any path that is not hardware accelerated.

**B. Adreno acceleration**
- Only after the launcher works, inspect ELF dependencies, symbol requirements, Bionic assumptions, mapper/gralloc handles, HWC contract, and fence semantics.
- Do not modify proprietary blobs or the dynamic linker based only on the presence of GNU hash.
- A linker compatibility patch, if considered, must be isolated, tested against synthetic ELF fixtures, and reviewed for security and correctness before loading vendor libraries.

Exit condition for milestone A: stable launcher display and touch interaction. Exit condition for B: verified EGL initialization, GLES rendering, buffer allocation, composition, and fence operation on the target device.

## Suggested repository work items

1. Add a pinned manifest and a CI build definition for the exact AOSP tag.
2. Complete `BoardConfig.mk` only from verified Mi 10 boot/kernel/partition data.
3. Add a device init configuration for the minimum services needed to reach the launcher.
4. Add ABI probe sources and expected results for Binder, Ashmem, ION, and sync.
5. Keep graphics experiments behind separate build flags so a failed Adreno path cannot block the minimal display path.
6. Add a release checklist that verifies the image format and confirms that the intended test is temporary boot only.

## Safety and validation gates

- No fastboot flashing commands belong in the first-boot test procedure.
- Never infer that `fastboot boot` is supported for a particular image layout without checking the device bootloader and image format.
- Preserve the original boot image and verify its checksum before any future device test.
- A successful build is not a successful boot; a kernel boot is not a launcher boot; a launcher screenshot is not proof of working hardware acceleration.
- Record logs and exact commit IDs for every test.

## Current status

This document is an implementation plan, not evidence that a Lollipop image has been built. At the time of writing, no Android 5.0 image has been produced and no Mi 10 partition has been modified.
