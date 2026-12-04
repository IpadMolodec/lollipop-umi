# Minimal Android 5.0 product definition for Xiaomi Mi 10 (umi).
#
# This is an initial source-tree scaffold, not a bootable device configuration.
# Hardware, boot image, kernel, partition, and vendor settings must be added
# only after they have been verified against the target firmware and kernel.

# Enable the 64-bit primary / 32-bit secondary zygote before inheriting
# full_base.mk, whose generic_no_telephony -> core_minimal chain defaults
# ro.zygote back to zygote32. Android 5.0's core_64_bit.mk documents that
# this inheritance must precede the core_minimal chain.
$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base.mk)

PRODUCT_NAME := aosp_umi
PRODUCT_DEVICE := umi
PRODUCT_BRAND := Xiaomi
PRODUCT_MODEL := Mi 10
PRODUCT_MANUFACTURER := Xiaomi

# full_base.mk -> generic_no_telephony.mk -> core.mk already includes
# Launcher2 in the Android 5.0.0_r1 product chain. Avoid requesting the
# newer Launcher3 module explicitly until its exact tag/module is verified.
# Optional hardware/vendor packages are intentionally deferred.
