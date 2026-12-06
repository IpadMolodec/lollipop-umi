#!/bin/sh
# Reproducible, device-independent build probe for Xiaomi's published Mi 10 kernel.
# This builds only the kernel Image in a disposable CI workspace. It never
# interacts with a phone and does not assemble or flash an Android boot image.
set -eu

KERNEL_REPO=https://github.com/MiCode/Xiaomi_Kernel_OpenSource.git
KERNEL_COMMIT=db67ca6001320efc1f945c270635434fc403a9d4
TOOLCHAIN_REPO=https://android.googlesource.com/platform/prebuilts/gcc/linux-x86/aarch64/aarch64-linux-android-4.9
TOOLCHAIN_TAG=android-5.0.0_r1
ROOT=/tmp/lollipop-umi-kernel-probe
KERNEL="$ROOT/kernel"
TOOLCHAIN="$ROOT/aarch64-gcc"

rm -rf "$ROOT"
mkdir -p "$ROOT"

git init "$KERNEL"
git -C "$KERNEL" remote add origin "$KERNEL_REPO"
git -C "$KERNEL" fetch --depth 1 origin "$KERNEL_COMMIT"
git -C "$KERNEL" checkout --detach FETCH_HEAD
ACTUAL=$(git -C "$KERNEL" rev-parse HEAD)
[ "$ACTUAL" = "$KERNEL_COMMIT" ] || {
    echo "Unexpected kernel revision: $ACTUAL"
    exit 1
}
printf 'Kernel revision: %s\n' "$ACTUAL"

# The pinned vendor tree has two warnings rejected by its GCC wrapper:
# an old-style empty parameter list and a debug printf with pid_t vs %llu.
# Apply narrow, deterministic source fixes without weakening warning checks.
sed -i 's/static char \*hw_item_dump()/static char *hw_item_dump(void)/' "$KERNEL/arch/arm64/kernel/hwconf_manager.c"
sed -i 's/#define SCHED_PRINT(arg)        printk_deferred("%s=%llu", #arg, arg)/#define SCHED_PRINT(arg)        printk_deferred("%s=%llu", #arg, (unsigned long long)(arg))/' "$KERNEL/kernel/sched/walt.h"
grep -Fq 'static char *hw_item_dump(void)' "$KERNEL/arch/arm64/kernel/hwconf_manager.c"
grep -Fq '(unsigned long long)(arg)' "$KERNEL/kernel/sched/walt.h"
echo "Applied two narrow GCC 4.9 compatibility fixes."

grep -E '^(VERSION|PATCHLEVEL|SUBLEVEL) =' "$KERNEL/Makefile" | head -3

git clone --depth 1 --branch "$TOOLCHAIN_TAG" "$TOOLCHAIN_REPO" "$TOOLCHAIN"
export PATH="$TOOLCHAIN/bin:$PATH"
CROSS_COMPILE=aarch64-linux-android-
"${CROSS_COMPILE}gcc" --version | head -1

cd "$KERNEL"
make ARCH=arm64 CROSS_COMPILE="$CROSS_COMPILE" umi_user_defconfig
make ARCH=arm64 CROSS_COMPILE="$CROSS_COMPILE" olddefconfig

require_y() {
    grep -qx "$1=y" .config || {
        echo "Required kernel option missing after olddefconfig: $1"
        exit 1
    }
}
require_y CONFIG_ARM64
require_y CONFIG_ARCH_KONA
require_y CONFIG_ANDROID_BINDER_IPC
require_y CONFIG_ASHMEM
require_y CONFIG_ION
require_y CONFIG_QCOM_KGSL
require_y CONFIG_BUILD_ARM64_UNCOMPRESSED_KERNEL

echo "Resolved UMI kernel configuration:"
grep -E '^(CONFIG_(ANDROID_BINDER_IPC|ANDROID_BINDER_IPC_32BIT|ASHMEM|ION|QCOM_KGSL|SYNC_FILE|SW_SYNC|DEBUG_FS|BUILD_ARM64_UNCOMPRESSED_KERNEL))=' .config || true
grep -E '^# CONFIG_(ANDROID_BINDER_IPC_32BIT|SYNC_FILE|SW_SYNC|DEBUG_FS) is not set$' .config || true

echo "Building ARM64 Image with the pinned AOSP r1 GCC 4.9 toolchain..."
make -j2 ARCH=arm64 CROSS_COMPILE="$CROSS_COMPILE" Image
test -s arch/arm64/boot/Image
sha256sum arch/arm64/boot/Image
ls -lh arch/arm64/boot/Image
echo "UMI kernel Image build passed. This is not a boot.img and has not been tested on hardware."
