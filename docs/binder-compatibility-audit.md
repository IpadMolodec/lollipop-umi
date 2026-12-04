# Binder compatibility audit

Date: 2026-12-04
Target kernel source: `xiaomi-sm8250-devs/android_kernel_xiaomi_sm8250`, branch `lineage-20`

## Confirmed on the Mi 10 kernel side

- The target kernel UAPI header is `include/uapi/linux/android/binder.h`.
- It defines `BINDER_CURRENT_PROTOCOL_VERSION 8` for the normal 64-bit Binder ABI.
- The legacy `BINDER_IPC_32BIT` mode selects protocol version 7.
- The target kernel's normal ARM64 configuration does not intentionally select the legacy 32-bit Binder mode (the separate Kconfig option is not enabled in the reviewed defconfig).
- The driver implements the Binder ioctl interface and exposes the modern UAPI structures. Its header includes later additions such as buffer-object / FD-array metadata and node-info ioctls; these are not required merely to use the basic transaction path.

## Historical compatibility evidence

The upstream Binder change series from February 2014 introduced `binder_size_t` and `binder_uintptr_t`, protocol version 8 for the mixed 32/64-bit-capable ABI, and retained version 7 for the old 32-bit-only ABI. The patch description explicitly identifies the old API as Android 4.4 and earlier. This predates the Android 5.0 release and is consistent with using the 64-bit Binder ABI on an ARM64 Lollipop target.

Reference: https://lkml.iu.edu/hypermail/linux/kernel/1402.2/00785.html

## Current assessment

**No confirmed Binder protocol-version blocker has been found for a 64-bit Lollipop userspace.** The Mi 10 kernel reports the version-8 ABI expected by the post-change Binder interface.

This is not yet a full compatibility sign-off. The exact `android-5.0.0_r1` Bionic-cleaned Binder header and every ioctl/structure layout still need a byte-for-byte comparison with the target kernel UAPI. Also, the final kernel config and actual driver runtime have not been tested on the phone.

Do not force `BINDER_IPC_32BIT`, change the protocol version, or bypass libbinder's version check as a workaround. Those would risk creating a mismatched ABI rather than solving one.

## Next verification

1. Retrieve the exact Android 5.0.0_r1 Binder UAPI as imported into Bionic.
2. Compare typedef widths, all structures, ioctl numbers and command enums against the Mi 10 kernel header.
3. Build a tiny ABI probe for ARM64 and, if required, ARM32 compat.
4. Only then mark Binder compatibility as validated.

## Target kernel source

https://github.com/xiaomi-sm8250-devs/android_kernel_xiaomi_sm8250/blob/lineage-20/include/uapi/linux/android/binder.h
