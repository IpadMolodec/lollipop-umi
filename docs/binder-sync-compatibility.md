## Current kernel source scope update (2026-12-14)

The configuration and sync-file findings in sections 1–7 above were collected
from the older Linux 4.19.312 Lineage 20 tree. The active kernel CI probe now
builds the official Xiaomi Linux 4.19.81 source at commit
`db67ca6001320efc1f945c270635434fc403a9d4`.

The Binder UAPI header at that official Xiaomi commit is byte-for-byte
identical to the Lineage 20 header used in the exact AOSP 5.0 comparison, so
the common Binder protocol-v8/layout result carries over. The other Kconfig
findings do not automatically carry over. The official `umi_user_defconfig` explicitly enables Binder, Ashmem, ION and
KGSL. It does not list `CONFIG_SYNC_FILE` or `CONFIG_SW_SYNC` directly, but
the current MiCode `techpack/display/config/konadisp.conf` separately exports
`CONFIG_SYNC_FILE=y` when `CONFIG_ARCH_KONA=y`. The final generated
`.config` still needs inspection; `CONFIG_SW_SYNC` is not explicitly enabled
by that fragment.

The current official defconfig also leaves `CONFIG_DRM_FBDEV_EMULATION`
disabled by default. The kernel probe now applies the dedicated UMI defconfig
patch to enable it and asserts that it remains enabled after
`olddefconfig`. No `/dev/fb0` runtime test has occurred.

# Binder, synchronization and kernel/userspace compatibility audit

Date: 2026-12-04

Scope: source-level comparison between the Xiaomi SM8250 (kona) Linux 4.19.312 kernel tree and the Android 5.0-era userspace interfaces. No kernel has been built and no hardware test has been performed.

## 1. Binder IPC: protocol-version compatibility assessment

### Current Xiaomi kernel

Inspected source:
- `include/uapi/linux/android/binder.h`
- `drivers/android/binder.c`
- `drivers/android/Kconfig`
- `arch/arm64/configs/vendor/kona_defconfig`
- `AndroidKernel.mk`

Confirmed:
- `CONFIG_ANDROID_BINDER_IPC=y` is enabled in the selected vendor defconfig.
- The kernel UAPI defines `BINDER_CURRENT_PROTOCOL_VERSION 8` unless `BINDER_IPC_32BIT` is selected.
- `BINDER_IPC_32BIT` is the legacy 32-bit wire-protocol mode; it is not the same thing as the ARM64 kernel's `CONFIG_COMPAT` support.
- The Xiaomi kernel's `AndroidKernel.mk` only forces `CONFIG_ANDROID_BINDER_IPC_32BIT=y` when `KERNEL_ARCH=arm64` and `TARGET_ARCH=arm`. An ARM64 userspace target does not take this override.
- The device defconfig has `CONFIG_COMPAT=y`, but does not set `CONFIG_ANDROID_BINDER_IPC_32BIT`.

### Binder version check and compatibility

The Binder userspace library checks the value returned by `BINDER_VERSION` against its compiled-in `BINDER_CURRENT_PROTOCOL_VERSION`. The inspected AOSP libbinder implementation closes the driver if the values differ. This is not a harmless warning.

The protocol-7 ABI is the legacy 32-bit-only mode. The normal mixed-width ABI uses protocol 8, introduced by upstream Binder changes in February 2014, before Android 5.0 was released. This makes protocol 8 plausible for Lollipop's ARM64 userspace; the kernel's v8 value is not, by itself, evidence of a mismatch. The exact `android-5.0.0_r1` imported header is still needed to close this question.

This was subsequently closed by a direct comparison of the exact AOSP `android-5.0.0_r1` Bionic header with the pinned MiCode kernel UAPI. The common protocol-v8 structures and ioctl payloads match for the normal ARM64 path. This is a source/compile-time result, not a device runtime sign-off.

### Candidate engineering path

