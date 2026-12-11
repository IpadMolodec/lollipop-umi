#!/usr/bin/env bash
# Fetch only the three AOSP r1 repositories touched by local patches, at the
# exact revisions declared by android-5.0.0_r1, then verify every patch.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
MANIFEST="${1:-/tmp/aosp-r1-manifest/default.xml}"
WORK="${2:-/tmp/aosp-r1-patch-checkout}"
mkdir -p "$WORK"

python3 - "$MANIFEST" <<'PY' > "$WORK/projects.tsv"
import sys
import xml.etree.ElementTree as ET
from urllib.parse import urljoin

root = ET.parse(sys.argv[1]).getroot()
default = root.find("default")
default_remote = default.get("remote") if default is not None else None
default_revision = default.get("revision") if default is not None else None
remotes = {n.get("name"): n.get("fetch") for n in root.findall("remote")}
wanted = ("frameworks/native", "frameworks/base", "packages/apps/Launcher2")
projects = { (p.get("path") or p.get("name")): p for p in root.findall("project") }
for path in wanted:
    p = projects.get(path)
    if p is None:
        raise SystemExit("manifest missing patch target: " + path)
    remote = p.get("remote") or default_remote
    revision = p.get("revision") or default_revision
    fetch = remotes.get(remote)
    if fetch:
        fetch = urljoin("https://android.googlesource.com/platform/manifest", fetch.rstrip("/") + "/").rstrip("/")
    name = p.get("name")
    if not fetch or not revision or not name:
        raise SystemExit("incomplete manifest entry: " + path)
    print("{}\t{}\t{}\t{}".format(path, fetch.rstrip("/"), name, revision))
PY

while IFS=$'\t' read -r path fetch name revision; do
    dest="$WORK/$path"
    mkdir -p "$(dirname "$dest")"
    if [[ ! -d "$dest/.git" ]]; then
        git init "$dest"
        git -C "$dest" remote add origin "$fetch/$name"
    fi
    echo "[FETCH] $path at $revision"
    git -C "$dest" fetch --depth=1 origin "$revision"
    git -C "$dest" checkout --detach FETCH_HEAD
done < "$WORK/projects.tsv"

check_patch() {
    local tree="$1" patch="$2" label="$3" zero="${4:-false}"
    # These repository patches intentionally use zero-context hunks.
    # Git requires --unidiff-zero to validate/apply them.
    git -C "$tree" apply --unidiff-zero --check "$patch"
    echo "[PATCH OK] $label"
}
NATIVE="$WORK/frameworks/native"
BASE="$WORK/frameworks/base"
LAUNCHER="$WORK/packages/apps/Launcher2"
check_patch "$NATIVE" "$ROOT/patches/frameworks-native/0001-umi-select-libagl-software-renderer.patch" "EGL software renderer selection"
check_patch "$NATIVE" "$ROOT/patches/frameworks-native/0002-umi-software-layer-buffer-usage.patch" "SurfaceFlinger software layer usage"
check_patch "$NATIVE" "$ROOT/patches/frameworks-native/0003-umi-software-framebuffer-usage.patch" "SurfaceFlinger framebuffer usage" true
check_patch "$NATIVE" "$ROOT/patches/frameworks-native/0004-umi-disable-callstack-for-disabled-region-validation.patch" "legacy CallStack compatibility"
echo "[DIAGNOSTIC] SystemUI hardware acceleration declarations in pinned AOSP source:"
grep -n -C 2 "hardwareAccelerated" "$BASE/packages/SystemUI/AndroidManifest.xml" || true
check_patch "$BASE" "$ROOT/patches/frameworks-base/0001-disable-systemui-hwui-for-software-first-boot.patch" "SystemUI software rendering"
check_patch "$BASE" "$ROOT/patches/frameworks-base/0002-umi-software-wallpaper-service.patch" "CPU wallpaper service"
check_patch "$LAUNCHER" "$ROOT/patches/launcher2/0001-disable-hwui-for-software-first-boot.patch" "Launcher2 software rendering"
echo "All 7 patches apply to the exact manifest-pinned Android 5.0.0_r1 source revisions."
