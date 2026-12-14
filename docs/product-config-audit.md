## Later validation update (2026-12-14)

The earlier scope notes below describe intermediate runs and are superseded
where noted. Dedicated CI [run #19](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47564988874)
passed the actual AOSP r1 `source build/envsetup.sh; lunch aosp_umi-eng`
flow, including `check_product`, `setpaths`, `set_sequence_number`,
and `printconfig`. The later product-resolution milestone
[run #47630528246](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47630528246)
also completed its bounded product-resolution harness successfully.

This validates product/lunch configuration in the bounded CI harness. It
does **not** mean the complete AOSP source tree was synced, all product
packages were compiled, or a `system.img`/boot image was produced. The
current full-build blocker remains host disk/RAM capacity and reproducible
Repo/base-image pinning.

# Android 5.0 product configuration audit

Date: 2026-12-04
Source baseline: AOSP tag `android-5.0.0_r1`

## Verified

- `core/product.mk` documents that `AndroidProducts.mk` exposes product makefiles through `PRODUCT_MAKEFILES`; the product filename can be listed without an explicit product-name prefix.
- `target/product/full_base.mk` inherits `generic_no_telephony.mk`.
- `generic_no_telephony.mk` inherits `core.mk`, which inherits `core_base.mk`.
- `core_minimal.mk` sets `ro.zygote=zygote32` and installs the 32-bit zygote init script.
- `target/product/core_64_bit.mk` explicitly says it must be inherited before the chain leading to `core_minimal.mk`. It selects `ro.zygote=zygote64_32`, installs `init.zygote64_32.rc`, and enables 32-bit and 64-bit app support.
- The AOSP `aosp_arm64.mk` product follows this order: `core_64_bit.mk` first, then its other product inheritance.

## Change applied

`device/xiaomi/umi/aosp_umi.mk` now inherits `core_64_bit.mk` before `full_base.mk`. Without this, the generic Lollipop product chain would select the 32-bit-only zygote by default, an unsuitable baseline for the Mi 10's ARM64 target.

## ARM64 board defaults and Binder mode

The exact AOSP `android-5.0.0_r1` `target/board/generic_arm64/BoardConfig.mk` sets `TARGET_ARCH=arm64`, `TARGET_ARCH_VARIANT=armv8-a`, `TARGET_CPU_VARIANT=generic`, and `TARGET_USES_64_BIT_BINDER=true`, with a 32-bit ARM secondary architecture. The Mi 10 scaffold now explicitly selects generic compiler tuning for both ABIs and the 64-bit Binder interface.

The secondary CPU tuning remains generic rather than copying AOSP's emulator-oriented Cortex-A15 tuning. This avoids claiming a specific compiler tuning target for Kryo 585 before validating the Lollipop toolchain. The change selects the 64-bit Binder build mode; it does **not** prove the Lollipop Binder UAPI structures/ioctls match the Mi 10 kernel. That source-level audit was subsequently closed for the common ARM64 protocol-v8 ABI; final kernel config and device runtime remain unverified. See `binder-sync-compatibility.md`.

Source: https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/target/board/generic_arm64/BoardConfig.mk

## Legacy lunch-menu registration

The exact AOSP `android-5.0.0_r1` `build/envsetup.sh` was inspected. At the end of the script it searches `device` and `vendor` (maximum depth 4) for files named `vendorsetup.sh` and sources them. The legacy `add_lunch_combo` function is therefore the correct registration mechanism for this tag; the newer `COMMON_LUNCH_CHOICES` mechanism must not be substituted.

Added `device/xiaomi/umi/vendorsetup.sh`:

```sh
add_lunch_combo aosp_umi-eng
```

The file was committed and fetched back from GitHub. This was the source-level registration check. A later bounded CI run executed the actual `source build/envsetup.sh; lunch aosp_umi-eng` flow successfully; a full product build remains unverified.

AOSP source: https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/envsetup.sh

## Still unverified

- No full Android 5.0 product parse/build has been run.
- Android 5.0.0_r1 `core.mk` already adds `Launcher2` to `PRODUCT_PACKAGES`; the device product no longer explicitly requests `Launcher3`, whose exact module presence at this tag was not verified.
- The `core_64_bit.mk` configuration permits 64-bit apps but its own comment says app JNI is still built 32-bit-only for now. Vendor HAL/service ABI requirements remain a separate compatibility task.
- This change does not make the device tree bootable and does not validate the kernel, boot image, Binder, or display path.

## Source files

- AOSP `core/product.mk`: https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/core/product.mk
- AOSP `full_base.mk`: https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/target/product/full_base.mk
- AOSP `generic_no_telephony.mk`: https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/target/product/generic_no_telephony.mk
- AOSP `core_minimal.mk`: https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/target/product/core_minimal.mk
- AOSP `core_64_bit.mk`: https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/target/product/core_64_bit.mk
- AOSP `aosp_arm64.mk`: https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/target/product/aosp_arm64.mk


## Launcher selection correction

The Lollipop 5.0.0_r1 `core.mk` explicitly includes `Launcher2`. The device product therefore relies on that inherited package rather than explicitly requesting `Launcher3`. This avoids a possible missing-module build error and keeps the first boot target aligned with the actual Lollipop product definition.


## AndroidProducts.mk discovery and product-name resolution

The exact AOSP `android-5.0.0_r1` implementations of `core/product.mk` and `core/product_config.mk` were inspected directly from the matching source tag.

The discovery path is:

1. `_find-android-products-files` searches `device` and `vendor` for `AndroidProducts.mk` files.
2. `get-product-makefiles` sets `LOCAL_DIR` to the directory containing each file, includes it, and collects `PRODUCT_MAKEFILES`.
3. A path-only entry is matched against the basename of the product makefile (without `.mk`) when resolving `TARGET_PRODUCT`.
4. `product_config.mk` imports the selected makefile and runs `check-all-products`, which requires a non-empty `PRODUCT_NAME`, a unique name, a valid C identifier, and a non-empty `PRODUCT_BRAND`.

Applied to this tree, the existing entry:

```make
PRODUCT_MAKEFILES := \\
    $(LOCAL_DIR)/aosp_umi.mk
```

resolves to product key `aosp_umi`. The product file sets `PRODUCT_NAME := aosp_umi` and `PRODUCT_BRAND := Xiaomi`, satisfying the corresponding name/brand checks. The `LOCAL_DIR` usage is exactly what the AOSP parser expects. No edit to `AndroidProducts.mk` is indicated by this audit.

This paragraph describes the state before CI run #19. The later actual `lunch aosp_umi-eng` validation is recorded in the update at the top of this document; a complete AOSP source sync and product build remain outstanding.

Exact sources:
- https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/core/product.mk
- https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/core/product_config.mk
- https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/target/product/AndroidProducts.mk


## First-boot package boundary

The initial product package list now excludes the target-side diagnostic executables `umi-fbdev-smoke` and `umi-binder-device-probe`. They remain defined in their respective Android.mk files and can be built explicitly when their device-side checks are needed, but they are not installed into the first-boot system image. The framebuffer smoke program actively opens/posts to the framebuffer when invoked, so keeping it out of the default product avoids bundling a manual hardware probe into the normal boot target. The Binder probe is likewise diagnostic-only.

This is a packaging-scope cleanup, not evidence that the framebuffer or Binder runtime works. The normal product still includes the `gralloc.umi` HAL and the software graphics dependencies; the display stack remains untested on the phone.


## Multilib framebuffer HAL installation path

The exact AOSP `android-5.0.0_r1` `core/shared_library.mk` defaults shared libraries to both target architectures when `LOCAL_MULTILIB` is unset. It explicitly warns that `LOCAL_MODULE_PATH` is unsupported for shared libraries in multiarch builds and directs modules to use `LOCAL_MODULE_RELATIVE_PATH`. The matching `core/base_rules.mk` selects the architecture-specific `TARGET_OUT_SHARED_LIBRARIES` root and appends the relative path. Therefore a dual-ABI HAL must use `LOCAL_MODULE_RELATIVE_PATH := hw` so its 32-bit and 64-bit variants land in their respective `/system/lib/hw` and `/system/lib64/hw` directories.

The UMI gralloc module previously hard-coded `LOCAL_MODULE_PATH := $(TARGET_OUT_SHARED_LIBRARIES)/hw`. On this 64-bit product that bypassed the architecture-specific output root and could place both ABI variants in the same 32-bit directory. Replaced it with `LOCAL_MODULE_RELATIVE_PATH := hw`, retaining both ABIs. CI now asserts this configuration and verifies that the parent hardware Makefile includes nested Android.mk files. This is a source/build-rule correction; a complete AOSP product build has not yet been run.

Exact AOSP sources:
- `build/core/shared_library.mk`, tag `android-5.0.0_r1`: https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/core/shared_library.mk
- `build/core/base_rules.mk`, tag `android-5.0.0_r1`: https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/core/base_rules.mk
- `build/core/multilib.mk`, tag `android-5.0.0_r1`: https://github.com/aosp-mirror/platform_build/blob/android-5.0.0_r1/core/multilib.mk


## Product package inheritance audit

The product package audit now follows the exact AOSP `android-5.0.0_r1` inheritance path from `full_base.mk` through `base.mk` to `embedded.mk`. The CI check verifies the inheritance edges and checks package names as literal whitespace-delimited tokens, avoiding regular-expression interpretation of `libstdc++`.

The inherited product provides the common runtime and graphics packages checked by the workflow. The UMI product explicitly requests the additional backtrace/unwind runtime modules: `libbacktrace`, `libunwind`, `libunwind-ptrace`, and `libgccdemangle`. CI #245 passed this source-level audit. A later bounded CI run also passed the actual `lunch aosp_umi-eng` flow. A full AOSP product build remains unverified.

## Real AOSP r1 product import and validation

CI [run #5](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47563788317) passed on `a562e88ea014d7bfa10bdba446e2f95cd2de5253`.

The dedicated harness uses the exact AOSP `android-5.0.0_r1` build repository (revision `4a9dff64eedca6108a35d68dcf5daab1749604be`) and executes its own product-discovery and graph-import functions:

- `get-all-product-makefiles` discovers the UMI `AndroidProducts.mk` entry.
- The product-selection block from `core/product_config.mk` resolves the `aosp_umi` key to `device/xiaomi/umi/aosp_umi.mk`.
- AOSP `import-products` imports the product and its inherited product graph.
- AOSP `check-all-products` validates the imported product metadata.
- AOSP `resolve-short-product-name` confirms the selected product key and `PRODUCT_NAME` agree.

Resolved values from the passing run:

| Field | Resolved value |
|---|---|
| Product makefile | `device/xiaomi/umi/aosp_umi.mk` |
| `PRODUCT_NAME` | `aosp_umi` |
| `PRODUCT_BRAND` | `Xiaomi` |
| `PRODUCT_DEVICE` | `umi` |
| `PRODUCT_MODEL` | `Mi 10` |
| Product package entries | 337 |
| `Launcher2` in resolved package set | yes |

The harness creates a temporary `build/target` symlink to the cloned AOSP build tree because the exact r1 `locales_full.mk` contains a legacy relative include of `build/target/product/languages_full.mk`. The symlink is removed on exit.

**Scope boundary:** this validates the real AOSP product discovery/import/consistency functions and the inherited product graph. It does not execute the full `core/product_config.mk` under the complete Android build environment, run `lunch aosp_umi-eng`, parse every device BoardConfig dependency, prove all 337 packages have buildable providers, build a system/boot image, or demonstrate device boot.

Harness: `tools/check-aosp-product-resolution.sh`
Workflow: `.github/workflows/aosp-product-resolution.yml`

## Board discovery and architecture variants

The product resolver was extended to mirror the board discovery block in the exact AOSP r1 `core/envsetup.mk` (lines 146-166): it searches `build/target/board`, `device`, and `vendor`, requires exactly one match, includes the selected BoardConfig, and sets `TARGET_DEVICE_DIR`.

CI [run #7](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47564012456) passed with:

| Setting | Resolved value |
|---|---|
| BoardConfig | `device/xiaomi/umi/BoardConfig.mk` |
| `TARGET_DEVICE_DIR` | `device/xiaomi/umi` |
| `TARGET_ARCH` | `arm64` |
| `TARGET_2ND_ARCH` | `arm` |
| `TARGET_USES_64_BIT_BINDER` | `true` |

A follow-up in CI [run #8](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47564077361) confirmed the exact architecture variant makefiles exist in AOSP r1:

- `core/combo/arch/arm64/armv8-a.mk`
- `core/combo/arch/arm/armv7-a-neon.mk`

This proves the selected architecture variant names are accepted by the AOSP r1 combo tree. It does not execute the full `combo/select.mk` toolchain setup or establish that the compiler prebuilts and every board dependency are present in a complete source checkout.


## Exact AOSP r1 ARM toolchain manifest check

CI [run #9](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47564149911) passed a comparison between the build-system-selected compiler versions and the projects listed in the exact `android-5.0.0_r1` manifest:

| ABI | AOSP build-system GCC | Manifest project |
|---|---:|---|
| ARM64 primary | 4.9 | `prebuilts/gcc/linux-x86/aarch64/aarch64-linux-android-4.9` |
| ARMv7 secondary | 4.8 | `prebuilts/gcc/linux-x86/arm/arm-linux-androideabi-4.8` |

The exact r1 `TARGET_linux-arm64.mk` and `TARGET_linux-arm.mk` select these versions, and the matching prebuilt projects are present in `platform/manifest`'s `default.xml`. This validates manifest selection, not the actual download, execution, or successful use of the toolchain binaries.


## Exact AOSP r1 combo selector and ABI flag isolation

The harness now includes the exact AOSP r1 `core/combo/select.mk` twice, using the same primary/secondary prefixes and target combo makefiles as `core/config.mk`.

CI [run #10](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47564335303) resolved the expected compiler commands:

| ABI | Compiler | Toolchain root |
|---|---|---|
| ARM64 | `aarch64-linux-android-gcc` | `prebuilts/gcc/linux-x86/aarch64/aarch64-linux-android-4.9` |
| ARMv7 secondary | `arm-linux-androideabi-gcc` | `prebuilts/gcc/linux-x86/arm/arm-linux-androideabi-4.8` |

That first run also exposed a make-variable expansion hazard: the exact r1 combo files share the unprefixed `arch_variant_cflags` variable, while the primary target CFLAGS were deferred. When the secondary ARM combo overwrote the shared variable, the deferred ARM64 flags inherited ARMv7 `-march=armv7-a`, `-mfpu=neon`, and soft-float settings.

The UMI `BoardConfig.mk` now snapshots any pre-existing primary `TARGET_GLOBAL_CFLAGS` before combo selection, preserving supplied flags while making the primary list immediate. CI [run #11](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47564441363) passed the corresponding assertions:

- ARM64 CFLAGS contain no ARMv7 `-march`, `-mfpu`, or `-msoft-float` flags.
- ARMv7 secondary CFLAGS retain `-march=armv7-a`, `-mfloat-abi=softfp`, and `-mfpu=neon`.
- Both ABI-specific AndroidConfig headers and compiler path selections resolve.

This run validates Make-level configuration and path selection only. Later CI run #19 separately passed the actual `lunch aosp_umi-eng` flow; neither run constitutes a full platform build.


## Exact AOSP r1 application ABI list resolution

The resolver now evaluates the ABI-list logic from `core/config.mk` after importing the UMI product and board configuration.

CI [run #13](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47564538806) passed:

| AOSP variable | Resolved value |
|---|---|
| `TARGET_CPU_ABI_LIST_64_BIT` | `arm64-v8a` |
| `TARGET_CPU_ABI_LIST_32_BIT` | `armeabi-v7a,armeabi` |
| `TARGET_CPU_ABI_LIST` | `arm64-v8a,armeabi-v7a,armeabi` |
| 32-bit app support | `true` |
| 64-bit app support | `true` |

The product's `core_64_bit.mk` inheritance supplies support for both app ABIs. The ABI lists are generated using the exact r1 selection rules and validated by the harness. Later CI run #19 passed the actual `lunch` flow, but a full product build remains outstanding.


## Exact AOSP r1 config.mk evaluation

The previous product resolver and manual combo checks are now followed by the actual AOSP `build/core/config.mk` entry point. This is the same makefile path used by the Android 5.0 `envsetup.sh` helper `get_build_var()`.

The first attempt, CI [run #14](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47564748366), exposed missing runner prerequisites rather than a device-tree error: the selected cross-compiler binaries were not present and the runner's default JDK did not provide the legacy `tools.jar` expected by AOSP r1.

The workflow now installs Temurin JDK 8 and fetches the two exact cross-compiler projects named by the `android-5.0.0_r1` manifest. CI [run #16](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47564823385) passed the real `config.mk` dumpvar calls:

| Variable | Value returned by AOSP r1 |
|---|---|
| `TARGET_DEVICE` | `umi` |
| `TARGET_ARCH` | `arm64` |
| `TARGET_2ND_ARCH` | `arm` |
| `TARGET_CPU_ABI_LIST` | `arm64-v8a,armeabi-v7a,armeabi` |
| `TARGET_CPU_ABI_LIST_64_BIT` | `arm64-v8a` |
| `TARGET_CPU_ABI_LIST_32_BIT` | `armeabi-v7a,armeabi` |
| `TARGET_CC` | AOSP r1 GCC 4.9 ARM64 binary |
| `2ND_TARGET_CC` | AOSP r1 GCC 4.8 ARM binary |

This is a stronger result than the earlier hand-scoped resolver: the exact AOSP r1 `config.mk` parsed its real `envsetup.mk` and `product_config.mk`, discovered the UMI BoardConfig, ran host/target combo selection, evaluated the toolchain's libgcc queries, and returned the expected values through AOSP's own `dumpvar` targets.

It is not yet a full interactive `lunch aosp_umi-eng`: the harness invokes the exact `config.mk` dumpvar path that `get_build_var()` uses, but does not source and execute the full shell `lunch` function, perform the complete module/provider graph scan, or build Android images. No boot image or phone boot is claimed.


## Actual AOSP r1 lunch milestone

CI [run #19](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47564988874) now sources the exact Android 5.0.0_r1 `build/envsetup.sh` and invokes its real `lunch aosp_umi-eng` function. This is not a copied implementation of the shell function.

The run passes through:

- `check_product aosp_umi`, which calls the exact `get_build_var TARGET_DEVICE` path.
- `set_stuff_for_environment`, including `settitle`, `set_java_home`, `setpaths`, and the build environment sequence number.
- `printconfig`, which calls the real `report_config` dumpvar target.

AOSP's printed configuration confirms:

| Field | Reported value |
|---|---|
| Platform version | `5.0` |
| Build ID | `LRX21L` |
| Lunch target | `aosp_umi-eng` |
| Build variant | `eng` |
| Target architecture | `arm64` |
| Primary variant | `armv8-a` |
| Secondary architecture | `arm` |
| Secondary variant | `armv7-a-neon` |
| Host | `linux-x86_64` |

The harness uses the exact r1 build-system checkout, the UMI device tree, Temurin JDK 8, and the two compiler prebuilts named by the r1 manifest. An initial lunch attempt exposed that the harness had inherited Bash `nounset`, unlike a normal interactive AOSP shell; the test was corrected and the real lunch flow then passed.

This establishes that the legacy AOSP product configuration can be selected and that its environment setup completes. It does **not** establish that every one of the 337 product package names has a provider in a complete synced platform tree, that the full Android system can be built, or that a boot image can be assembled or booted. Those remain separate milestones.


## ARMv7 secondary architecture: exact r1 compatibility check

A later Mi 10 recovery device tree uses `TARGET_2ND_ARCH_VARIANT := armv8-a` and `TARGET_2ND_CPU_VARIANT := cortex-a73`. Those values must not be copied into this Android 5.0 product without checking the older build system.

The exact AOSP `android-5.0.0_r1` directory `core/combo/arch/arm` contains only:

- `armv5te.mk`
- `armv5te-vfp.mk`
- `armv7-a.mk`
- `armv7-a-neon.mk`

There is no `armv8-a.mk` for the 32-bit ARM target in r1. The 64-bit ARM variant exists separately at `core/combo/arch/arm64/armv8-a.mk`.

The current UMI setting `TARGET_2ND_ARCH_VARIANT := armv7-a-neon` is therefore the valid conservative choice for the r1 secondary ABI. The exact r1 makefile emits `-march=armv7-a -mfloat-abi=softfp -mfpu=neon`. The current generic CPU variant avoids importing a later device-tree microarchitecture label that r1 does not explicitly tune for.

Reference for the later recovery tree: [simonsmh/android_device_xiaomi_umi BoardConfig.mk](https://github.com/simonsmh/android_device_xiaomi_umi/blob/master/BoardConfig.mk). This is a recovery configuration, not an AOSP r1 board baseline.

