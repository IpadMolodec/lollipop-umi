# Android 5.0 build environment feasibility

Date: 2026-12-04

## Official AOSP baseline

The archived AOSP setup guide for Android 5.x specifies:
- GNU/Linux as the recommended build host.
- Ubuntu 12.0 for Android 5.x in its historical host table.
- OpenJDK 7 for Android 5.x through Android 6.0.
- A Dockerfile-based environment as an option for Android 5.0 through 8.0.

AOSP's Docker tooling documentation describes an Ubuntu Trusty (14.04) image intended to build branches from Lollipop onward. This is useful evidence that a containerized legacy environment is a supported approach, but the difference between the historical Ubuntu 12.04 table and the Trusty Docker image means the exact AOSP 5.0 branch must be tested with a pinned environment rather than assuming either host is automatically correct.

References:
- https://source.android.com/docs/setup/start/older-versions
- https://android.googlesource.com/platform/build/+/android17-release/tools/docker

## Practical plan

1. Keep the legacy toolchain isolated in a disposable container or VM. Do not downgrade the host operating system.
2. Pin the AOSP tag, Java version, compiler/prebuilt tools, and required host packages.
3. Verify that the host architecture can execute the old AOSP prebuilt binaries. The official historical guidance is for a 64-bit Linux build environment; an ARM64 Android/Termux userspace must not be assumed to run x86_64 host tools natively.
4. First build a clean generic AOSP 5.0 target, with no Xiaomi device tree or proprietary blobs. This separates build-system failures from device-port failures.
5. Preserve build logs and exact tool versions so the generic build can be reproduced.
6. Only after a generic build works should the Mi 10 device tree and kernel integration be attempted.

## What is not established yet

- The Ubuntu 14.04 Trusty/OpenJDK 7 container has been built successfully and passed its read-only host preflight, including Java/Javac 7, `tools.jar`, Python 2, GNU make, GCC/G++, and 32-bit C/C++ compile-and-run checks.
- The exact AOSP r1 ARM64 GCC 4.9 and ARMv7 GCC 4.8 target compilers have executed and emitted valid target objects.
- The AOSP r1 product resolver and `lunch aosp_umi-eng` harness have passed; this is product/configuration resolution only.
- No complete AOSP source checkout or generic Android 5.0 image has been built.
- The hosted runner's available disk/RAM was measured and is insufficient for a full source sync/build.

## Consequence for the current workflow

A phone-only Termux/Debian environment is not a verified host for this 2014-era build system. The x86_64 Trusty container and target cross-toolchains have passed their bounded checks, but the full source sync/build still requires a much larger host and additional reproducibility pins. Do not start a full checkout on the current GitHub-hosted runner.

No device-side action is required for this work.


## Exact AOSP 5.0 host compiler requirements from the source tag

The matching `android-5.0.0_r1` build files were inspected:

- `core/combo/HOST_linux-x86_64.mk` configures 64-bit host compilation with `-m64` and uses the bundled x86_64 host GCC toolchain under `prebuilts/gcc/linux-x86/host/x86_64-linux-glibc2.11-4.6`.
- `core/combo/HOST_linux-x86.mk` configures 32-bit host compilation with `-m32`, SSE3, and `-march=prescott`, using the same bundled x86_64-hosted GCC toolchain to produce 32-bit host binaries.
- The target ARM64 compiler is a separate bundled AArch64 cross-toolchain selected by `TARGET_linux-arm64.mk`; it defaults to GCC 4.9 and does not replace the x86 host toolchains.

This confirms that an ARM64 Android/Termux environment is not a native build host for this unmodified build configuration. A candidate x86_64 Linux host must also be able to execute the legacy x86_64 prebuilts and link/run 32-bit x86 host tools. Merely having a 64-bit CPU or installing Java 7 is insufficient. The exact required compatibility packages and execution test remain to be established in a real environment.

The generic AOSP `generic_arm64/BoardConfig.mk` also sets `TARGET_NO_KERNEL := true` because that generic target has no device kernel. Do not copy that setting into the eventual Mi 10 device configuration as a permanent choice; it is appropriate only for a separate generic userspace baseline. The generic board file also contains emulator-specific camera and graphics settings and partition sizes, which must not be copied into the Mi 10 board config.

Exact sources:
- https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/core/combo/HOST_linux-x86_64.mk
- https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/core/combo/HOST_linux-x86.mk
- https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/core/combo/TARGET_linux-arm64.mk
- https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/target/board/generic_arm64/BoardConfig.mk
