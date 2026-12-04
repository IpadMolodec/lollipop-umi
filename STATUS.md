# Project status

Last updated: 2026-12-04

## Overall progress

**Estimated project progress: 20%.**

This is a milestone estimate for the entire port, not a claim that 18% of a working ROM exists. No bootable image has been built.

## Milestones

| Work area | Progress | State |
|---|---:|---|
| Private repository and project structure | 100% | Complete |
| Initial hardware/source inventory | 100% | Complete |
| Device tree and common board configuration review | 100% | Initial review complete |
| Kernel baseline and selected defconfig review | 80% | Source review underway |
| Android 5.0 build environment research | 100% | Requirements identified; environment not created |
| Kernel/userspace compatibility | 35% | Binder, Ashmem, ION, KGSL and fence source inspected; runtime compatibility unknown |
| Graphics HAL compatibility | 20% | Confirmed modern QTI composer/mapper stack; legacy Lollipop adaptation still unresolved |
| Boot image and partition compatibility | 20% | Header generations compared; exact stock layout not yet verified |
| Graphics, camera, audio, radio and sensor HAL plan | 5% | Main risks identified; compatibility not proven |
| Reproducible generic AOSP 5.0 build | 0% | Not started |
| Mi 10 boot prototype | 0% | Not started |
| Hardware validation | 0% | Not started |

## Latest confirmed findings

- The modern SM8250 product packages QTI display allocator/composer services and mapper 3.0/4.0 implementations. Android 5.0 requires a legacy-facing graphics HAL path; these modern services are not a drop-in replacement. See [graphics compatibility audit](docs/graphics-compatibility.md).

- The device tree targets Xiaomi Mi 10 `umi` / Qualcomm SM8250 (`kona`).
- The inspected kernel source identifies Linux 4.19.312.
- The selected Qualcomm kernel defconfig enables Android Binder IPC, Ashmem, ION, KGSL and SELinux.
- The kernel source contains dma-buf sync_file and Qualcomm KGSL fence implementations. The old `CONFIG_SYNC` and `CONFIG_SW_SYNC` symbols were not found in the selected defconfig; whether the required software-sync path is enabled and ABI-compatible remains to be verified.
- AOSP's archived build guidance for Android 5.x lists Ubuntu 12.04 and OpenJDK 7. A modern host/container will need careful compatibility work.

## Current blockers / unknowns

1. Whether Lollipop userspace can use the Mi 10's newer kernel and Qualcomm graphics interfaces.
2. Whether a usable Adreno 650 userspace graphics stack can be made compatible with Android 5.0.
3. Exact stock bootloader, boot image, DTB/DTBO, and partition expectations.
4. Whether a generic AOSP 5.0 tree can be built reproducibly with an isolated modern build host.

## Next actions

1. Complete kernel sync/fence and Binder ABI review.
2. Inspect stock firmware metadata without modifying the phone.
3. Map Lollipop graphics/HWC/gralloc expectations against the available Qualcomm driver stack.
4. Prepare an isolated generic AOSP 5.0 build environment.
5. Only after these checks, consider a non-destructive boot prototype.

No partition has been modified and no image has been flashed.
