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

# Optional shared dependencies are not installed just because another
# module lists them in LOCAL_SHARED_LIBRARIES. Keep libutils' backtrace,
# unwind, and demangler runtime chain explicit in this minimal product.

# First-boot UI and the software display stack.
# SurfaceFlinger is explicitly 32-bit in the Android 5.0.0_r1 build, so
# libGLES_android is loaded from /system/lib/egl.
#
# Install the complete software EGL/GLES dependency set explicitly. The
# product is intentionally minimal, so do not rely on unrelated default
# packages to pull in the renderer's shared-library closure.
PRODUCT_PACKAGES += \
    Launcher2 \
    surfaceflinger \
    gralloc.umi \
    libEGL \
    libGLESv1_CM \
    libGLESv2 \
    libGLES_android \
    libGLES_trace \
    libETC1 \
    libpixelflinger \
    libui \
    libhardware \
    libsync \
    libutils \
    libbacktrace \
    libunwind \
    libunwind-ptrace \
    libgccdemangle \
    libcutils \
    liblog

# Opt into the CPU-only display path and select this product's gralloc HAL.
PRODUCT_PROPERTY_OVERRIDES += ro.umi.software_renderer=1
PRODUCT_PROPERTY_OVERRIDES += ro.hardware.gralloc=umi

# Other hardware/vendor packages are intentionally deferred.
