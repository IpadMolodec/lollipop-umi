# Kernel compatibility audit: Xiaomi Mi 10 (umi) vs Android 5.0

Date: 2026-12-04  
Scope: source-level inspection of the SM8250 kernel tree and the `arch/arm64/configs/vendor/kona_defconfig` configuration. This is not a compiled-kernel test.

## Inspected source

Repository: https://github.com/xiaomi-sm8250-devs/android_kernel_xiaomi_sm8250  
Kernel Makefile: Linux 4.19.312  
Device common config adds: `arch/arm64/configs/vendor/xiaomi/sm8250-common.config`

The device tree selects `vendor/kona-perf_defconfig` and adds Xiaomi-specific config fragments. The common board config also identifies the platform as Qualcomm `kona`.

## Confirmed options in vendor/kona_defconfig

| Kernel feature | Config result | Meaning |
|---|---|---|
| Android driver support | `CONFIG_ANDROID=y` | Present |
| Binder IPC | `CONFIG_ANDROID_BINDER_IPC=y` | Present |
| BinderFS | `CONFIG_ANDROID_BINDERFS=y` | Present |
| Ashmem | `CONFIG_ASHMEM=y` | Present |
| ION allocator | `CONFIG_ION=y` | Present |
| Qualcomm KGSL GPU driver | `CONFIG_QCOM_KGSL=y` | Present |
| SELinux | `CONFIG_SECURITY_SELINUX=y` | Present |
| Legacy Android sync Kconfig symbols | no `CONFIG_SYNC` or `CONFIG_SW_SYNC` entry found in the selected defconfig | Old config symbols are absent; inspect actual compiled interfaces |
| dma-buf sync_file API | implementation and UAPI headers exist in source | Present in source; selected build status still needs verification |
| Qualcomm KGSL fences | `drivers/gpu/msm/kgsl_sync.c` creates dma-buf sync_file fences | Present in source |
| Software sync test implementation | `drivers/dma-buf/sw_sync.c` exists | Present in source; whether enabled by selected config is unresolved |

Important correction: absence of the old `CONFIG_SYNC` / `CONFIG_SW_SYNC` Kconfig entries does **not** mean all fence support is absent. Further inspection found `drivers/dma-buf/sw_sync.c`, the sync_file UAPI, and Qualcomm KGSL fence code using `sync_file_create()`. The source has a newer dma-fence-based implementation. We still need to establish whether the relevant software-sync pieces are enabled in the final merged config and whether the Android 5.0 userspace expects the same ioctl/API behavior. Treat this as a compatibility investigation, not a confirmed blocker.

## What this tells us

The kernel is not starting from zero. It already contains several Android-specific pieces that are relevant to old Android userspace: Binder, Ashmem, and ION.

That is useful, but it does not make the kernel Android 5.0-compatible. The GPU driver and userspace graphics stack must agree on memory allocation, synchronization fences, ioctl interfaces, and buffer formats. The modern Qualcomm stack may depend on interfaces and userspace components that did not exist in Lollipop.

## Next checks

1. Inspect the selected `vendor/kona-perf_defconfig` and Xiaomi config fragments, not just the base `kona_defconfig`.
2. Search kernel source for legacy `sync_fence` APIs and Qualcomm KGSL fence interfaces.
3. Verify the merged kernel config for sync_file / sw_sync and compare the userspace fence ioctl expectations used by AOSP 5.0.
4. Identify the exact Adreno 650 userspace driver and EGL/GLES libraries from stock firmware, then check their Android API and kernel-interface assumptions.
5. Compare the Lollipop gralloc/HWC interfaces with the modern Qualcomm display driver.
6. Keep graphics marked as unproven until an actual compatible userspace path is identified.

## Current assessment

- Binder: present in inspected config.
- Ashmem: present in inspected config.
- ION: present in inspected config.
- SELinux: present in inspected config.
- Legacy sync Kconfig symbols: absent from selected defconfig; newer dma-fence/sync_file implementation exists in source.
- GPU/display compatibility: unresolved, high risk.

No kernel has been built and no device has been modified.


## Follow-up: Binder protocol and sync configuration

A deeper inspection of the exact Xiaomi kernel tree closed the earlier Binder protocol uncertainty and clarified the sync configuration:

- The kernel UAPI reports Binder protocol v8 unless `BINDER_IPC_32BIT` is selected.
- `AndroidKernel.mk` only forces the legacy 32-bit Binder mode when the target userspace architecture is `arm`; the normal arm64 target does not take this override.
- `CONFIG_COMPAT=y` is present, but that is not equivalent to selecting the legacy Binder wire protocol.
- The exact Android 5.0.0_r1 Bionic UAPI comparison is now complete: both Lollipop userspace and the pinned Mi 10 kernel use protocol v8 in the normal 64-bit Binder mode, with matching common transaction structure layouts and ioctl payload sizes. Protocol v7 applies to the legacy `BINDER_IPC_32BIT` mode, not the selected ARM64 configuration. This removes the previously suspected protocol-version blocker at source/compile-time level; final merged config and device runtime remain unverified.
- `CONFIG_SYNC_FILE=y` is explicitly exported by `techpack/display/config/konadisp.conf`; KGSL fence code is built conditionally on this feature.
- `CONFIG_SW_SYNC` is a separate optional feature, depends on `SYNC_FILE` and `DEBUG_FS`, defaults off, and is not explicitly enabled by the inspected Kona config fragment. The final merged kernel config must be checked.

Full findings and candidate remediation gates: [Binder and sync compatibility audit](binder-sync-compatibility.md).