Do not remove the version check or change protocol constants speculatively. Compare the complete Lollipop Binder UAPI structures and ioctl definitions with the 4.19 kernel UAPI first. On ARM64, pointer/size fields must remain wide enough for the target ABI. Only patch a demonstrated mismatch, then validate with a small Binder client/server test before attempting the Android framework.

Do not enable the 32-bit legacy Binder mode as a shortcut on an ARM64 userspace build. That mode is intended for a fully compatible 32-bit Binder wire ABI and is not interchangeable with normal ARM64 operation.

## 2. Ashmem and ION

The selected vendor defconfig explicitly enables:
- `CONFIG_ASHMEM=y`
- `CONFIG_ION=y`

These are useful building blocks for an older Android userspace. They do not prove that the exact Lollipop userspace libraries and Qualcomm display blobs agree on allocator ioctls, heap names, cache maintenance, mapping behavior, or buffer lifetime. Those remain separate ABI checks.

## 3. Sync files, KGSL fences and software sync

### What is present

- The kernel tree contains the dma-buf `sync_file` implementation and UAPI.
- Qualcomm KGSL has `kgsl_sync.c`, and its build is conditional on `CONFIG_SYNC_FILE`.
- The Kona display config fragment `techpack/display/config/konadisp.conf` explicitly sets `CONFIG_SYNC_FILE=y`.
- The kernel Kconfig defines `CONFIG_SW_SYNC` as a separate optional feature. It depends on both `CONFIG_SYNC_FILE` and `CONFIG_DEBUG_FS`, defaults to disabled, and the dma-buf Makefile only compiles `sw_sync.o` when it is enabled.
- The inspected `kona_defconfig` and `konadisp.conf` do not explicitly enable `CONFIG_SW_SYNC`.

### Implication

Hardware sync_file/KGSL fence support is present in the intended display build configuration. The optional software-sync timeline is a separate question and is not explicitly enabled by the inspected config fragments. If Lollipop's legacy libsync or a HAL path needs the software timeline device, it may need `CONFIG_SW_SYNC=y` and the corresponding device-node/permissions setup.

The final merged kernel `.config` is authoritative. Config fragments alone do not prove the final value after the full build system processes every fragment and override.

## 4. Binder devices and service separation

The kernel's Binder Kconfig defaults the device list to `binder,hwbinder,vndbinder`. Lollipop's original framework primarily expects the legacy Binder service path; modern vendor services may expect separate HIDL Binder contexts. The device-node setup and service model therefore need a deliberate plan. The existence of BinderFS is not itself proof that the legacy `/dev/binder` path is created correctly.

## 5. Compatibility assessment

| Area | Source finding | Assessment |
|---|---|---|
| Binder enabled | Yes | Good baseline |
| Binder protocol | Kernel reports v8 in normal ARM64 mode; upstream v8 ABI predates Lollipop | Protocol-v8 common ABI/layout comparison passed; final config and runtime remain open |
| 32-bit compatibility | `CONFIG_COMPAT=y`; separate from Binder protocol selection | Not a fix by itself |
| Ashmem | Enabled | Positive, ABI still to test |
| ION | Enabled | Positive, heap/API compatibility unverified |
| sync_file | Explicitly enabled in Kona display config | Positive |
| KGSL sync fences | Source present and conditional on sync_file | Positive |
| SW_SYNC | Source exists, config option defaults off; not explicit in inspected fragments | Must inspect final config and possibly enable |
| Graphics HAL | Modern display stack differs substantially from Lollipop HWC/gralloc | High risk |

## 6. Required gates before an Android userspace boot

1. Compare exact Android 5.0 Binder UAPI headers against the kernel's current UAPI.
2. Confirm the protocol constant, typedef widths, ioctl numbers, command enums and structure layouts.
3. Patch only any demonstrated incompatibility, then build and run a minimal Binder IPC test against the intended kernel interface.
4. Produce the final merged kernel config and verify `CONFIG_SYNC_FILE`, `CONFIG_SW_SYNC`, `CONFIG_DEBUG_FS`, `CONFIG_ASHMEM`, `CONFIG_ION`, and Binder options.
5. Check the actual device nodes and permissions from the diagnostic ramdisk.
6. Only then proceed to display/gralloc bring-up.

