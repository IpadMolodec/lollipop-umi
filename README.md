# Lollipop for Xiaomi Mi 10 (`umi`)

Experimental research project exploring the feasibility of porting Android 5.0 Lollipop to the Xiaomi Mi 10 (Snapdragon 865 / SM8250).

## Status

- [x] Repository initialized
- [x] Verify AOSP 5.0 source availability and legacy build environment
- [x] Inspect Xiaomi Mi 10 device tree, common SM8250 configuration, and kernel baseline
- [x] Initial kernel, graphics, and boot-image compatibility audits documented
- [x] Binder/sync interface and legacy build-environment audits documented
- [x] Initial hardware HAL compatibility map documented
- [x] Add read-only Mi 10 framebuffer probe and document the legacy gralloc/framebuffer HAL boundary
- [x] Cross-build and link key Android 5.0 platform graphics/runtime libraries for ARMv7 and ARM64
- [x] Validate the reproducible source integration script in CI
- [ ] Complete kernel interfaces and legacy HAL compatibility review
- [ ] Verify exact stock boot image and partition metadata
- [ ] Run a complete `lunch aosp_umi-eng` and AOSP product build
- [ ] Build a minimal ARM64 Android 5.0 system that reaches the Launcher on Mi 10

The successful [platform-library CI milestone](docs/ci-2026-12-05-platform-library-integration.md) produced target-architecture library artifacts; it is not a complete Android system or bootable ROM.

The first milestone is the visible Lollipop home screen; camera, radio, fingerprint, Bluetooth, GNSS, and advanced hardware features are deferred. See the [minimal first-boot plan](docs/minimal-first-boot-plan.md), [project status](STATUS.md), [initial feasibility audit](docs/feasibility-audit.md), [kernel compatibility audit](docs/kernel-compatibility.md), [graphics compatibility audit](docs/graphics-compatibility.md), [boot image compatibility audit](docs/boot-image-compatibility.md), [Binder/sync compatibility audit](docs/binder-sync-compatibility.md), [build environment audit](docs/build-environment.md), [hardware HAL compatibility audit](docs/hardware-hal-compatibility.md), [graphics HAL dependency map](docs/graphics-hal-dependency-map.md), and [exact Lollipop software display audit](docs/lollipop-software-display-audit.md).

## First-test constraint

The first device-side test is restricted to temporary boot using `fastboot boot`. No `fastboot flash`, `fastboot update`, installer, or partition-writing step is permitted for the initial prototype. No test command should be run until an actual image exists and its purpose, compatibility assumptions, and ramdisk behavior have been reviewed.

## Safety

No device partitions have been modified and no images have been flashed.

## Scope

This repository is for research and development. A successful generic AOSP build is not evidence of hardware compatibility with the Xiaomi Mi 10.
