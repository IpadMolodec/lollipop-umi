# Binder compatibility audit

Date: 2026-12-04
Primary current build source: `MiCode/Xiaomi_Kernel_OpenSource`, commit `db67ca6001320efc1f945c270635434fc403a9d4` (`umi-q-oss`).
The earlier reference header is from `xiaomi-sm8250-devs/android_kernel_xiaomi_sm8250`, commit `f3d39dae3253e7f8bb623eb83a146088f3174148`.

## Confirmed on the Mi 10 kernel side

- The target kernel UAPI header is `include/uapi/linux/android/binder.h`. The current MiCode build-source header at commit `db67ca6001320efc1f945c270635434fc403a9d4` was verified byte-for-byte identical to the earlier Lineage 20 reference header.
- It defines `BINDER_CURRENT_PROTOCOL_VERSION 8` for the normal 64-bit Binder ABI.
- The legacy `BINDER_IPC_32BIT` mode selects protocol version 7.
- The target kernel's normal ARM64 configuration does not intentionally select the legacy 32-bit Binder mode (the separate Kconfig option is not enabled in the reviewed defconfig).
- The driver implements the Binder ioctl interface and exposes the modern UAPI structures. Its header includes later additions such as buffer-object / FD-array metadata and node-info ioctls; these are not required merely to use the basic transaction path.

## Historical compatibility evidence

The upstream Binder change series from February 2014 introduced `binder_size_t` and `binder_uintptr_t`, protocol version 8 for the mixed 32/64-bit-capable ABI, and retained version 7 for the old 32-bit-only ABI. The patch description explicitly identifies the old API as Android 4.4 and earlier. This predates the Android 5.0 release and is consistent with using the 64-bit Binder ABI on an ARM64 Lollipop target.

Reference: https://lkml.iu.edu/hypermail/linux/kernel/1402.2/00785.html

## Current assessment

**No confirmed Binder protocol-version blocker has been found for a 64-bit Lollipop userspace.** The Mi 10 kernel reports the version-8 ABI expected by the post-change Binder interface.

The exact AOSP `android-5.0.0_r1` Bionic-cleaned header was subsequently compared with the pinned MiCode kernel UAPI; the common protocol-v8 structures and ioctl payloads match. This closes the source-level comparison for the listed common ABI, not runtime compatibility. The final generated kernel config, actual driver runtime, device-node permissions, and a real Binder transaction remain untested on the phone.

Do not force `BINDER_IPC_32BIT`, change the protocol version, or bypass libbinder's version check as a workaround. Those would risk creating a mismatched ABI rather than solving one.

## Next verification

1. Retrieve the exact Android 5.0.0_r1 Binder UAPI as imported into Bionic.
2. Compare typedef widths, all structures, ioctl numbers and command enums against the Mi 10 kernel header.
3. Build a tiny ABI probe for ARM64 and, if required, ARM32 compat.
4. Only then mark Binder compatibility as validated.

## Target kernel source

https://github.com/xiaomi-sm8250-devs/android_kernel_xiaomi_sm8250/blob/lineage-20/include/uapi/linux/android/binder.h

## 2026-12-04: exact Android 5.0 UAPI comparison

The exact Bionic header was retrieved from aosp-mirror/platform_bionic, tag
`android-5.0.0_r1`, at `libc/kernel/uapi/linux/binder.h`. This closes the
previous uncertainty about the Lollipop protocol constant:

- Android 5.0.0_r1 defines `BINDER_CURRENT_PROTOCOL_VERSION 8` when
  `BINDER_IPC_32BIT` is not selected.
- The Mi 10 kernel header at pinned source commit
  `f3d39dae3253e7f8bb623eb83a146088f3174148` also defines protocol 8 for its
  normal ARM64 Binder mode.
- Both headers use 64-bit `binder_size_t` and `binder_uintptr_t` in this
  configuration.
- The common transaction ABI has matching field order and widths:
  `binder_write_read`, `binder_transaction_data`, `flat_binder_object`,
  `binder_ptr_cookie`, and `binder_handle_cookie`.
- The common ioctl command sizes agree for `BINDER_WRITE_READ`,
  `BINDER_VERSION`, `BC_TRANSACTION`, `BC_FREE_BUFFER`, and
  `BC_REQUEST_DEATH_NOTIFICATION`.
- The Mi 10 kernel header contains later Binder additions (buffer-object
  metadata, extended commands and newer flags). These additions do not by
  themselves change the common Lollipop transaction structures or protocol.

A compile-time probe now asserts the shared structure sizes, offsets, protocol
version and ioctl payload sizes against both headers, for ARMv7 and ARM64.
The compile-time probe has since been integrated into the targeted fbdev/HAL workflow; the most recent workflow is tracked in the repository's current Actions history.

**Updated assessment:** the earlier suspected Binder protocol mismatch is
not present in the exact source headers for the selected 64-bit Binder mode.
This is a strong source/compile-time ABI result, not a runtime Binder test.
The final merged kernel configuration, device-node setup and actual
`/dev/binder` transaction still need device-side verification.

Sources:
- Exact AOSP 5.0.0_r1 Bionic Binder header:
  https://github.com/aosp-mirror/platform_bionic/blob/android-5.0.0_r1/libc/kernel/uapi/linux/binder.h
- Pinned Mi 10 kernel Binder header:
  https://github.com/xiaomi-sm8250-devs/android_kernel_xiaomi_sm8250/blob/f3d39dae3253e7f8bb623eb83a146088f3174148/include/uapi/linux/android/binder.h

## Runtime diagnostic prepared for the first temporary boot

A minimal target-side utility, `umi-binder-device-probe`, exists at
`hardware/xiaomi/umi/tests/binder_device_probe.cpp`. It is built only as an
explicit diagnostic target and is deliberately excluded from the default
`aosp_umi` first-boot product package list. It performs only these operations:

1. Opens `/dev/binder` read-only.
2. Issues `BINDER_VERSION`.
3. Compares the kernel-reported protocol with the Android 5.0 userspace header.
4. Exits with a distinct status for open failure, ioctl failure, or protocol mismatch.

It does not issue Binder transactions, register services, or change device state.
The source is being cross-compiled for ARMv7 and ARM64 in CI #213. This is a
prepared diagnostic executable, not a completed runtime test; the first
execution must wait until a safe temporary boot environment exists.


## Runtime diagnostic utility

A small `umi-binder-device-probe` executable is available as an explicit diagnostic target but is not included in the default `aosp_umi` product. It opens `/dev/binder` read-only and issues only `BINDER_VERSION`, then compares the returned protocol version with the userspace header. It does not submit Binder transactions or register services. The source is cross-compiled for ARMv7 and ARM64 in CI; the first attempt exposed a GCC 4.8 `-Wmissing-field-initializers` warning promoted by `-Werror`, which has been fixed. A successful cross-compile still does not establish that `/dev/binder` exists or that the ioctl works on the phone.
