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
| Legacy Android sync framework | no `CONFIG_SYNC` entry found | Potential compatibility gap |
| Software sync fences | no `CONFIG_SW_SYNC` entry found | Potential compatibility gap |
| Sync-file option | no `CONFIG_SYNC_FILE` entry found | Must investigate further |

Important: the absence of these entries in this defconfig is not final proof that the running kernel lacks every related synchronization interface. The full selected config is assembled from multiple fragments, and source-level references still need to be checked. However, the legacy sync framework is a specific risk for an Android 5.0 graphics stack.

## What this tells us

The kernel is not starting from zero. It already contains several Android-specific pieces that are relevant to old Android userspace: Binder, Ashmem, and ION.

That is useful, but it does not make the kernel Android 5.0-compatible. The GPU driver and userspace graphics stack must agree on memory allocation, synchronization fences, ioctl interfaces, and buffer formats. The modern Qualcomm stack may depend on interfaces and userspace components that did not exist in Lollipop.

## Next checks

1. Inspect the selected `vendor/kona-perf_defconfig` and Xiaomi config fragments, not just the base `kona_defconfig`.
2. Search kernel source for legacy `sync_fence` APIs and Qualcomm KGSL fence interfaces.
3. Identify the exact Adreno 650 userspace driver and EGL/GLES libraries from stock firmware, then check their Android API and kernel-interface assumptions.
4. Compare the Lollipop gralloc/HWC interfaces with the modern Qualcomm display driver.
5. Keep graphics marked as unproven until an actual compatible userspace path is identified.

## Current assessment

- Binder: present in inspected config.
- Ashmem: present in inspected config.
- ION: present in inspected config.
- SELinux: present in inspected config.
- Legacy sync framework: unresolved and potentially missing.
- GPU/display compatibility: unresolved, high risk.

No kernel has been built and no device has been modified.
