#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT HUP INT TERM
CXX=${CXX:-c++}
"$CXX" -std=c++11 -Wall -Wextra -Werror ${SANITIZERS:--fsanitize=address,undefined} \
    -I"$ROOT" "$ROOT/fbdev_blit.cpp" \
    "$ROOT/tests/fbdev_blit_test.cpp" -o "$TMP/fbdev-blit-test"
"$TMP/fbdev-blit-test"
echo "PASS: fbdev blit host tests"
