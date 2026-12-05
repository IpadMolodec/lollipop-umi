# Kona kernel configuration audit

Date: 2026-12-05

Target source: `xiaomi-sm8250-devs/android_kernel_xiaomi_sm8250`, pinned commit `f3d39dae3253e7f8bb623eb83a146088f3174148`.

Reviewed inputs:
- `arch/arm64/configs/vendor/kona-perf_defconfig`
- `arch/arm64/configs/vendor/kona_defconfig`
- `drivers/android/Kconfig`
- `drivers/staging/android/ion/Kconfig`
- `drivers/dma-buf/Kconfig`

## Findings in both base defconfigs

| Option | kona-perf_defconfig | kona_defconfig | Meaning |
|---|---:|---:|---|
| `CONFIG_ANDROID_BINDER_IPC` | y | y | Binder driver enabled |
| `CONFIG_ANDROID_BINDERFS` | y | y | Binderfs enabled |
| `CONFIG_ASHMEM` | y | y | Android shared-memory driver enabled |
| `CONFIG_ION` | y | y | ION framework enabled |
| `CONFIG_ION_POOL_AUTO_REFILL` | y | y | ION pool refill enabled |
| `CONFIG_SYNC_FILE` | not set | not set | Supplied separately by `konadisp.conf` as `y` |
| `CONFIG_SW_SYNC` | not set | not set | Kconfig default is n; also depends on SYNC_FILE and DEBUG_FS |
| `CONFIG_ION_SYSTEM_HEAP` | not set | not set | Not enabled by either base defconfig |

ION selects `DMA_SHARED_BUFFER`. The base defconfigs do not explicitly enable the ION system heap, so `CONFIG_ION=y` alone must not be treated as proof that a usable system heap is present.

## Display config fragment

The pinned kernel tree also contains `techpack/display/config/konadisp.conf`. It explicitly exports `CONFIG_SYNC_FILE=y` alongside the MSM DRM/SDE display options. Therefore the base defconfigs alone understate the intended graphics configuration: the display fragment requests sync-file support. The exact build integration/merge of this fragment has not yet been executed in this project, so the final `.config` still needs to confirm that the value survives.

## Binder device names

The reviewed kernel Kconfig gives `ANDROID_BINDER_DEVICES` the default value `binder,hwbinder,vndbinder` when Binder IPC is enabled. The base defconfigs do not override this string. This is the kernel's configured default, not yet proof that the final booted kernel creates all three device nodes or that the ramdisk applies suitable permissions.

## First-boot implications

- Binder IPC and Ashmem are enabled in both source defconfigs, which is a positive baseline for the Android 5 userspace.
- The explicit-sync framework is requested by `konadisp.conf`, but it is absent from both base defconfigs and the fragment's actual merge into the final `.config` has not yet been verified. This is a configuration integration check, not yet a confirmed blocker.
- SW_SYNC is a debug/validation facility and is not required merely to enable normal sync-file support. Do not enable it automatically just because SYNC_FILE is needed.
- ION is enabled, but the absence of `CONFIG_ION_SYSTEM_HEAP` in the base defconfigs needs investigation against the Qualcomm display driver's allocator expectations and any vendor config fragments.
- No config change is proposed yet. First inspect `konadisp.conf`, all relevant config fragments, and the actual ION heap registration/consumer path. Then generate a merged `.config` with the kernel's Kconfig tooling. Until that is done, these findings describe only the two base defconfig files, not the final effective kernel configuration.

## Remaining verification

1. Locate the build entry point and confirm how `konadisp.conf` is imported.
2. Locate and inspect every other fragment used by the target kernel build.
3. Run the exact config merge/olddefconfig process for the pinned kernel tree.
4. Confirm the final values for Binder, Ashmem, ION and its required heaps, SYNC_FILE, SW_SYNC, DMA-BUF, and DRM/fbdev.
5. Inspect the Binder device creation path and the ramdisk's device-node/permission setup.
6. Keep the first device attempt on the reversible `fastboot boot` path; no partition flashing is part of this milestone.
