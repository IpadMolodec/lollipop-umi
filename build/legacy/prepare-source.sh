#!/bin/bash
# Overlay the UMI product and apply its pinned Android 5.0 patches to a clean
# android-5.0.0_r1 source checkout. This does not sync sources or build images.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
AOSP_ROOT="${1:-}"

if [[ -z "$AOSP_ROOT" ]]; then
    echo "Usage: $0 /path/to/android-5.0.0_r1" >&2
    exit 2
fi
AOSP_ROOT="$(cd "$AOSP_ROOT" && pwd)"

if [[ ! -f "$AOSP_ROOT/build/core/envsetup.mk" || ! -d "$AOSP_ROOT/.repo" ]]; then
    echo "Error: expected a synced AOSP 5.0 source tree at $AOSP_ROOT" >&2
    exit 2
fi

required=(
    "$AOSP_ROOT/frameworks/native/opengl/libs/EGL/Loader.cpp"
    "$AOSP_ROOT/frameworks/base/packages/SystemUI/AndroidManifest.xml"
    "$AOSP_ROOT/packages/apps/Launcher2/AndroidManifest.xml"
)
for file in "${required[@]}"; do
    if [[ ! -f "$file" ]]; then
        echo "Error: missing AOSP source file: $file" >&2
        echo "Use the android-5.0.0_r1 manifest, not a newer Android branch." >&2
        exit 2
    fi
done

for destination in "$AOSP_ROOT/device/xiaomi/umi" "$AOSP_ROOT/hardware/xiaomi/umi"; do
    if [[ -e "$destination" ]]; then
        echo "Error: refusing to overwrite existing path: $destination" >&2
        echo "Move it aside or use a clean AOSP checkout." >&2
        exit 2
    fi
done

apply_patch() {
    local tree="$1"
    local patch="$2"
    local label="$3"

    if git -C "$tree" apply --check "$patch" >/dev/null 2>&1; then
        git -C "$tree" apply "$patch"
        echo "[APPLIED] $label"
    elif git -C "$tree" apply --reverse --check "$patch" >/dev/null 2>&1; then
        echo "[PRESENT]  $label"
    else
        echo "Error: patch does not apply cleanly: $patch" >&2
        return 1
    fi
}

mkdir -p "$AOSP_ROOT/device/xiaomi" "$AOSP_ROOT/hardware/xiaomi"
cp -a "$PROJECT_ROOT/device/xiaomi/umi" "$AOSP_ROOT/device/xiaomi/umi"
cp -a "$PROJECT_ROOT/hardware/xiaomi/umi" "$AOSP_ROOT/hardware/xiaomi/umi"
echo "[COPIED]   device/xiaomi/umi"
echo "[COPIED]   hardware/xiaomi/umi"

apply_patch "$AOSP_ROOT/frameworks/native" \
    "$PROJECT_ROOT/patches/frameworks-native/0001-umi-select-libagl-software-renderer.patch" \
    "EGL software renderer selection"
apply_patch "$AOSP_ROOT/frameworks/native" \
    "$PROJECT_ROOT/patches/frameworks-native/0002-umi-software-layer-buffer-usage.patch" \
    "SurfaceFlinger software layer usage"
apply_patch "$AOSP_ROOT/frameworks/native" \
    "$PROJECT_ROOT/patches/frameworks-native/0003-umi-software-framebuffer-usage.patch" \
    "SurfaceFlinger framebuffer usage"
apply_patch "$AOSP_ROOT/frameworks/native" \
    "$PROJECT_ROOT/patches/frameworks-native/0004-umi-disable-callstack-for-disabled-region-validation.patch" \
    "legacy CallStack compatibility"
apply_patch "$AOSP_ROOT/frameworks/base" \
    "$PROJECT_ROOT/patches/frameworks-base/0001-disable-systemui-hwui-for-software-first-boot.patch" \
    "SystemUI software rendering"
apply_patch "$AOSP_ROOT/frameworks/base" \
    "$PROJECT_ROOT/patches/frameworks-base/0002-umi-software-wallpaper-service.patch" \
    "CPU wallpaper service"
apply_patch "$AOSP_ROOT/packages/apps/Launcher2" \
    "$PROJECT_ROOT/patches/launcher2/0001-disable-hwui-for-software-first-boot.patch" \
    "Launcher2 software rendering"

cat <<'EOF'
Source preparation complete.

Next, from the AOSP tree:
  source build/envsetup.sh
  lunch aosp_umi-eng

This only prepares source. It does not prove that the product config resolves,
that the full platform builds, or that a boot image is safe to run. Do not
flash partitions. The first device test remains temporary fastboot boot only,
after the stock boot layout, kernel/DTB, ramdisk and fstab have been verified.
EOF
