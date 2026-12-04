# Minimal Android 5.0 product definition for Xiaomi Mi 10 (umi).
#
# This is an initial source-tree scaffold, not a bootable device configuration.
# Hardware, boot image, kernel, partition, and vendor settings must be added
# only after they have been verified against the target firmware and kernel.

$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base.mk)

PRODUCT_NAME := aosp_umi
PRODUCT_DEVICE := umi
PRODUCT_BRAND := Xiaomi
PRODUCT_MODEL := Mi 10
PRODUCT_MANUFACTURER := Xiaomi

# Keep the first bring-up focused on reaching the home screen.
# Optional hardware/vendor packages are intentionally not listed here.
PRODUCT_PACKAGES += \
    Launcher3
