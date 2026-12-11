# Initial ARM64 board baseline for Xiaomi Mi 10 (umi).
#
# Deliberately incomplete. Do not use this configuration to build or boot
# a device image until the exact stock boot image, kernel/DTB arrangement,
# partition layout, and required kernel settings have been verified.
#
# Architecture defaults are aligned with the AOSP android-5.0.0_r1
# generic_arm64 board. Keep CPU tuning generic until the exact compiler
# support and Kryo 585 tuning flags are validated.

# AOSP r1's ARM64 and secondary ARM combo makefiles both append flags
# through a shared, unprefixed arch_variant_cflags variable. Freeze the
# primary flag list before combo selection so the later ARMv7 include cannot
# leak -march=armv7-a/-mfpu=neon into AArch64 compilation. Preserve any
# flags already supplied by the build environment or product.
TARGET_GLOBAL_CFLAGS := $(TARGET_GLOBAL_CFLAGS)

TARGET_ARCH := arm64
TARGET_ARCH_VARIANT := armv8-a
TARGET_CPU_VARIANT := generic
TARGET_CPU_ABI := arm64-v8a

TARGET_2ND_ARCH := arm
TARGET_2ND_ARCH_VARIANT := armv7-a-neon
TARGET_2ND_CPU_VARIANT := generic
TARGET_2ND_CPU_ABI := armeabi-v7a
TARGET_2ND_CPU_ABI2 := armeabi

# Match the normal 64-bit Binder ABI. The exact AOSP 5.0.0_r1 vs Mi 10
# kernel UAPI source audit confirms protocol v8 and the shared transaction
# layouts/ioctls. Compile-time target probes and device runtime tests remain.
TARGET_USES_64_BIT_BINDER := true

TARGET_NO_BOOTLOADER := true

# The Android 5.0 software-display bring-up deliberately runs the
# SurfaceFlinger executable in the 32-bit secondary ABI. The AOSP r1
# SurfaceFlinger Android.mk gates LOCAL_32_BIT_ONLY on this board variable.
TARGET_32_BIT_SURFACEFLINGER := true
