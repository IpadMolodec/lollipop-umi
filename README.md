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
- [ ] Complete kernel interfaces and legacy HAL compatibility review
- [ ] Verify exact stock boot image and partition metadata
- [ ] Build a minimal ARM64 Android 5.0 system that reaches the Launcher on Mi 10

The first milestone is the visible Lollipop home screen; camera, radio, fingerprint, Bluetooth, GNSS, and advanced hardware features are deferred. See the [minimal first-boot plan](docs/minimal-first-boot-plan.md) and [project status](STATUS.md), [the initial feasibility audit](docs/feasibility-audit.md), [kernel compatibility audit](docs/kernel-compatibility.md), [graphics compatibility audit](docs/graphics-compatibility.md), and [boot image compatibility audit](docs/boot-image-compatibility.md), [Binder/sync compatibility audit](docs/binder-sync-compatibility.md), and [build environment audit](docs/build-environment.md), [hardware HAL compatibility audit](docs/hardware-hal-compatibility.md), and [graphics HAL dependency map](docs/graphics-hal-dependency-map.md), plus the [exact Lollipop software display audit](docs/lollipop-software-display-audit.md).

## First-test constraint

The first device-side test is restricted to temporary boot using `fastboot boot`. No `fastboot flash`, `fastboot update`, installer, or partition-writing step is permitted for the initial prototype. No test command should be run until an actual image exists and its purpose, compatibility assumptions, and ramdisk behavior have been reviewed.

## Safety

No device partitions have been modified and no images have been flashed.

## Scope

This repository is for research and development. A successful generic AOSP build is not evidence of hardware compatibility with the Xiaomi Mi 10.
