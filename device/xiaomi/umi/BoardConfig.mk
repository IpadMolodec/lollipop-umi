# Initial ARM64 board baseline for Xiaomi Mi 10 (umi).
#
# Deliberately incomplete. Do not use this configuration to build or boot
# a device image until the exact stock boot image, kernel/DTB arrangement,
# partition layout, and required kernel settings have been verified.

TARGET_ARCH := arm64
TARGET_ARCH_VARIANT := armv8-a
TARGET_CPU_ABI := arm64-v8a

TARGET_2ND_ARCH := arm
TARGET_2ND_ARCH_VARIANT := armv7-a-neon
TARGET_2ND_CPU_ABI := armeabi-v7a
TARGET_2ND_CPU_ABI2 := armeabi

TARGET_NO_BOOTLOADER := true
