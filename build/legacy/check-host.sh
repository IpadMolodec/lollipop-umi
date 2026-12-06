#!/bin/sh
# Read-only validation for the Android 5.0 legacy build host.
# This checks prerequisites only; it does not sync or build AOSP.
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

check 'JAVA_HOME is set to an existing JDK directory' sh -c 'test -n "${JAVA_HOME:-}" && test -x "$JAVA_HOME/bin/java" && test -x "$JAVA_HOME/bin/javac"'
check 'JDK java is version 7' sh -c '"$JAVA_HOME/bin/java" -version 2>&1 | grep -F 1.7.'
check 'JDK javac is version 7' sh -c '"$JAVA_HOME/bin/javac" -version 2>&1 | grep -E "^javac 1\\.7\\."'
check 'JDK tools.jar available' sh -c 'test -f "$JAVA_HOME/lib/tools.jar"'
check 'Java and javac resolve from JAVA_HOME' sh -c 'command -v java >/dev/null && command -v javac >/dev/null && test "$(readlink -f "$(command -v java)")" = "$(readlink -f "$JAVA_HOME/bin/java")" && test "$(readlink -f "$(command -v javac)")" = "$(readlink -f "$JAVA_HOME/bin/javac")"'
check 'Python 2 available' sh -c 'python --version 2>&1 | grep -E "^Python 2\\."'
check 'GNU make available' sh -c 'make --version | head -1 | grep "GNU Make"'
check 'C compiler available' sh -c 'command -v gcc'
check 'C++ compiler available' sh -c 'command -v g++'

tmpdir=$(mktemp -d /tmp/lollipop-umi-host-check.XXXXXX)
trap 'rm -rf "$tmpdir"' EXIT HUP INT TERM
check '32-bit C compiler can link and run' sh -c 'printf "int main(void){return 0;}\\n" | gcc -m32 -x c - -o "$1/test-c32" && "$1/test-c32"' sh "$tmpdir"
check '32-bit C++ compiler can link and run' sh -c 'printf "int main(){return 0;}\\n" | g++ -m32 -x c++ - -o "$1/test-cxx32" && "$1/test-cxx32"' sh "$tmpdir"

check 'Container OS metadata available' sh -c 'test -r /etc/os-release'
if [ -r /etc/os-release ]; then
    . /etc/os-release
    printf 'Container OS: %s %s\n' "${ID:-unknown}" "${VERSION_ID:-unknown}"
fi
printf 'Java: '; "$JAVA_HOME/bin/java" -version 2>&1 | head -1
printf 'Javac: '; "$JAVA_HOME/bin/javac" -version 2>&1
printf 'Python: '; python --version 2>&1
printf 'Make: '; make --version | head -1
printf 'Git: '; git --version
printf 'GCC: '; gcc --version | head -1
printf 'G++: '; g++ --version | head -1

echo 'Capacity snapshot (informational; no source sync is started):'
df -h /work 2>/dev/null || df -h .
if command -v free >/dev/null 2>&1; then
    free -h
else
    echo '[INFO] free(1) is unavailable; memory capacity was not measured.'
fi

if [ "$fail" -ne 0 ]; then
    echo 'Host validation failed. Do not start an AOSP source sync/build.'
    exit 1
fi

echo 'Legacy host preflight passed. This does NOT prove that android-5.0.0_r1 builds.'
echo 'Review the capacity snapshot before any source sync; record available disk and RAM.'
echo 'Next: validate the pinned AOSP prebuilts, then build an unmodified generic ARM64 target.'
