#!/bin/sh
# Read-only validation for the Android 5.0 legacy build host.
set -eu

fail=0
check() {
    label=$1
    shift
    if "$@" >/dev/null 2>&1; then
        printf '[OK]   %s\n' "$label"
    else
        printf '[FAIL] %s\n' "$label"
        fail=1
    fi
}

printf 'Host: '
uname -a
printf 'Architecture: '
uname -m

[ "$(uname -m)" = x86_64 ] || {
    echo '[FAIL] Android 5.0 bundled host tools require x86_64 Linux.'
    fail=1
}

check 'Java runtime available' sh -c 'command -v java'
check 'Python 2 available' sh -c 'python --version 2>&1 | grep -E "^Python 2\."'
check 'GNU make available' sh -c 'make --version | head -1 | grep "GNU Make"'
check 'C compiler available' sh -c 'command -v gcc'
check 'C++ compiler available' sh -c 'command -v g++'
check '32-bit compiler support' sh -c 'printf "int main(void){return 0;}\n" | gcc -m32 -x c - -o /tmp/lollipop-umi-m32-check && /tmp/lollipop-umi-m32-check; r=$?; rm -f /tmp/lollipop-umi-m32-check; exit $r'
check 'Docker is not required inside container' sh -c 'test -r /etc/os-release'

if [ "$fail" -ne 0 ]; then
    echo 'Host validation failed. Do not start an AOSP source sync/build.'
    exit 1
fi

echo 'Basic host checks passed. This does NOT prove that android-5.0.0_r1 builds.'
echo 'Next: test the exact bundled prebuilts and build a generic ARM64 target.'
