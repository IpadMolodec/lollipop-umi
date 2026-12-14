#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT HUP INT TERM
CXX=${CXX:-c++}
FLAGS="-std=c++11 -Wall -Wextra -Werror ${SANITIZERS:--fsanitize=address,undefined}"

"$CXX" $FLAGS -I"$ROOT" "$ROOT/fbdev_blit.cpp" \
    "$ROOT/tests/fbdev_blit_test.cpp" -o "$TMP/fbdev-blit-test"
"$TMP/fbdev-blit-test"
echo "PASS: fbdev blit host tests"

"$CXX" $FLAGS -I"$ROOT" \
    "$ROOT/tests/fbdev_geometry_test.cpp" -o "$TMP/fbdev-geometry-test"
"$TMP/fbdev-geometry-test"
echo "PASS: fbdev geometry host tests"

if [ -n "${AOSP_LIBHARDWARE_INCLUDE:-}" ] && [ -n "${AOSP_SYSTEM_CORE_INCLUDE:-}" ]; then
    "$CXX" $FLAGS -I"$ROOT" \
        -I"$AOSP_LIBHARDWARE_INCLUDE" -I"$AOSP_SYSTEM_CORE_INCLUDE" \
        "$ROOT/tests/gralloc_handle_test.cpp" -o "$TMP/gralloc-handle-test"
    "$TMP/gralloc-handle-test"
    echo "PASS: gralloc handle host tests"
else
    echo "SKIP: gralloc handle tests (set AOSP_LIBHARDWARE_INCLUDE and AOSP_SYSTEM_CORE_INCLUDE)"
fi
