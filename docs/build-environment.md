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

- No legacy build container or VM has been created.
- No host architecture/toolchain compatibility test has been run.
- No AOSP source checkout has been started in this project.
- No generic Android 5.0 image has been built.
- No storage or memory capacity has been verified for a full source checkout and build.

## Consequence for the current workflow

A phone-only Termux/Debian environment is not yet a verified build host for this 2014-era Android build system. The first task is host/toolchain validation, not launching a huge source checkout. A reproducible x86_64 Linux container or VM is the leading plan, subject to actual host availability and resource checks.

No device-side action is required for this work.