No image has been built, no Binder test has run on hardware, and no partition has been modified.


## 7. Source-level confirmation of the failure mode

The AOSP libbinder `ProcessState::open_driver()` implementation checks `BINDER_VERSION` immediately after opening `/dev/binder`. It closes the descriptor if the returned protocol value differs from `BINDER_CURRENT_PROTOCOL_VERSION`. This confirms that a protocol mismatch prevents that userspace process from using Binder; it is not merely a logged compatibility warning.

Source:
- AOSP libbinder implementation showing the strict version check: https://android.googlesource.com/platform/frameworks/base/+/9284dec737da58a92b3aa916a357e700d291a68a/libs/binder/ProcessState.cpp
- Kernel UAPI defining protocol 8 for normal 64-bit Binder and protocol 7 under `BINDER_IPC_32BIT`: https://android.googlesource.com/kernel/msm/+/00b3ef62c0c960605ec906ab7f3151d79daf0ae5/include/uapi/linux/android/binder.h

The exact Android 5.0.0_r1 source tag could not be retrieved through the available source viewer during this pass. The February 2014 upstream change series establishes that protocol 8 existed before Lollipop, but does not substitute for inspecting the exact imported tag. Therefore the Lollipop-side constant and full ioctl/structure layout remain open. Do not assume either a v7 mismatch or complete v8 compatibility without that comparison.


## 8. Exact AOSP 5.0.0_r1 Binder UAPI comparison (2026-12-07)

The exact Bionic-imported header at `aosp-mirror/platform_bionic`, tag `android-5.0.0_r1`, was retrieved and compared with the Xiaomi SM8250 kernel UAPI header at commit `f3d39dae3253e7f8bb623eb83a146088f3174148`.

Confirmed for the normal non-`BINDER_IPC_32BIT` ABI:
- Both headers define protocol version 8 and use 64-bit `binder_size_t` and `binder_uintptr_t`.
- The common transaction structures have matching field order and widths, including `flat_binder_object`, `binder_write_read`, `binder_transaction_data`, `binder_ptr_cookie`, and packed `binder_handle_cookie`.
- The shared ioctl command encodings and payload sizes used by the basic Lollipop transaction path agree, including `BINDER_WRITE_READ`, `BINDER_VERSION`, `BC_TRANSACTION`, `BC_FREE_BUFFER`, and `BC_REQUEST_DEATH_NOTIFICATION`.
- The kernel header adds later object types, metadata structures, and commands. Their presence does not alter the common Lollipop structures listed above.

This supersedes the earlier statement in this document that the exact Lollipop header comparison remained open. The source-level Binder protocol/layout comparison is now closed for the listed common ABI. It is not a runtime sign-off: the final generated kernel config, actual device nodes and permissions, ioctl behavior, and a real Binder transaction remain untested on hardware. The ARMv7/ARM64 compile-time probe passed in CI #395; a device-side Binder ioctl/transaction test remains pending until a reviewed temporary-boot image exists.

Sources:
- AOSP 5.0.0_r1 Bionic header: https://github.com/aosp-mirror/platform_bionic/blob/android-5.0.0_r1/libc/kernel/uapi/linux/binder.h
- Xiaomi kernel UAPI header: https://github.com/xiaomi-sm8250-devs/android_kernel_xiaomi_sm8250/blob/f3d39dae3253e7f8bb623eb83a146088f3174148/include/uapi/linux/android/binder.h
- Current official Xiaomi build-source header (byte-for-byte identical at the pinned commits): https://github.com/MiCode/Xiaomi_Kernel_OpenSource/blob/db67ca6001320efc1f945c270635434fc403a9d4/include/uapi/linux/android/binder.h
