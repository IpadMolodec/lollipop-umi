# Lollipop for Xiaomi Mi 10 (`umi`)

Experimental research project exploring the feasibility of porting Android 5.0 Lollipop to the Xiaomi Mi 10 (Snapdragon 865 / SM8250).

## Status

- [x] Repository initialized
- [x] Verify AOSP 5.0 source availability and legacy build environment
- [x] Inspect Xiaomi Mi 10 device tree, common SM8250 configuration, and kernel baseline
- [ ] Audit kernel interfaces and legacy HAL compatibility
- [ ] Verify stock boot image and partition metadata
- [ ] Determine whether a bootable Android 5.0 bring-up is technically feasible

See [project status](STATUS.md), [the initial feasibility audit](docs/feasibility-audit.md), and [kernel compatibility audit](docs/kernel-compatibility.md), and [graphics compatibility audit](docs/graphics-compatibility.md).

## Safety

No device partitions should be modified and no images should be flashed until a build has been reviewed and validated.

## Scope

This repository is for research and development. A successful generic AOSP build is not evidence of hardware compatibility with the Xiaomi Mi 10.
