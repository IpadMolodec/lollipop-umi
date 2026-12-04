# Android 5.0 product configuration audit

Date: 2026-12-04
Source baseline: AOSP tag `android-5.0.0_r1`

## Verified

- `core/product.mk` documents that `AndroidProducts.mk` exposes product makefiles through `PRODUCT_MAKEFILES`; the product filename can be listed without an explicit product-name prefix.
- `target/product/full_base.mk` inherits `generic_no_telephony.mk`.
- `generic_no_telephony.mk` inherits `core.mk`, which inherits `core_base.mk`.
- `core_minimal.mk` sets `ro.zygote=zygote32` and installs the 32-bit zygote init script.
- `target/product/core_64_bit.mk` explicitly says it must be inherited before the chain leading to `core_minimal.mk`. It selects `ro.zygote=zygote64_32`, installs `init.zygote64_32.rc`, and enables 32-bit and 64-bit app support.
- The AOSP `aosp_arm64.mk` product follows this order: `core_64_bit.mk` first, then its other product inheritance.

## Change applied

`device/xiaomi/umi/aosp_umi.mk` now inherits `core_64_bit.mk` before `full_base.mk`. Without this, the generic Lollipop product chain would select the 32-bit-only zygote by default, an unsuitable baseline for the Mi 10's ARM64 target.

## Legacy lunch-menu registration

The exact AOSP `android-5.0.0_r1` `build/envsetup.sh` was inspected. At the end of the script it searches `device` and `vendor` (maximum depth 4) for files named `vendorsetup.sh` and sources them. The legacy `add_lunch_combo` function is therefore the correct registration mechanism for this tag; the newer `COMMON_LUNCH_CHOICES` mechanism must not be substituted.

Added `device/xiaomi/umi/vendorsetup.sh`:

```sh
add_lunch_combo aosp_umi-eng
```

The file was committed and fetched back from GitHub. This verifies registration with the legacy lunch menu at source level, but does not yet verify that `lunch aosp_umi-eng` can parse the complete product.

AOSP source: https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/envsetup.sh

## Still unverified

- No full Android 5.0 product parse/build has been run.
- Android 5.0.0_r1 `core.mk` already adds `Launcher2` to `PRODUCT_PACKAGES`; the device product no longer explicitly requests `Launcher3`, whose exact module presence at this tag was not verified.
- The `core_64_bit.mk` configuration permits 64-bit apps but its own comment says app JNI is still built 32-bit-only for now. Vendor HAL/service ABI requirements remain a separate compatibility task.
- This change does not make the device tree bootable and does not validate the kernel, boot image, Binder, or display path.

## Source files

- AOSP `core/product.mk`: https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/core/product.mk
- AOSP `full_base.mk`: https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/target/product/full_base.mk
- AOSP `generic_no_telephony.mk`: https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/target/product/generic_no_telephony.mk
- AOSP `core_minimal.mk`: https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/target/product/core_minimal.mk
- AOSP `core_64_bit.mk`: https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/target/product/core_64_bit.mk
- AOSP `aosp_arm64.mk`: https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/target/product/aosp_arm64.mk


## Launcher selection correction

The Lollipop 5.0.0_r1 `core.mk` explicitly includes `Launcher2`. The device product therefore relies on that inherited package rather than explicitly requesting `Launcher3`. This avoids a possible missing-module build error and keeps the first boot target aligned with the actual Lollipop product definition.
