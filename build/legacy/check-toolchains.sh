#!/bin/sh
# Verify the pinned Android 5.0.0_r1 target compilers execute on the legacy
# Ubuntu Trusty host and emit the expected ARM target object files.
set -eu

ROOT=/tmp/lollipop-umi-aosp-toolchains
rm -rf "$ROOT"
mkdir -p "$ROOT"

git clone --depth 1 --branch android-5.0.0_r1 \
  https://android.googlesource.com/platform/prebuilts/gcc/linux-x86/aarch64/aarch64-linux-android-4.9 \
  "$ROOT/aarch64"
git clone --depth 1 --branch android-5.0.0_r1 \
  https://android.googlesource.com/platform/prebuilts/gcc/linux-x86/arm/arm-linux-androideabi-4.8 \
  "$ROOT/armv7"

A64="$ROOT/aarch64/bin/aarch64-linux-android-gcc"
A32="$ROOT/armv7/bin/arm-linux-androideabi-gcc"
A64XX="$ROOT/aarch64/bin/aarch64-linux-android-g++"
A32XX="$ROOT/armv7/bin/arm-linux-androideabi-g++"

"$A64" --version
"$A32" --version
"$A64XX" --version
"$A32XX" --version

cat > "$ROOT/probe.c" <<'EOF'
int lollipop_toolchain_probe(void) { return 21; }
EOF
cat > "$ROOT/probe.cpp" <<'EOF'
extern "C" int lollipop_cpp_toolchain_probe() { return 21; }
EOF

"$A64" -fPIC -march=armv8-a -c "$ROOT/probe.c" -o "$ROOT/probe-arm64.o"
"$A64XX" -fPIC -march=armv8-a -c "$ROOT/probe.cpp" -o "$ROOT/probe-cpp-arm64.o"
"$A32" -fPIC -march=armv7-a -mthumb -mfpu=neon -mfloat-abi=softfp \
  -c "$ROOT/probe.c" -o "$ROOT/probe-armv7.o"
"$A32XX" -fPIC -march=armv7-a -mthumb -mfpu=neon -mfloat-abi=softfp \
  -c "$ROOT/probe.cpp" -o "$ROOT/probe-cpp-armv7.o"

readelf -h "$ROOT/probe-arm64.o" | grep -q 'Machine:.*AArch64'
readelf -h "$ROOT/probe-cpp-arm64.o" | grep -q 'Machine:.*AArch64'
readelf -h "$ROOT/probe-armv7.o" | grep -q 'Machine:.*ARM'
readelf -h "$ROOT/probe-cpp-armv7.o" | grep -q 'Machine:.*ARM'

file "$ROOT"/probe*.o
echo "Pinned AOSP r1 ARM64 and ARMv7 C/C++ compilers execute and emit valid target objects."
