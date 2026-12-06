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

check 'Java 7 runtime available' sh -c 'java -version 2>&1 | grep -E "version \"1\.7\."'
check 'Java compiler is version 7' sh -c 'javac -version 2>&1 | grep -E "^javac 1\\.7\\."'
check 'JDK tools.jar available' sh -c 'test -n "$JAVA_HOME" && test -f "$JAVA_HOME/lib/tools.jar"'
check 'Python 2 available' sh -c 'python --version 2>&1 | grep -E "^Python 2\."'
check 'GNU make available' sh -c 'make --version | head -1 | grep "GNU Make"'
check 'C compiler available' sh -c 'command -v gcc'
check 'C++ compiler available' sh -c 'command -v g++'
check '32-bit compiler support' sh -c 'printf "int main(void){return 0;}\n" | gcc -m32 -x c - -o /tmp/lollipop-umi-m32-check && /tmp/lollipop-umi-m32-check; r=$?; rm -f /tmp/lollipop-umi-m32-check; exit $r'
check 'Container OS metadata available' sh -c 'test -r /etc/os-release'

if [ "$fail" -ne 0 ]; then
    echo 'Host validation failed. Do not start an AOSP source sync/build.'
    exit 1
fi

echo 'Legacy host preflight passed. This does NOT prove that android-5.0.0_r1 builds.'
echo 'Next: validate the pinned AOSP prebuilts, then build an unmodified generic ARM64 target.'
