# Initial ARM64 board baseline for Xiaomi Mi 10 (umi).
#
# Deliberately incomplete. Do not use this configuration to build or boot
# a device image until the exact stock boot image, kernel/DTB arrangement,
# partition layout, and required kernel settings have been verified.
#
# Architecture defaults are aligned with the AOSP android-5.0.0_r1
# generic_arm64 board. Keep CPU tuning generic until the exact compiler
# support and Kryo 585 tuning flags are validated.

TARGET_ARCH := arm64
TARGET_ARCH_VARIANT := armv8-a
TARGET_CPU_VARIANT := generic
TARGET_CPU_ABI := arm64-v8a

TARGET_2ND_ARCH := arm
TARGET_2ND_ARCH_VARIANT := armv7-a-neon
TARGET_2ND_CPU_VARIANT := generic
TARGET_2ND_CPU_ABI := armeabi-v7a
TARGET_2ND_CPU_ABI2 := armeabi

# Match the 64-bit Binder ABI selected by the normal ARM64 kernel UAPI.
# Exact Lollipop header/layout compatibility still requires a separate audit.
TARGET_USES_64_BIT_BINDER := true

TARGET_NO_BOOTLOADER := true
