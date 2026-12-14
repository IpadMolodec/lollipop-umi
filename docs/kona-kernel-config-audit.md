## Scope note (2026-12-14)

This audit is specific to the older Lineage 20 Linux 4.19.312 source tree
pinned below. The active kernel-only probe uses the official MiCode Linux
4.19.81 source at `db67ca6001320efc1f945c270635434fc403a9d4`. Its Binder
UAPI header is byte-for-byte identical to the header compared in this audit.
The MiCode tree's own Kona display fragment was checked separately and also
exports `CONFIG_SYNC_FILE=y`; other defconfig findings below must not be
transferred without rechecking the MiCode merged configuration.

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

## Build-path interpretation

The pinned `AndroidKernel.mk` configures the output by invoking the selected `KERNEL_DEFCONFIG` directly, then running `oldconfig` only if a conditional override is appended. Its `CONFIG_ANDROID_BINDER_IPC_32BIT=y` override is limited to an ARM64 kernel with `TARGET_ARCH=arm`; it should not apply to the intended ARM64 userspace. This makes the selected base defconfig the key starting point for the normal AndroidKernel.mk path, although the exact device-selected defconfig and final generated `.config` still need to be reproduced.

## Display Makefile fragment is not a Kconfig merge

The pinned tree contains `techpack/display/config/konadisp.conf`, which exports `CONFIG_SYNC_FILE=y` and several MSM DRM/SDE options. However, `techpack/display/Makefile` includes this file from the display subdirectory's Kbuild Makefile. This is not the kernel's `merge_config.sh` flow and does not prove that `CONFIG_SYNC_FILE` is present in the generated `.config` or in generated `autoconf.h`. The independent `drivers/dma-buf/Makefile` builds `sync_file.o` only when `CONFIG_SYNC_FILE` is set in the effective Kconfig configuration. Since both base defconfigs omit it and the Kconfig default is `n`, sync-file support remains unconfirmed and is likely absent unless another config stage enables it. A real merged `.config` is required to settle this.

## Binder device names and 32-bit compatibility override

The reviewed kernel Kconfig gives `ANDROID_BINDER_DEVICES` the default value `binder,hwbinder,vndbinder` when Binder IPC is enabled. The base defconfigs do not override this string. This is the kernel's configured default, not yet proof that the final booted kernel creates all three device nodes or that the ramdisk applies suitable permissions.

The pinned `AndroidKernel.mk` contains a conditional `CONFIG_ANDROID_BINDER_IPC_32BIT=y` override only when `KERNEL_ARCH=arm64` **and** `TARGET_ARCH=arm` (64-bit kernel with 32-bit userspace). The intended Lollipop target is 64-bit userspace (`TARGET_ARCH=arm64`), so that conditional should not apply. This is important: the 32-bit compatibility mode must not be enabled for the primary 64-bit userspace build.

## First-boot implications

- Binder IPC and Ashmem are enabled in both source defconfigs, which is a positive baseline for the Android 5 userspace.
- The explicit-sync framework is absent from both base defconfigs and defaults to `n`. The `konadisp.conf` export is not evidence that the Kconfig option is enabled. The actual generated `.config` must be checked; the current evidence suggests the sync-file driver is not built.
- SW_SYNC is a debug/validation facility and is not required merely to enable normal sync-file support. Do not enable it automatically.
- ION is enabled, but the absence of `CONFIG_ION_SYSTEM_HEAP` in the base defconfigs is not automatically a blocker for the current minimal display path: this repository's `gralloc.cpp` allocates CPU buffers through Ashmem and the fbdev path, not ION. Hardware gralloc/HWC/Qualcomm GPU allocation is explicitly deferred. Revisit ION heap requirements only if the implementation moves to a vendor allocator or hardware composition.
- No config change is proposed yet. First inspect `konadisp.conf`, all relevant config fragments, and the actual ION heap registration/consumer path. Then generate a merged `.config` with the kernel's Kconfig tooling. Until that is done, these findings describe only the two base defconfig files, not the final effective kernel configuration.

## Current Lollipop framebuffer allocator

The project's current `hardware/xiaomi/umi/legacy_fbdev/gralloc.cpp` allocates buffers with `ashmem_create_region()`, maps them with `mmap()`, and intentionally supports only CPU-accessible RGBA8888/RGB565 buffers. It explicitly avoids advertising GPU texture/render or HWC allocation support. This matches the software-rendered fbdev-first milestone and makes Ashmem the relevant kernel memory interface for this path; it does not establish that the full SurfaceFlinger pipeline will run successfully.

## Remaining verification

1. Locate the real kernel build entry point and all config inputs; do not treat Kbuild Makefile exports as Kconfig fragments.
2. Run the exact config merge/olddefconfig process for the pinned kernel tree.
3. Confirm the final values for Binder, Ashmem, ION and its required heaps, SYNC_FILE, SW_SYNC, DMA-BUF, and DRM/fbdev.
4. Inspect the Binder device creation path and the ramdisk's device-node/permission setup.
5. Keep the first device attempt on the reversible `fastboot boot` path; no partition flashing is part of this milestone.
