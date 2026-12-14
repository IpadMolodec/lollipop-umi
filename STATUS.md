## Kernel probe follow-up: repair CSID patch matching and PDC register bounds (2026-12-14)

- Kernel build [#143](https://github.com/IpadMolodec/lollipop-umi/actions/runs/49268501483) stopped during deterministic source patching, before compilation. The new CSID patch used an overly strict multi-line whitespace match and found zero targets; this was a patch-script defect, not a compiler result.
- Replaced that brittle match with separate exact format/argument checks. The CSID log now prints the indexed vc[i] and dt[i] values using %u because both are uint32_t.
- Completed the PDC log format audit: irq_hw_number_t values use %lu, unsigned int fields use %u, and signed integer fields retain %d.
- Found and corrected an upstream PDC MMIO bounds bug: the old pin * 4 > pdc_cfg_size check allowed a register offset at the end of the mapping, and formed the MMIO pointer before checking the range. The revised code checks that the full u32 register fits before forming cfg_reg.
- Added post-patch assertions for these conditions. The next kernel run is required to validate the revised patch script and compile.

## HAL and boot-image parser regression suites passed (2026-12-14)

- Legacy HAL workflow [#399](https://github.com/IpadMolodec/lollipop-umi/actions/runs/49267758580) passed **67/67 steps**. This includes the DRM framebuffer layout regression test, framebuffer geometry and gralloc metadata tests under sanitizers, ARM64/ARMv7 HAL compilation, and target gralloc linking.
- Boot-image parser workflow [#2](https://github.com/IpadMolodec/lollipop-umi/actions/runs/49268307912) passed **3/3 tests**, including refusal to overwrite a non-empty extraction directory and rejection of an empty kernel section.
- The kernel baseline probe [#143](https://github.com/IpadMolodec/lollipop-umi/actions/runs/49268501483) is running with the latest CSID/IOMMU/PDC corrections. Its result is not yet known.
- These results are host/CI validation only. The HAL has not been run on the Mi 10, and no Android system/boot image exists.

## Kernel compile: fix CSID array logging, IOMMU u64 fields, and PDC hwirq format (2026-12-14)

- Kernel build [#142](https://github.com/IpadMolodec/lollipop-umi/actions/runs/49266827397) passed the previous camera-size and AW8697 fixes, then exposed three more upstream format/type issues.
- CSID invalid-VC logging passed the `vc` and `dt` array pointers to `%d`; it now logs the indexed values `vc[i]` and `dt[i]`.
- IOMMU free tracing stores `iova` as `u64` in the trace entry even though its input parameter is `unsigned long`; the trace format now uses `%llx` with explicit casts. The install event had the same pointer/u64 mismatch and is corrected as well.
- Qualcomm PDC tracing now prints the `unsigned long` hardware IRQ with `%lu`, not `%d`.
- Exact source assertions were added for all three changes. Kconfig warnings at two unrelated upstream symbols remain non-fatal.
- The next baseline build must confirm these changes and reveal any subsequent compiler blockers. No kernel Image artifact or boot image has been produced yet.

## Boot-image parser: reject malformed inputs and protect existing files (2026-12-14)

- Added focused Python regression tests for the Android boot-image inspector.
- The red test run [#1](https://github.com/IpadMolodec/lollipop-umi/actions/runs/49268185777) confirmed two defects: an empty kernel section was accepted, and extraction silently overwrote files in a non-empty output directory.
- The parser now rejects zero-length kernel sections and files shorter than the declared boot page. Extraction refuses to write into a non-empty directory or a path that is not a directory, preventing accidental replacement of existing files.
- The valid-image extraction test passed before the fix; the two safety/validation tests failed for the expected reasons. The follow-up parser workflow [#2](https://github.com/IpadMolodec/lollipop-umi/actions/runs/49268307912) passed all 3 tests.
- This tool remains a read-only boot-image inspection utility. It does not flash, modify, or interact with a device.

## HAL framebuffer format detection: support the DRM fbdev layout (2026-12-14)

- Added a regression test for the exact pixel layout emitted by the pinned kernel's DRM fbdev helper: 32 bpp, red offset 16, green 8, blue 0, and optional transparency at offset 24.
- The previous HAL accepted only red offset 0 / blue offset 16. That rejected the standard DRM XRGB/ARGB layout even though the pixel blitter already supported it.
- Added a bounds-checked 32-bit bitfield validator: RGB channels must be 8 bits, non-overlapping, and within 32 bpp; transparency may be absent or a non-overlapping 8-bit field. The HAL now uses this validator before advertising RGBA8888 source buffers. RGB565 behavior is unchanged.
- The test-first CI run [#398](https://github.com/IpadMolodec/lollipop-umi/actions/runs/49267425899) failed at the new assertion because the validator did not yet exist; this confirmed the regression test exercised the missing behavior. The implementation is now added; legacy HAL workflow [#399](https://github.com/IpadMolodec/lollipop-umi/actions/runs/49267758580) passed all 67 steps, including the geometry regression, gralloc checks, and ARM64/ARMv7 HAL build/link checks.
- No framebuffer has been tested on the phone; this remains a source/host-test correction.

## Kernel compile: correct camera size and IOMMU pointer formats (2026-12-14)

- Kernel build [#141](https://github.com/IpadMolodec/lollipop-umi/actions/runs/49265187980) successfully applied the UMI fbdev config patch, passed the required-config checks, and compiled beyond the earlier AW8697/IOMMU diagnostics.
- The next compile pass exposed:
  - `cam_icp_hw_mgr.c:3958`: `len` is `size_t`, but `cmd_desc[i].size` is `uint32_t`; the format must be `len: %zu size: %u`.
  - `iommu.h:194`: `table_base` and `pudp` are pointers, `pud` is `u64`, and `iova` is `unsigned long`; the correct formats are `%p`, `%p`, `%llx`, and `%lx`.
- Fixed the camera replacement tuple (the earlier tuple was accidentally a no-op) and corrected the IOMMU format string. Exact source assertions now check the resulting type-specific format strings.
- No warning suppression was added. No kernel artifact or boot image was produced by run #141.

## Confirm the current kernel's sync-file fragment (2026-12-14)

- Inspected the exact MiCode kernel source's `techpack/display/config/konadisp.conf`: for Kona it exports `CONFIG_SYNC_FILE=y` along with the MSM DRM/SDE/DSI options. The active build requires `CONFIG_ARCH_KONA=y`, so this fragment is in the build path.
- The UMI defconfig itself does not list `CONFIG_SYNC_FILE` or `CONFIG_SW_SYNC`; the former is supplied by the Kona Makefile fragment, while `CONFIG_SW_SYNC` remains unverified/disabled unless another config path selects it. The generated `.config` should be captured and inspected after the next successful build.
- This corrects the scope note in the Binder/sync audit: the old Lineage 20 config results are not blindly transferred, but the official MiCode source's own fragment has now been checked independently.

## Correct the UMI defconfig patch target (2026-12-14)

- Kernel build [#140](https://github.com/IpadMolodec/lollipop-umi/actions/runs/49264428532) stopped during patch application with `arch/arm64/configs/umi_user_defconfig: wrong type`.
- Inspected the pinned Git tree: the top-level `arch/arm64/configs/umi_user_defconfig` has mode `120000` and is a symlink to `vendor/umi_user_defconfig`; the vendor path is the regular tracked file.
- Corrected `0002-enable-fbdev-emulation-umi-defconfig.patch` to modify only the real vendor defconfig. The build script still verifies both paths; the top-level check follows the symlink.
- No kernel compilation occurred in run #140. The next run will retest patch application, config resolution and compilation.

## Kernel display-interface config audit (2026-12-14)

- Inspected the exact official Xiaomi kernel source pinned by the current build probe: `MiCode/Xiaomi_Kernel_OpenSource` commit `db67ca6001320efc1f945c270635434fc403a9d4`.
- Its `umi_user_defconfig` leaves `CONFIG_DRM_FBDEV_EMULATION` unset (Kconfig default is `n`). In `techpack/display/msm/msm_drv.c`, the `msm_fbdev_init(ddev)` registration is guarded by `#ifdef CONFIG_DRM_FBDEV_EMULATION`. Without the option, the planned fbdev HAL has no guaranteed `/dev/fb0` provider.
- Added `patches/kernel/0002-enable-fbdev-emulation-umi-defconfig.patch` to enable the option in both official UMI defconfig copies. The kernel build script now applies this patch and requires `CONFIG_DRM_FBDEV_EMULATION=y` after `olddefconfig`, while checking the source registration hook. This is the intended configuration fix; the next CI compile will test whether it introduces further build issues.
- Verified that the official MiCode Binder UAPI header at the pinned build commit is byte-for-byte identical to the Lineage 20 reference header used by the existing AOSP 5.0 ABI probe. The Binder layout result carries over; other config findings from the older tree do not.
- No framebuffer device has been tested on hardware; no boot image or ROM exists.

## Kernel compile: fix two newly exposed ARM64 format warnings (2026-12-14)

- Kernel build [#138](https://github.com/IpadMolodec/lollipop-umi/actions/runs/49261279980) passed the Trusty container build, pinned Xiaomi kernel checkout, deterministic patch application, source assertions, and entered the GCC 4.9 kernel compile.
- Compilation then exposed two additional upstream diagnostics promoted to errors:
  - `drivers/input/misc/aw8697_haptic/aw8697.c:2827` printed a pointer using `%d` and an `(int)` cast.
  - `include/trace/events/iommu.h:194` used `%lx` for pointer fields and 64-bit values.
- Added deterministic, narrowly scoped source fixes: use `%p` for the AW8697 pointer and use `%p` for IOMMU pointers plus `%llx` for the 64-bit values. Added exact post-patch assertions. No warning suppression was added and no device behavior was changed.
- Updated stale Binder/build/display documentation to reflect the completed protocol-v8 UAPI audit, validated legacy host container, current software-renderer patch behavior, and diagnostic tools being excluded from the first-boot package list.
- The next gate is a fresh baseline kernel build. The current failed run produced no kernel artifact, boot image, or ROM. No phone-side test or partition write occurred.

## Repository-wide static audit follow-up (2026-12-14)

- Reviewed the active 77-file work-branch tree, including workflows, device/product makefiles, build scripts, HAL sources, host tests, and all patch files.
- Confirmed documentation drift in the framebuffer README: it incorrectly claimed the smoke client was in the default product and described `HW_RENDER`/`HW_COMPOSER` as unconditionally rejected. The actual product excludes the smoke utility, and the allocator accepts those compatibility bits only when `HW_FB` is also present. Updated the README to match the code and tests.
- Found that the legacy fbdev workflow's pull-request path filter omitted several paths that its checks consume (device config, patches, build/legacy, and binder tests). Aligned the PR filter with the push filter so relevant PR changes cannot silently skip this validation.
- Expanded the standalone host-test runner to run framebuffer geometry tests as well as pixel tests, and to run gralloc-handle tests when exact AOSP header include paths are supplied. The CI workflow already runs all three test groups in separate steps.
- Corrected stale TASK.md host-environment status and next-step ordering. The Trusty/JDK 7 host preflight, target toolchains, and AOSP r1 product resolver are already validated; the full source sync/build remains blocked by runner capacity and missing Repo/base-image reproducibility pins.
- This is a static/source review plus documentation and test-trigger hardening. The HAL has not been run on Mi 10; no Android system or boot image exists. No device partitions have been modified.

## Kernel probe: correct ICP format assertion and focus baseline first (2026-12-14)

- Inspected failed run [#137](https://github.com/IpadMolodec/lollipop-umi/actions/runs/48782462179) and its job logs. The container build, pinned kernel checkout, and earlier source patches passed.
- The run stopped before GCC compilation because the patch script carried a no-op ICP camera patch expecting `size: %u`; the pinned Xiaomi source already correctly uses `size: %zu` for its `size_t` field. The patch expected a string absent from the source and aborted with “Expected 1 patch targets … found 0”.
- Removed that no-op patch and changed the post-patch assertion to verify the actual upstream `%zu` format. No warning checks were disabled and no kernel source behavior was changed for this correction.
- Reduced the immediate CI matrix to the baseline user-defconfig build only. DEBUG_FS and DEBUG_INFO profiles are deferred until the baseline reaches a successful kernel Image, avoiding three identical failures and unnecessary runner use.
- Next acceptance gate: source validation completes, GCC 4.9 compiles the pinned kernel, and the workflow uploads the kernel `Image` artifact. This is still a kernel-only artifact, not an Android boot image or ROM.
- No boot image has been built, no phone-side test has been attempted, and no device partitions have been modified.

## Trace header path follow-up (2026-12-11)

- Reviewed the pinned kernel's `include/trace/define_trace.h`: its documented `TRACE_INCLUDE_PATH` is relative to that header, not to the trace header's own directory.
- Tightened both in-tree trace paths in `build/kernel/build-umi-kernel.sh` accordingly:
  - HID: `../../drivers/hid`
  - PLL: `../../techpack/display/pll`
- Added/updated the corresponding exact source validations.
- Follow-up commit: `50fc28737cdc7edf46928dbb0dae370a34838010`.
- Build [#115](https://github.com/IpadMolodec/lollipop-umi/actions/runs/48766649927) is running against this commit. Build [#114](https://github.com/IpadMolodec/lollipop-umi/actions/runs/48765831315) remains in progress in the GitHub Actions status API; neither has published an artifact yet.
- This remains a kernel-only build probe. No boot image or hardware validation is claimed.

## HID trace include-path correction (2026-12-11)

- Kernel build run [#113](https://github.com/IpadMolodec/lollipop-umi/actions/runs/48764222120) passed source patch validation and entered kernel compilation, then failed because `drivers/hid/hid-trace.h` declared `TRACE_INCLUDE_PATH .`. The trace generator consequently searched for `./hid-trace.h` from the kernel build include context and could not resolve the header.
- Updated the deterministic source patch in `build/kernel/build-umi-kernel.sh` to set `TRACE_INCLUDE_PATH drivers/hid`, and added an explicit post-patch validation.
- Fix commit: `dae87ba6d1a11a262851a8266bf5fdfa5a321d50`.
- Kernel build run [#114](https://github.com/IpadMolodec/lollipop-umi/actions/runs/48765831315) is running against that exact commit. The legacy container and checkout steps passed; kernel compilation is in progress. No artifact or successful kernel Image is claimed yet.
- Scope remains kernel Image only, not a boot image or complete Android 5.0 ROM. No device partitions have been modified.

## Kernel Image probe continuation (2026-12-11)

- The initial standalone kernel workflow reached the toolchain step but failed because the unpinned/default toolchain checkout did not provide the expected GCC executable.
- The revised workflow now uses the Android 5.0.0_r1 GCC 4.9 toolchain tag and a disposable Ubuntu Trusty build container.
- Run [48763799007](https://github.com/IpadMolodec/lollipop-umi/actions/runs/48763799007) built the container, fetched the pinned Xiaomi kernel source, and applied the compatibility patch set. It then stopped in a source-validation grep because the HID log-string check was over-escaped. The kernel compiler was not reached.
- Corrected the HID validation patterns in commit `52e95e1c0ef4a0dd92b63e6a07bcda55f27ee67b`.
- Run [48764222120](https://github.com/IpadMolodec/lollipop-umi/actions/runs/48764222120) is testing that correction. No `umi-Image` artifact exists yet.
- This remains a kernel-only probe. It does not produce a boot image, system image, or complete Android ROM, and no device partitions are touched.

## AOSP r1 product resolver milestone (2026-12-06)

- Dedicated CI [run #5](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47563788317) passed on commit `a562e88ea014d7bfa10bdba446e2f95cd2de5253`.
- The new harness runs AOSP `android-5.0.0_r1`'s own `get-all-product-makefiles`, product selection logic from `core/product_config.mk`, `import-products`, `check-all-products`, and `resolve-short-product-name`.
- The resolver selected `device/xiaomi/umi/aosp_umi.mk`, validated `PRODUCT_NAME=aosp_umi`, `PRODUCT_BRAND=Xiaomi`, and `PRODUCT_DEVICE=umi`, and resolved 337 product package entries including `Launcher2`.
- CI [#7](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47564012456) passed the exact AOSP r1 board-discovery algorithm from `core/envsetup.mk`: it found and included `device/xiaomi/umi/BoardConfig.mk`, set `TARGET_DEVICE_DIR`, and validated ARM64 + ARMv7 + 64-bit Binder.
- CI [#8](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47564077361) additionally confirmed that AOSP r1 contains both selected architecture variant makefiles: `core/combo/arch/arm64/armv8-a.mk` and `core/combo/arch/arm/armv7-a-neon.mk`.
- CI [#9](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47564149911) passed the exact AOSP r1 manifest/toolchain audit: ARM64 resolves to GCC 4.9 and ARMv7 secondary ABI to GCC 4.8, and both matching prebuilt projects are present in `default.xml`.
- CI [#10](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47564335303) executed AOSP r1's actual `combo/select.mk` for both ABIs and resolved the expected GCC prefixes and architecture makefiles.
- That run exposed ARMv7 flags leaking into the deferred ARM64 CFLAGS through the shared `arch_variant_cflags` variable. `BoardConfig.mk` now snapshots any pre-existing primary `TARGET_GLOBAL_CFLAGS` before combo selection; CI [#11](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47564441363) confirms ARM64 flags no longer contain ARMv7 `-march`, `-mfpu`, or `-msoft-float`, while the secondary ABI retains its ARMv7-A/NEON flags.
- CI [#13](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47564538806) passed the exact AOSP r1 ABI-list resolution: `arm64-v8a` primary, `armeabi-v7a,armeabi` secondary, combined order `arm64-v8a,armeabi-v7a,armeabi`; the imported `core_64_bit.mk` enables both 32-bit and 64-bit apps.
- CI [#14](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47564748366) first attempted the actual `config.mk` entry point but correctly exposed missing legacy build prerequisites in the runner: GCC prebuilt binaries and JDK 8 `tools.jar`.
- CI [#18](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47564948337) reached the actual `lunch` function but the harness's inherited Bash `nounset` mode conflicted with the legacy script's unset `TOP` check; the test shell was corrected to match a normal interactive shell.
- CI [#19](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47564988874) passed the actual AOSP r1 `source build/envsetup.sh; lunch aosp_umi-eng` flow, including `check_product`, `setpaths`, `set_sequence_number`, and `printconfig`. It reported Android 5.0 / build ID `LRX21L`, `aosp_umi-eng`, ARM64 primary, ARMv7 secondary, and `AOSP_R1_LUNCH_AOSP_UMI_ENG=PASS`.
- Audited the exact r1 `core/Makefile` boot-image rules: `TARGET_NO_BOOTLOADER=true` only omits a bootloader target; the normal boot image still requires a kernel and ramdisk. The current UMI tree has no `device.mk`, kernel integration/defconfig, or verified prebuilt kernel. This is documented in `docs/boot-image-compatibility.md`; no kernel or boot parameters were guessed.
- Further source audit: AOSP r1 has no 32-bit ARM `armv8-a.mk`; its supported secondary variants include `armv7-a-neon`, confirming the current conservative setting and ruling out copying the later recovery tree's `armv8-a` value. See `docs/product-config-audit.md`.
- Identified official Xiaomi kernel-source candidate `MiCode/Xiaomi_Kernel_OpenSource` branch `umi-q-oss` at `db67ca6001320efc1f945c270635434fc403a9d4` (Linux 4.19.81). Its UMI defconfig enables Ashmem, ION, Binder IPC, and KGSL. It remains unintegrated pending Binder/sync/userspace and exact boot-image compatibility review; see `docs/boot-image-compatibility.md`.
- Added the exact Android 5.0.0_r1 ARM64 GCC 4.9 and ARMv7 GCC 4.8 prebuilts from the pinned manifest, plus Temurin JDK 8. CI [#16](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47564823385) then passed the actual `build/core/config.mk` `dumpvar-*` path used by `envsetup.sh`'s `get_build_var()`, resolving `umi`, `arm64`, secondary `arm`, both ABI lists, and both actual compiler paths.
- CI [#246](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47563397652) also passed the full legacy HAL workflow, including the new exact-tag module declaration audit for the first-boot package set.
- The harness creates a temporary `build/target` symlink because the exact r1 `locales_full.mk` contains a legacy relative include of `build/target/product/languages_full.mk`; it removes that symlink on exit.
- The exact AOSP r1 `config.mk` dumpvar path and actual `envsetup.sh` `lunch aosp_umi-eng` flow both pass. The scoped checkout still does not resolve every `PRODUCT_PACKAGES` provider in a complete platform source tree, run a full `m` build, build an image, or prove bootability.
- First boot remains **0%**. No phone partitions were modified.

## Product package inheritance audit (2026-12-06)

- CI [#245](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47561373507) passed all 63 numbered steps on commit `f6a2a2f7738b90c7735d1ec7085765edf66e62cf`.
- Corrected the package audit to follow the exact `full_base.mk -> generic_no_telephony.mk -> core.mk -> core_base.mk -> core_minimal.mk -> base.mk -> embedded.mk` inheritance chain in AOSP `android-5.0.0_r1`.
- Replaced a regex-based package-token check with literal token matching; this avoids treating the `++` in `libstdc++` as regex operators.
- Verified that the inherited embedded product supplies the common runtime/graphics packages checked by CI, while the UMI product explicitly adds `libbacktrace`, `libunwind`, `libunwind-ptrace`, and `libgccdemangle`.
- This remains a source-level package audit. It does not execute the full legacy product resolver or prove that `lunch aosp_umi-eng` succeeds in a complete AOSP checkout.
- Full AOSP product build, boot image assembly, and phone boot remain uncompleted. First boot remains **0%**.

## Latest continuation (2026-12-06)

- CI [#243](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47560321319) passed all 63 numbered workflow steps on commit `25d84906a47a9dc9e266fb52120fc64b06941995`.
- For both ARMv7 and ARM64, the run linked Android 5.0 `libbacktrace.so`, `libutils.so`, and `libui.so`, alongside `libunwind`, `libunwind-ptrace`, STLport, and the Bionic C++ ABI provider.
- The scoped C++/unwind provider audit passed for `libbacktrace` and `libutils`; the Android C++ imports in `libui` were also matched to its declared direct providers. This does not establish complete system-wide runtime closure.
- The workflow uses API 21 `libc.so`/`libm.so` link-time stubs to model dependencies. They are not runtime libraries and are not intended for the device image.
- Added [the CI report and boot-image research notes](docs/ci-2026-12-06-platform-library-link-milestone.md). Independent UMI references disagree on or describe different boot-image packaging arrangements, so header version, offsets, and DTB placement remain unverified until the exact stock `boot.img` is available.
- Still not done: full AOSP source-tree product parse/build, `lunch aosp_umi-eng`, boot-image assembly, and actual phone boot. First boot remains **0%**. No phone partitions were modified.

# Project status

## Full target-library pipeline completed (2026-12-06)

- HAL/graphics CI #254 completed successfully: all 66 workflow steps passed. This is the first complete pass of the expanded selected-library pipeline, including ARMv7 and ARM64 HAL/gralloc, libETC1, libGLES_android link-shape, libsync, libhardware, liblog, libcutils, libpixelflinger, libui, libutils, libbacktrace, libunwind, and C++ provider checks.
- The run uploaded 22 artifacts, including linked target ELFs for gralloc, libETC1, libGLES_android, libui, libutils, libbacktrace, libunwind, and supporting platform providers. These are intermediate artifacts, not a complete Android system image. Artifacts expire between 2026-12-13 and 2026-12-20.
- HAL/graphics CI #255 is a repeat run on the new commit and is still in progress; no failures had appeared at the latest poll.
- Legacy host CI #17-#19 now includes a new check that clones the exact Android 5.0.0_r1 ARM64 GCC 4.9 and ARMv7 GCC 4.8 prebuilts inside Ubuntu Trusty, executes both C/C++ compilers, and verifies their output ELF machine types. This validates the official target compiler binaries on the legacy host, not a complete AOSP build. Runs #17-#19 are still in progress.
- Full AOSP source sync, generic ARM64 system build, UMI product build, kernel integration, boot image assembly, and device boot remain incomplete. First boot remains 0%; no phone partitions have been modified.


## Latest repeated host and graphics validation (2026-12-06)

- Legacy host container CI #10, #11, #12, #13, and #14 all completed successfully. These reruns confirm the Ubuntu Trusty / OpenJDK 7 container and read-only preflight are reproducible.
- HAL/graphics CI #253 completed successfully. It passed the exact AOSP r1 software-display integration audit, ARM64 and ARMv7 HAL object compilation, the libETC1 target ELF build, and the complete libutils source compilation stage. The workflow also completed its artifact and cleanup steps.
- HAL/graphics CI #254 is still running. At the latest check, 53 of 65 steps had succeeded; it had reached the exact Android 5 libunwind / libunwind-ptrace build for both ARMv7 and ARM64. No step had failed.
- CI #254 includes the broader repeated build chain: HAL/gralloc, libETC1, libui, libutils, libGLES_android, libsync, libhardware, liblog, libcutils, libpixelflinger, Binder ABI comparison, and unwind/backtrace providers.
- These checks still produce selected target objects and shared-library link artifacts, not a complete Android /system, boot image, or phone boot.


## Legacy build-host validation passed (2026-12-06)

- CI [#9](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47624939996) completed successfully using commit `07347b6b999369cdf2eefd0375f23e6e195de01a`.
- Docker successfully built the Ubuntu 14.04 Trusty container and installed the archived OpenJDK 7 / multilib host dependencies.
- The read-only host preflight passed all checks: Java 7 runtime, `javac` 7, JDK `tools.jar`, Python 2, GNU make, GCC/G++, and working 32-bit compiler support.
- This validates the legacy host environment only. It does not validate the full AOSP source sync, generic ARM64 system build, UMI product build, boot image, or device boot.
- Next gate: use this container with the pinned Android 5.0.0_r1 source and validate the official prebuilt toolchains, then attempt an unmodified generic ARM64 build before the UMI product build.


## Target ELF linkage milestone (2026-12-06)

- CI [#250](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47624721619) completed successfully.
- It produced ARMv7 and ARM64 target-architecture shared ELF link-smokes for Android 5.0 `libbacktrace.so`, `libutils.so`, `libui.so`, and the UMI `gralloc.umi.so` prototype, plus `libunwind`, `libunwind-ptrace`, `libstlport`, `libstdc++`, `libgccdemangle`, `libcutils`, `liblog`, `libhardware`, and `libsync` dependency artifacts.
- CI artifacts are available for 14 days from run #250. They are intermediate target ELFs/link-smokes and object bundles, not a complete `/system` tree. API 21 `libc.so`/`libm.so` stubs are used only for link-time dependency modeling and are explicitly excluded from device/runtime artifacts.
- The run also checked the declared C++/unwind provider closure for `libbacktrace` and `libutils`. This remains a scoped dependency check, not a complete Bionic/runtime closure or an Android system build.
- Follow-up CI #251 and #252 continue compiling additional exact AOSP r1 graphics/runtime sources and checking the software-display integration.
- The Ubuntu 14.04 host container remains unvalidated. Runs #7/#8 exposed TLS and then inconsistent Trusty package-version sources; commit `07347b6` now removes inherited ESM source entries and enables the matching Trusty release, updates, and security pockets. CI #9 is the current validation attempt.
- Full AOSP source-tree sync/build, kernel integration, boot-image assembly, and actual device boot remain incomplete. First boot remains **0%**. No phone partitions were modified.


## Multilib framebuffer HAL path correction (2026-12-05)

- Audited the exact AOSP `android-5.0.0_r1` `core/shared_library.mk` and `core/base_rules.mk`. Shared libraries default to both ABIs; the legacy build explicitly warns against `LOCAL_MODULE_PATH` in a multiarch build and provides `LOCAL_MODULE_RELATIVE_PATH` for the ABI-specific output directories.
- Found and fixed a real device-tree defect: `gralloc.umi` had hard-coded `$(TARGET_OUT_SHARED_LIBRARIES)/hw`, which bypasses the primary/secondary architecture output roots and can put both ELF variants in the same directory.
- Changed the HAL module to `LOCAL_MODULE_RELATIVE_PATH := hw`. This preserves both ABIs and lets AOSP place them under their matching `/system/lib/hw` and `/system/lib64/hw` paths.
- Documented the evidence in [docs/product-config-audit.md](docs/product-config-audit.md).
- CI [#219](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47552036922) is running the full existing targeted workflow against the HAL change. At the latest check, its sanitizer checks, source audits, both HAL object cross-compiles, and gralloc link-smoke step had passed; later platform-library steps were still running. This is not a full AOSP product build.
- CI workflow assertion experiments briefly produced invalid workflow runs with no jobs. The workflow was restored to the previously verified configuration from commit `81231276`; restoration validation is running as CI #224. The experimental assertion changes are not retained.
- No full AOSP product build, boot image, or phone boot is claimed. No partitions were modified.

## Current continuation (2026-12-05)

- Corrected the stale product-package assertion in the GitHub Actions workflow: diagnostics are now explicitly forbidden from the first-boot product package list instead of being required by the CI audit.
- CI [#218](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47551685576), commit `81231276`, passed source-integration validation, kernel fbdev-emulation patch verification, framebuffer pixel tests with sanitizers, Android 5.0 HAL-header retrieval, and the software-renderer patch check. The exact software-display integration audit was still running at the last inspection.
- This workflow is a collection of targeted integration/compile checks. It is not a full AOSP product parse, full platform build, boot-image build, or device boot.
- No stock Mi 10 boot image has been retrieved or parsed. No image has been assembled and no phone partitions have been modified.
- Next engineering gate: complete the display integration audit, then move from isolated library checks to a reproducible full AOSP source-tree product parse/build. Do not mark the device product build-ready until `lunch aosp_umi-eng` has actually succeeded in a complete `android-5.0.0_r1` checkout.

## Verified milestone state

| Milestone | Evidence-based state |
|---|---|
| Source overlay and patch preparation | Script and patch preflight implemented; not yet run on a full AOSP checkout |
| ARMv7/ARM64 platform library work | Selected libraries/objects compiled and linked in CI; complete runtime closure not proven |
| Framebuffer HAL | HAL sources compile against Android 5 headers; target link smoke is partial; no device runtime test |
| Product selection | Product metadata and legacy lunch registration audited at source level; actual `lunch` not run |
| Full AOSP product build | Not run |
| Boot image / DTB | Stock image unavailable; format and offsets unverified |
| Temporary boot on Mi 10 | Not attempted |
| Launcher2 on device | Not achieved |

## Latest platform-library milestone (2026-12-05)

- CI [#47550174551](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47550174551) completed successfully with all 64 steps passing.
- Built/linked Android 5.0.0_r1 platform libraries for ARMv7 and ARM64, including `libbacktrace.so`, `libutils.so`, and `libui.so`, plus supporting graphics/runtime components.
- Cross-compiled and linked the framebuffer `gralloc.umi.so` link-smoke ELFs for both ABIs against a minimal purpose-built `libcutils.so` provider. This validates target ELF shape and selected imports, not the complete runtime dependency closure.
- Separately compiled the framebuffer HAL sources against Android 5.0 headers and linked a host-side smoke object with libcutils stubs. This is not a target runtime test.
- Added [the detailed CI report](docs/ci-2026-12-05-platform-library-integration.md), including exact limits of the evidence.
- Still not done: complete AOSP source sync/build, `lunch aosp_umi-eng`, stock boot image retrieval/parsing, boot image assembly, and phone boot. No partitions were modified.

## Source-integration hardening (2026-12-05)

- Reviewed the newly added source-preparation path against the exact patch set. Found that the SurfaceFlinger framebuffer-usage patch contains zero-context hunks; the first script version used ordinary `git apply`, while the existing CI audit correctly requires `--unidiff-zero`.
- Updated `prepare-source.sh` to use `--unidiff-zero` for that patch and preflight all seven patches before copying the device/hardware overlays or modifying AOSP source. This prevents a predictable patch mismatch from leaving a half-prepared checkout.
- Added CI coverage for script syntax, explicit zero-context handling, and overwrite protection. The first CI attempt failed only because one assertion incorrectly expected a multi-line shell command to appear on one line; corrected that assertion in commit `6f8d694`.
- Corrected workflow [#47550174551](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47550174551) completed successfully: all 64 steps passed, including source-integration validation and the framebuffer patch checks.
- No AOSP tree was synced or built in this environment, and no device image or phone-side test exists. No partitions were modified.

## Source integration milestone (2026-12-05)

- Added `build/legacy/prepare-source.sh` to connect the existing UMI device tree, framebuffer/Binder support code, and first-boot patches to a clean AOSP `android-5.0.0_r1` checkout.
- The script overlays `device/xiaomi/umi` and `hardware/xiaomi/umi`, then applies the four `frameworks/native` patches, two `frameworks/base` patches, and the Launcher2 software-rendering patch. It detects already-applied patches and refuses to overwrite existing device/hardware directories.
- Documented the exact source-preparation and product-selection sequence in `build/legacy/README.md`.
- This closes a missing integration step in the repository workflow: the device/product code and its patch set now have one reproducible application path instead of relying on manual copying.
- **Not yet proven:** the script has not been run against a complete synced AOSP tree; `lunch aosp_umi-eng` has not been confirmed; no full platform build, boot image, or phone boot exists. The exact stock Mi 10 boot image is still unavailable.
- No changes were made to the phone or its partitions.

## CI #214: Binder runtime probe cross-compilation (2026-12-05)

- GitHub Actions [#214](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47544189661) completed successfully; all 63 workflow steps passed.
- The read-only `binder_device_probe.cpp` source now compiles for ARMv7 and ARM64, and `readelf` confirms the expected ELF machine types.
- The first attempt failed because legacy GCC 4.8 treated aggregate zero-initialization as `-Wmissing-field-initializers` under `-Werror`. The source now initializes `protocol_version` explicitly.
- This is compile-only evidence: the probe has not yet been linked into a complete Android product image or run on the Mi 10. No live `/dev/binder` ioctl has occurred.
- Overall progress remains **33%**; the next meaningful milestone is a real, reproducible boot-chain/image build, not another isolated compile check.

## CI #211: linked Android 5.0 graphics/runtime library milestone (2026-12-05)

- GitHub Actions [#211](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47535463408) completed successfully on commit `0027c8fe7da2c20f571e5fe37ca69ae201c0b483`; all 63 workflow steps passed.
- Linked exact AOSP `android-5.0.0_r1` `libutils.so` and `libui.so` for ARMv7 and ARM64. The `libui.so` ELFs have the expected machine types, SONAME, and direct dependencies on `libcutils.so`, `liblog.so`, `libutils.so`, `libhardware.so`, and `libsync.so`.
- The provider-aware audit confirms all Android C++ imports in `libui.so` are exported by its declared platform providers. Remaining imports include Bionic/POSIX, C++ runtime, logging, tracing, hardware-module and sync APIs; this is a link-shape/provider milestone, not proof that the full runtime closure or implementations work on-device.
- Independently inspected artifact [`libui-aosp-r1-shared-elf-armv7-arm64`](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47535463408/artifacts/15939183326): ARMv7 is ELF32/ARM EABI and ARM64 is ELF64/AArch64; both declare the five expected direct dependencies and SONAME `libui.so`.
- Existing Binder compile-time UAPI probe also passed for both ABIs. It validates selected protocol/structure/ioctl invariants only; no live `/dev/binder` transaction has been tested.
- Added `umi-binder-device-probe`, a read-only `/dev/binder` diagnostic that issues only `BINDER_VERSION`. It remains defined in the hardware tree for explicit diagnostic builds but was removed from the default `aosp_umi` package list during the first-boot cleanup. CI #213 originally exposed a legacy GCC 4.8 aggregate-initialization warning; that source issue was fixed. No device-side Binder check has occurred.
- Audited both pinned Kona base defconfigs: Binder IPC, Binderfs, Ashmem, and ION are enabled in both. `ANDROID_BINDER_DEVICES` falls back to `binder,hwbinder,vndbinder` in Kconfig. `SYNC_FILE` is absent from both base defconfigs and defaults to `n`. Although `konadisp.conf` exports `CONFIG_SYNC_FILE=y`, it is included by the display Kbuild Makefile, not proven to be a Kconfig merge; `drivers/dma-buf/Makefile` still gates `sync_file.o` on the effective config value. `SW_SYNC` defaults to `n`, and `ION_SYSTEM_HEAP` is not explicitly enabled in either base defconfig. The current custom fbdev gralloc uses Ashmem CPU buffers and does not request ION; hardware HWC/GPU allocation is deferred, so the missing ION system heap is not currently a blocker for this minimal path. The actual merged `.config` remains unknown. The pinned `AndroidKernel.mk` shows the normal path invokes the selected defconfig directly; its 32-bit Binder override is conditional on a 32-bit userspace target and should not apply to this ARM64 userspace. Next: reproduce the exact selected defconfig output, verify Binder/Ashmem device-node setup, and move toward the minimal init/ramdisk build. The exact stock Mi 10 boot image is still missing.
- This is a substantial linked-library milestone. Overall project estimate advances from **32% to 33%**. No system image, boot image, or device boot exists yet.

Last updated: 2026-12-05

## CI #203: Android 5.0 libunwind provider milestone (2026-12-05)

- GitHub Actions [#203](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47532542750) completed successfully on commit `5ff09c6a47d89835bc96c2690a25d975bf04bf5c`; all 57 workflow steps passed.
- Built and uploaded exact Android 5.0.0_r1 `libunwind.so` and `libunwind-ptrace.so` for ARMv7 and ARM64. The previous host `-lc` failure was fixed by filtering the host-libc argument from libtool's shared-link invocation and supplying Bionic CRT objects.
- The seven exact AOSP r1 `libbacktrace` source units also compiled for both ABIs. This remains an object compilation milestone; it is not yet a linked or runtime-validated `libbacktrace.so`.
- Artifacts: [libunwind target ELFs](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47532542750), [libbacktrace target objects](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47532542750).
- Overall project estimate remains **32%**. No system image, boot image or device boot exists yet.


Last updated: 2026-12-05

## Overall progress

## Progress by workstream

These percentages measure completed engineering work inside each workstream, not elapsed time.

| Workstream | Progress | Main remaining blocker |
|---|---:|---|
| Target/device research | 85% | Exact stock boot image and several binary interfaces |
| Device tree scaffold | 15% | BoardConfig, kernel, partitions and vendor rules are not validated |
| Kernel compatibility | 45% | Final merged config and userspace contracts need testing |
| Binder compatibility | 65% | Header/layout and ioctl comparisons compile for ARMv7/ARM64; runtime /dev/binder validation remains |
| Boot image / DTB | 20% | Stock boot.img has not been retrieved or parsed |
| Graphics / display | 70% | Dual-ABI gralloc and libhardware target ELF links pass; runtime framebuffer presentation, final SurfaceFlinger integration, HWC and fences remain |
| Audio / camera / sensors / radio | 5% | Vendor binaries and legacy HAL compatibility unverified; deferred |
| Build environment | 25% | Exact AOSP 5.0 ARM64 GCC 4.9 toolchain is pinned and verified; full legacy host environment and AOSP build remain untested |
| Generic AOSP 5.0 build | 0% | No successful build yet |
| Mi 10 boot image | 0% | No image assembled |
| Launcher on device | 0% | Depends on all boot, framework and display work above |

**Main problem:** the display stack. Even with a working kernel and framework, Android cannot show the Launcher until Lollipop can allocate display buffers and present them through a compatible path.


**Estimated project progress: 32%.**

This is a milestone estimate for the entire port, not a claim that 20% of a working ROM exists. No bootable image has been built.


## Current milestone table

| Этап | Готовность |
|---|---:|
| Создание GitHub-проекта | 100% |
| Изучение исходников Mi 10 | 100% |
| Проверка совместимости Android 5.0 | 44% |
| Подготовка системы сборки | 25% |
| Адаптация ядра | 0% |
| Адаптация драйверов | 10% |
| Первая загрузка системы | 0% |
| Проверка работы телефона | 0% |

**Общий прогресс: 32%.**

## CI #192: libutils source set and libgccdemangle provider checkpoint (2026-12-05)

- GitHub Actions [#192](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47527871638) completed successfully on commit `9542742d080ee385f6d9188c6f1d72f3a9fed74b`.
- Compiled all 27 exact AOSP `android-5.0.0_r1` device `libutils` translation units for ARMv7 and ARM64. These are object files, not a linked `libutils.so`.
- Compiled the exact AOSP r1 `gcc-demangle/cp-demangle.c` provider for both target ABIs and checked ELF machine type plus the `__cxa_demangle` export.
- The resulting `libutils` and `libgccdemangle` artifacts are retained by the workflow. The next required dependency in the AOSP `libutils` graph is `libbacktrace`, which itself requires `libunwind` and `libunwind-ptrace`.
- No linked `libutils.so`, complete runtime dependency closure, system image, boot image, or device boot has been produced. Overall project estimate remains **32%**; first desktop remains 0%.

## CI #193: exact AOSP r1 libbacktrace cross-compile queued (2026-12-05)

- Added a dual-ABI cross-compilation step for the seven exact AOSP r1 `libbacktrace` translation units, with architecture checks and an artifact upload.
- The source revision is [`616b51a`](https://github.com/IpadMolodec/lollipop-umi/commit/616b51add62cd2dc017ed7e2b1f37ae31ca2982b). GitHub Actions [#193](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47528071432) is still running through earlier graphics/library gates; the new backtrace step has not yet been reached.
- The workflow pins `platform/external/libunwind` to the Android 5.0.0_r1 tag and checks for both public unwind headers before compiling. This is a source/compile checkpoint only, not a linked `libbacktrace.so`.

## CI #174: Android 5.0 libcutils and liblog dual-ABI source milestone (2026-12-05)

- GitHub Actions [#174](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47518762992) completed successfully on commit `6ea198f361fcf217f3c45834662c5248eac0bd9a`.
- Compiled the Android 5.0.0_r1 `libcutils` common and target C source families, plus the architecture-specific atomic/memory sources, for ARMv7 and ARM64. Linked target `libcutils.so` ELF outputs for both ABIs and checked the expected Ashmem, Native Handle, property and ARM atomic exports.
- Compiled and linked the complete logd-enabled Android 5.0.0_r1 `liblog` source set for ARMv7 and ARM64. The workflow verified the target ELF architecture, SONAME and expected public log-reader/writer exports.
- Rebuilt the gralloc link against the newly expanded `libcutils.so`; the workflow completed all remaining graphics/library compilation and ELF-shape gates and uploaded the dual-ABI artifacts.
- **Scope limitation:** this closes the selected AOSP source compilation and smoke-link gate, not the complete runtime dependency graph. The `libcutils.so` and `liblog.so` outputs still have external Bionic/platform imports; `libcutils` still needs the proper shared `liblog` dependency treatment and a symbol-provider audit. No full AOSP build, system image, boot image or device boot has been produced.
- This is a substantive verified provider milestone. Overall project estimate advances from 29% to **30%**; first desktop remains 0%.

## CI #179: libcutils and liblog dependency milestone (2026-12-05)

- GitHub Actions [#179](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47519534231) completed successfully on commit `ae687c8de3d7e676c365d2e2c88d7ffe7dd1db9b`; all 47 workflow steps passed.
- Re-linked the full selected Android 5.0.0_r1 target `libcutils` object set for ARMv7 and ARM64, including all five logd-enabled static `liblog` objects.
- Both resulting `libcutils.so` ELFs declare SONAME `libcutils.so` and DT_NEEDED `liblog.so`. They export `__android_log_print`, `__android_log_buf_print`, `android_logger_list_read`, Ashmem, Native Handle and property APIs.
- Downloaded artifact `libcutils-aosp-r1-static-and-shared-liblog-armv7-arm64` (ID `15932108126`) and independently inspected both ELFs. Remaining dynamic imports: 113 on ARMv7 and 112 on ARM64; these are Bionic/system interfaces and still need exact export-set validation.
- This closes the missing static/shared log-provider edge for libcutils, but does not close the complete runtime graph or produce a bootable image. The verified dependency milestone advances overall project estimate from 30% to **31%**. First desktop remains 0%.

## CI #180: libsync dependency milestone (2026-12-05)

- GitHub Actions [#180](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47519845044) completed successfully on commit `250fe4d45557166981fe1c68c0e163fc66db9654`; all 48 workflow steps passed.
- Re-linked `libsync.so` for ARMv7 and ARM64 with the exact AOSP-declared shared `liblog.so` dependency.
- Independently inspected artifact `libsync-aosp-r1-liblog-dependency-armv7-arm64` (ID `15932243788`): both ELFs have the correct architecture, SONAME, `DT_NEEDED: liblog.so`, and expected fence API exports. Remaining observed `strlcpy` import is expected from Bionic.
- This closes the shared log dependency edge for both `libcutils` and `libsync`; it does not prove runtime fence operation or close the entire Bionic/provider graph. Overall estimate advances from 31% to **32%**. First desktop remains 0%.

## Latest verified implementation change

- GitHub Actions run #100 completed successfully on commit `e1e19f950da0709d9dc85055342f8fdf21d09d30`. All 17 checks passed, including ARM64 and ARMv7 HAL object compilation against the pinned Android 5.0 headers. This closes the missing-`<type_traits>` toolchain issue.
- CI run #103 compiled the exact Android 5.0 `ashmem-dev.c` and `native_handle.c` sources for ARM64/ARMv7, linked a focused `libcutils.so` subset, then linked gralloc against it. The check verifies target ELF machine, SONAME, `DT_NEEDED` and that Ashmem/Native Handle imports are resolved. It is not the complete platform libcutils or final AOSP module link; Bionic, logging and C++ runtime dependencies remain.
- **Framebuffer HAL target-link milestone (2026-12-05):** GitHub Actions run [#152](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47514207152) passed all 41 steps. It linked `gralloc.umi.so` and `libhardware.so` for ARMv7 and ARM64, alongside the required Android 5.0 `libcutils.so`, partial `liblog.so` and `libdl.so` providers. Artifact inspection confirmed ELF architectures, SONAMEs, `DT_NEEDED` entries and provider exports. This is not a device-side framebuffer test or a completed AOSP build. A follow-up change removes avoidable C++ allocation-runtime imports from the framebuffer context; CI #153 subsequently verified the ARMv7/ARM64 gralloc ELF imports.
- **Software display and target-library checkpoint (CI #154, 2026-12-05):** [run #154](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47514875063) passed all 40 steps. The run rebuilt the corrected framebuffer HAL, compiled exact AOSP r1 `libui` sources for ARMv7/ARM64, built target `libETC1.so` ELF files for both ABIs, and produced target `libsync.so` and `libhardware.so` artifacts plus combined relocatable software GLES/pixelflinger objects. The `libETC1.so` artifacts have the expected SONAME and only `memcmp`/`memcpy` unresolved imports, which belong to the target C runtime; they were built with a smoke-link recipe and do not yet have a verified `DT_NEEDED` libc entry. `libui` remains a set of target object files, and `libGLES_android` remains a relocatable/link-shape artifact with platform and runtime imports outstanding. The framebuffer HAL's `fbdev_post()` now preserves the actual blitter error code. This is not a full AOSP library closure, system image, boot image, or device boot.

- **Software graphics integration milestone (2026-12-05):** GitHub Actions [#107](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47510740377) passed all 33 steps. It produced ARMv7 and ARM64 target objects for the exact Lollipop `libpixelflinger`, selected `libGLES_android` sources, `libETC1`, and `libui`; the combined relocatable GLES objects no longer contain unresolved `ggl*` or `etc1_*` references. Artifacts: `lollipop-umi-combined-software-graphics`, `libui-aosp-r1-target-objects`, `libpixelflinger-aosp-r1-target-objects`, and `libetc1-target-elf-smoke`. This is not a final `.so` link: platform libraries and Bionic/C++ runtime imports remain unresolved.


- The Mi 10 4.19 kernel source contains both the older framebuffer/MDSS DSI implementation and the newer DRM/SDE/DSI implementation. The Kona display fragment `techpack/display/config/konadisp.conf` selects `CONFIG_DRM_MSM`, `CONFIG_DRM_MSM_SDE` and `CONFIG_DRM_MSM_DSI`; therefore DRM/SDE is the leading candidate, but the final merged `.config` and fbdev-emulation availability still need verification. The newer DSI parser reads Qualcomm panel command properties and supports dynamically generated DSC PPS. A same-device mainline reference documents a CSOT J2 MP panel (1080×2340, command mode, four DSI lanes, DSC 1.1, 540×12 slices), but that variant is not confirmed on the target handset. See [display driver port audit](docs/display-driver-port.md). Source inspection only: no kernel config merge, DTS integration, compilation, framebuffer, or display test has been completed.


- Exact AOSP `android-5.0.0_r1` framework startup was traced through `SystemServer` and `ActivityManagerService`. `SystemServer` waits for a default display before starting PackageManager; ActivityManager later resolves the HOME intent through PackageManager and launches the resolved activity. This confirms display initialization is an early hard blocker, while SystemUI startup is a separate post-`systemReady()` step with its own exception handling. Launcher2 remains included through `core.mk`. See [framework dependency audit](docs/minimal-first-boot-plan.md).

- Exact AOSP `android-5.0.0_r1` product inheritance was traced through `core_64_bit.mk` → `full_base.mk` → `generic_no_telephony.mk` → `core.mk` → `core_base.mk` → `core_minimal.mk` → `base.mk`. `core.mk` explicitly includes `Launcher2`; the 64/32-bit zygote configuration is correctly inherited before the core chain. `full_base.mk` and `generic_no_telephony.mk` also pull in many nonessential packages, but pruning them safely requires a dependency-closure audit. The current chain is retained rather than guessed at. See [minimal first-boot plan](docs/minimal-first-boot-plan.md).

- Exact AOSP `android-5.0.0_r1` host combo files were inspected: the build uses separate x86_64 and 32-bit x86 host compilation paths (`-m64` and `-m32`/SSE3), while ARM64 is a separate target cross-toolchain. This confirms that ARM64 Termux is not a native host for the unmodified build and that a candidate x86_64 host must support legacy 32-bit host binaries too. Generic ARM64 board settings such as `TARGET_NO_KERNEL`, emulator graphics/camera flags, and generic partition sizes must not be copied wholesale into the Mi 10 target. See [build environment audit](docs/build-environment.md).

- Exact AOSP `android-5.0.0_r1` `core/product.mk` and `core/product_config.mk` were inspected. The current `AndroidProducts.mk` path-only entry resolves to `aosp_umi`; `PRODUCT_NAME := aosp_umi` and `PRODUCT_BRAND := Xiaomi` satisfy the relevant product identity checks. This is source-level validation only; `lunch aosp_umi-eng` has not been executed. See [product configuration audit](docs/product-config-audit.md).
- Product inheritance audited against AOSP `android-5.0.0_r1`.
- `core_64_bit.mk` is inherited before `full_base.mk` so the generic core chain does not reset `ro.zygote` to `zygote32`.
- Removed the explicit `Launcher3` request; Lollipop 5.0's inherited `core.mk` already includes `Launcher2`.
- Confirmed the Mi 10 kernel's normal Binder UAPI is protocol v8, with v7 reserved for the legacy 32-bit-only mode. Exact tag header comparison remains open.
- This is a product-configuration correction only; no build or device boot has been tested.
- Added `device/xiaomi/umi/vendorsetup.sh` with the legacy `add_lunch_combo aosp_umi-eng` registration. Android 5.x `envsetup.sh` loads device `vendorsetup.sh` files; the file was committed and read back from GitHub. This makes the product selectable in the legacy lunch menu, but product parsing/build validation has not yet been run.
- Updated `BoardConfig.mk` to explicitly set generic CPU tuning for ARM64 and ARM secondary ABI, plus `TARGET_USES_64_BIT_BINDER := true`, matching the AOSP 5.0 generic ARM64 baseline. The exact AOSP tag's board file was inspected. This is a conservative configuration choice, not a Binder runtime compatibility result; no product parse or build has been run.

See `docs/product-config-audit.md` and `docs/binder-compatibility-audit.md`.

## Milestones

| Work area | Progress | State |
|---|---:|---|
| Private repository and project structure | 100% | Complete |
| Initial hardware/source inventory | 100% | Complete |
| Device tree and common board configuration review | 100% | Initial review complete; first Lollipop product scaffold committed |
| Kernel baseline and selected defconfig review | 80% | Source review underway |
| Android 5.0 build environment research | 100% | Requirements identified; environment not created |
| Kernel/userspace compatibility | 65% | Binder UAPI layout/ioctl comparisons passed for ARMv7/ARM64; final sync config and runtime Binder remain open |
| Graphics HAL compatibility | 65% | gralloc target ELF link smoke and libETC1/GLES target ELF link-shape checks passed for ARM64/ARMv7; full dependency closure and runtime integration remain |
| Boot image and partition compatibility | 30% | Current common build settings identified; exact stock image metadata still unknown |
| Graphics, camera, audio, radio and sensor HAL plan | 15% | Vendor manifest inventoried; Lollipop interface gaps mapped; binaries unverified |
| Reproducible generic AOSP 5.0 build | 0% | Not started; product/device skeleton now exists |
| Mi 10 boot prototype | 0% | Not started |
| Hardware validation | 0% | Not started |

- Follow-up display call-chain audit: the active top-level build descends into `techpack/`; the Kona display Makefile selects the DRM/SDE/DSI sources; `msm_fbdev.o` is conditional on `CONFIG_DRM_FBDEV_EMULATION`; and `msm_drv.c` calls `msm_fbdev_init()` after DRM registration when fbdev is enabled. The exact Kconfig default is `n`, and the target defconfig does not set the option, so the existing one-line patch is justified. This is source-level validation only; the patch is not applied to the external kernel tree and no merged config/build/boot has been tested.

- Panel DTS cross-check at kernel ref `f3d39dae3253e7f8bb623eb83a146088f3174148`: both Samsung `38_0c_0a` and CSOT `42_02_0b` J2 nodes are included in the Kona DTS. Their 1080x2340/60Hz base timing is similar, but reset sequences and DCS init streams differ. The generic primary `qcom,dsi-default-panel` still points to `dsi_sw43404_amoled_cmd`; the J2 nodes in `msm_notifier` do not select them. `dsi_display.c` can instead select a node by `msm_drm.dsi_display0=` when that boot parameter is supplied. The target handset's own stock DTB/DTBO or boot argument is still required to identify its panel. No overlay or DTB has been built.

## Latest confirmed findings


- **Verified ARM64 compile milestone (2026-12-04):** GitHub Actions run [#14](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47345297946) passed. It fetched the exact Android 5.0.0_r1 AArch64 GCC 4.9 prebuilt and matching Bionic headers, compiled `gralloc.cpp`, `fbdev_device.cpp`, and `fbdev_blit.cpp` into AArch64 ELF relocatable objects, and checked their ELF machine type with `readelf`. Host pixel tests and new gralloc-handle metadata/overflow tests also passed under ASan/UBSan; exact AOSP 5.0 header compilation and host stub-link passed again. This is the first verified target-architecture compile for this HAL, **not** a linked `gralloc.umi.so`: target libc/libcutils linking, Android.mk integration, packaging, EGL/GLES, HWC, and device validation are still outstanding. The first ARM64 attempts exposed GCC 4.9 warnings; both were fixed in source and the complete workflow then passed.

- A close precedent has been documented: Android 4.4.4 KitKat runs on the Pixel 2 XL's Android 11 kernel/vendor stack using an in-process loader for same-bitness vendor libraries plus a separate newer userspace chroot for 64-bit daemons. This is a design reference, not a proven Mi 10 solution; inspect Mi 10 vendor ELF bitness/imports before choosing a bridge. See [older Android on newer hardware](docs/older-android-on-newer-hardware.md).
- The modern SM8250 product packages QTI display allocator/composer services and mapper 3.0/4.0 implementations. These are not a drop-in replacement for the legacy graphics HAL expected by Android 5.0.
- Actual 32-bit and 64-bit Adreno EGL/GLES binaries from a public Android 10 Mi 10 vendor snapshot have now been statically parsed. Both bitness variants use DT_GNU_HASH without DT_HASH; the exact AOSP 5.0.0_r1 linker requires DT_HASH and rejects objects without it. The 64-bit EGL subdriver also directly depends on HIDL mapper 2.0/3.0 and libhidlbase. This confirms unmodified-blob blockers, not impossibility of a compatibility layer; runtime behavior remains untested and the vendor snapshot is not the candidate Global firmware. See [graphics compatibility audit](docs/graphics-compatibility.md) and [hardware HAL compatibility audit](docs/hardware-hal-compatibility.md).
- The current LineageOS SM8250 common board configuration sets a 4096-byte kernel page size, includes DTB in boot.img, and selects boot header v2 for non-Virtual-A/B or v3 for Virtual-A/B. These are modern build settings, not yet verified stock-firmware metadata. See [boot image compatibility audit](docs/boot-image-compatibility.md).
- Xiaomi's Mi 10 FAQ confirms Android 10 as the original software generation, and the firmware index lists early Android 10 Global packages from March/May/July 2020. AOSP specifies header v2 for Android 10 devices, so v2 is the leading expectation for the original stock boot image; the actual image bytes remain unparsed. Later firmware must be checked separately. See [boot image compatibility audit](docs/boot-image-compatibility.md).
- The device tree targets Xiaomi Mi 10 `umi` / Qualcomm SM8250 (`kona`).
- Initial Lollipop device-tree source files have now been added under `device/xiaomi/umi/`: `AndroidProducts.mk`, `aosp_umi.mk`, and a deliberately incomplete ARM64 `BoardConfig.mk`. The product inherits AOSP `core_64_bit.mk` before `full_base.mk`; Lollipop's inherited `core.mk` supplies `Launcher2`. The device tree is a source scaffold only, not a buildable or bootable target. No unverified boot, partition, kernel, or vendor settings were filled in.
- The inspected kernel source identifies Linux 4.19.312.
- The selected Qualcomm kernel defconfig enables Android Binder IPC, Ashmem, ION, KGSL and SELinux.
- The kernel UAPI reports Binder protocol v8 in normal ARM64 mode; protocol v7 is the legacy 32-bit-only mode. Upstream v8 support predates Android 5.0, so no protocol mismatch is currently confirmed. Exact Lollipop UAPI structure/ioctl comparison remains open. `CONFIG_COMPAT=y` does not select the legacy Binder protocol.
- `CONFIG_SYNC_FILE=y` is enabled by the Kona display config fragment and KGSL fence code uses it. `CONFIG_SW_SYNC` is separate, defaults off, and is not explicitly enabled in the inspected Kona fragment; verify the final merged config. See [Binder and sync audit](docs/binder-sync-compatibility.md).
- AOSP's archived build guidance for Android 5.x lists Ubuntu 12.04 and OpenJDK 7; AOSP also documents a Trusty Docker build environment for branches from Lollipop onward. A pinned container/VM is the preferred plan, but host architecture compatibility is not yet verified. See [build environment audit](docs/build-environment.md).
- The public Mi 10 vendor manifest lists camera.qcom/CHI, Kona audio HAL and QTI audio extensions, QTI sensors, QCRIL/QMI radio services, GNSS, Bluetooth and display HIDL services. These names show the scale of the later vendor stack, not Lollipop compatibility. See [hardware HAL compatibility audit](docs/hardware-hal-compatibility.md).
- A candidate original-generation Global firmware was identified: V12.0.1.0.QJBMIXM, Android 10, 2020-07-09. Its Fastboot archive is 4.5 GB; an index advertises an extracted boot.img, but the extraction endpoint could not be opened, so no image metadata has been verified. See [boot image compatibility audit](docs/boot-image-compatibility.md).
- AOSP libbinder explicitly closes /dev/binder when BINDER_VERSION differs from its compiled-in protocol constant. The current kernel UAPI selects protocol 8 for normal 64-bit Binder. Upstream protocol-8 support predates Android 5.0, but the exact `android-5.0.0_r1` header and structure layouts remain unverified. See [Binder/sync audit](docs/binder-sync-compatibility.md).
- AOSP's camera documentation confirms Android 5.0 introduced Camera API2 and Camera HAL3.2 while retaining Camera API1 and HAL1.0 compatibility. The Mi 10 camera binaries have not been ABI-inspected. The current QTI composer service is HIDL-era and cannot directly replace Lollipop's legacy HWC module.

## Current blockers / unknowns

1. Whether Lollipop userspace can use the Mi 10's newer kernel and Qualcomm graphics interfaces.
2. How to address the confirmed GNU-hash-only ELF format and HIDL mapper dependencies in the Android 10 Adreno userspace; no compatibility implementation exists yet.
3. Exact stock bootloader, boot image, DTB/DTBO, and partition expectations; candidate 2020 Global firmware identified but boot.img not retrieved.
4. Whether a generic AOSP 5.0 tree can be built reproducibly with an isolated modern build host.

## First-desktop objective

The primary acceptance criterion is now explicit: **reach the Android 5.0 Launcher/home screen on the Mi 10 display**. A kernel boot, boot animation, or ADB shell alone does not count. The first prototype intentionally defers camera, cellular radio/IMS, fingerprint, GNSS, Bluetooth, advanced sensors, Vulkan, and production power management.

The staged bring-up plan is documented in [minimal first-boot plan](docs/minimal-first-boot-plan.md). The display strategy prioritizes a basic working presentation path; GPU acceleration is not required for the first visible desktop, but a usable buffer allocator and panel-presentation path still are.

## Next actions

1. Compile the exact AOSP 5.0 libui source set for ARMv7/ARM64, then build its real target dependency closure (libcutils, libhardware, libsync, libutils, liblog and Bionic); do not substitute host stubs or unresolved-symbol link-shapes for target runtime validation.
2. Close libETC1 against the matching Bionic runtime, then resolve the selected libGLES_android imports against real AOSP 5.0 target libraries before attempting loader/SurfaceFlinger integration.
3. Retrieve and parse the extracted stock boot.img from V12.0.1.0.QJBMIXM; do not download the full 4.5 GB archive unless the extracted image route proves unusable.
4. Turn the initial `device/xiaomi/umi` scaffold into a valid Lollipop target using verified board facts; establish that the generic ARM64 product and inherited Launcher2 build correctly.
5. Obtain and compare exact Android 5.0 Binder UAPI headers and ProcessState.cpp against the SM8250 kernel interface; resolve protocol/layout compatibility consistently.
6. Verify the final merged kernel config for Binder, Ashmem, ION, sync_file, SW_SYNC, and required device nodes.
7. Establish an isolated, reproducible AOSP 5.0 build environment and produce a generic baseline.
7. Build the minimum framework chain through servicemanager, SurfaceFlinger, Zygote, system_server, ActivityManager, and Launcher.
8. Only after the image and ramdisk are reviewed, consider a temporary-boot test. No partition writes.

## Non-flashing test requirement

The first device-side prototype must be launched with the bootloader's temporary boot path:

```sh
fastboot boot boot.img
```

Do not use `fastboot flash`, `fastboot update`, partition-writing scripts, or an installer for the first test. The initial prototype should be a diagnostic boot image with a minimal ramdisk. Its first goal is to confirm that the bootloader accepts the image and that the kernel starts far enough to provide useful diagnostics.

Important limitation: `fastboot boot` avoids writing the supplied boot image to a boot partition, but it does not automatically make the rest of the operating system temporary. A running userspace can still write to data or other mounted partitions. Therefore, before any device test, the image must be reviewed for fstab behavior and startup scripts, and the first test should avoid mounting user-data and other device partitions read-write wherever feasible.

A later Lollipop userspace test still needs a compatible way to provide system files and vendor components. A successful temporary kernel/ramdisk boot is only an early checkpoint, not proof that Android 5.0 is running.

**User-facing test gate:** notify the user only when there is an actual testable image, its exact purpose and limitations are documented, and the command is verified for the Mi 10 bootloader workflow. Until then, no phone-side action is required.

No image has been built, no temporary boot has been attempted, and no partition has been modified.

- A new same-device reference was audited: the public colorgarden/umi-mainline project documents a working Mi 10 mainline Linux display path (simpledrm/fbcon for the bootloader framebuffer, plus a separate DRM/MSM DPU + DSI + DSC panel path). This improves confidence in kernel/panel feasibility, but it does not supply Android 5.0 gralloc/HWC or BufferQueue compatibility. A possible CPU/framebuffer-only Lollipop first-desktop path is now documented as a hypothesis requiring exact AOSP 5.0 source validation. No adapter, build, image, or device test exists yet. See docs/graphics-compatibility.md.

## Implementation work started (2026-12-04)

- Audited the Kona DRM fbdev boundary against the exact 4.19 source: `CONFIG_ARCH_KONA=y` causes `techpack/display/Makefile` to include the Kona display config/header; `msm_fbdev.c` exists but is built only when `CONFIG_DRM_FBDEV_EMULATION` is enabled. Its Kconfig option defaults to `n` and selects the required DRM KMS/fbdev helpers. Added a proposed one-line defconfig patch at `patches/kernel/0001-enable-drm-fbdev-emulation.patch` and documented the verification gate in `docs/display-driver-port.md`. The patch has not been applied to the external kernel tree; no `.config`, kernel build, framebuffer or device test exists. Driver adaptation remains 0% until the config is applied and verified.

- Added a read-only fbdev probe at `hardware/xiaomi/umi/tools/fbdev_probe.cpp` and an Android 5.0 `Android.mk` build rule. It only opens `/dev/graphics/fb0` or `/dev/fb0` read-only and queries framebuffer geometry, stride, memory size and pixel bitfields. It has not been compiled or run on the phone.
- Added the legacy framebuffer/gralloc implementation contract in `hardware/xiaomi/umi/README.md`. A CPU-backed gralloc/fbdev prototype has since been implemented and cross-compiled to ARM64 objects; it is not packaged. A compatible HWC/EGL/GLES path remains unimplemented.
- Added an experimental Ubuntu 14.04 / OpenJDK 7 container baseline and a host prerequisite checker under `build/legacy/`. The Docker image has not been built; the AOSP tag has not been compiled. The checker should be invoked with `sh build/legacy/check-host.sh` because GitHub's file API does not set executable mode.
- Added `docs/graphics-hal-dependency-map.md` from the exact Android 5.0 libhardware headers. It distinguishes gralloc allocation from framebuffer posting and records the remaining EGL/GLES/HWC/BufferQueue work.
- No AOSP image exists; no phone test has been performed; no partition has been modified.
- Implemented a standalone CPU framebuffer pixel-conversion helper in `hardware/xiaomi/umi/legacy_fbdev/`. It converts RGBA8888 to 16/32-bit fbdev channel layouts and rejects invalid geometry/bitfields. Host tests passed under AddressSanitizer and UndefinedBehaviorSanitizer. It is not yet integrated with gralloc or the fbdev HAL.

- Added `gralloc.umi` CPU ashmem allocator source with native-handle validation, RGBA8888/RGB565 allocation, process mapping, and lock lifetime tracking. Its three translation units now cross-compile to AArch64 objects with the exact AOSP 5.0 toolchain; target shared-library linking, packaging, and device testing remain incomplete.


- External same-device panel research was expanded: colorgarden/umi-mainline documents a tested CSOT j2_mp_42_02_0b Mi 10 and identifies its panel through the device's own msm_drm.dsi_display0 command line; misaka-link/umi-linux separately warns that Samsung-panel Mi 10 units require a different DTS. These are reference-device findings only. Our target's panel remains unidentified until its own live/stock FDT is available. No panel override or target DTB has been generated.
- Exact AOSP android-5.0.0_r1 framebuffer/gralloc/hardware headers were inspected. Added `fbdev_device.cpp` and connected `fb0` dispatch in `gralloc.cpp`. The prototype reads framebuffer metadata without changing mode, validates geometry/bitfields/memory bounds, maps the framebuffer, and synchronously posts matching RGBA8888 or RGB565 `GRALLOC_USAGE_HW_FB` buffers. RGBA blit and RGB565 row-copy tests pass under ASan/UBSan. CI compiles all three HAL translation units to PIC host objects with `-Wall -Wextra -Werror` against exact Android 5.0.0_r1 headers, then links a host shared object using test stubs for libcutils. This is not an Android ARM64 build and does not validate real libcutils behavior. The module is not in `PRODUCT_PACKAGES`; no SurfaceFlinger integration or device test has been performed. See `hardware/xiaomi/umi/README.md`.


- **Gralloc capability correction (2026-12-04):** the ashmem-backed prototype now rejects `GRALLOC_USAGE_HW_TEXTURE`, `GRALLOC_USAGE_HW_RENDER`, and `GRALLOC_USAGE_HW_COMPOSER` rather than claiming unsupported GPU/HWC capabilities. It accepts software read/write and `GRALLOC_USAGE_HW_FB` for synchronous CPU copy to fbdev. Added unit assertions for allocation/lock usage combinations. Commits: `8aa83909733d35025a1198b2641de6e4bc5e7328`, `908b72a48a5e6e5022e52823cc271be3164038dc`, `cbe43d27d2d140712c83ec80997da6c25aa7e383`. The updated workflow [#22](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47346380202) completed successfully, including ASan/UBSan tests, AArch64 cross-compilation, and exact Android 5.0 header compilation. This validates compilation and unit assertions only, not runtime GPU or SurfaceFlinger behavior. This is a conservative capability declaration, not proof that SurfaceFlinger/EGL requests compatible usage.


## 2026-12-04: exact Lollipop software-display findings

- CI #25 passed and audited exact `android-5.0.0_r1` HWC1, RenderEngine, EGL loader and software-renderer sources.
- CI #26 passed and confirmed the HWC1 no-HWC path requires a successfully opened framebuffer HAL. The project's fbdev HAL is therefore a candidate for the display endpoint, but this alone does not provide the GLES renderer.
- The AOSP software renderer is built as `libGLES_android` from `opengl/libagl`; the module includes its own `egl.cpp` and software rasterizer sources. SurfaceFlinger can select GLES 1.x RenderEngine implementations when the EGL driver reports GLES 1.0/1.1. This is now the primary software-rendering path to investigate, not an assumed working solution.
- The Lollipop EGL loader's hard-coded software-renderer fallback is emulator-specific. On a physical phone it searches normal vendor/system EGL driver names and excludes `libGLES_android.so` from wildcard discovery. A device-scoped selection mechanism or another proven loader configuration is required.
- The existing CPU gralloc/fbdev implementation is still incomplete: the exact libagl native-buffer usage, locking and format contract must be checked before changing accepted usage flags. No unsupported GPU/HWC capability will be advertised.
- CI #26/#27 are source audits and HAL checks only. No target shared library, full Android build, boot image or device boot exists. Overall engineering progress is 28%.
- Detailed findings: [Lollipop software display audit](docs/lollipop-software-display-audit.md).

- **Software renderer selection patch validated (2026-12-04):** added `patches/frameworks-native/0001-umi-select-libagl-software-renderer.patch`. It opts into the stock Lollipop `libGLES_android.so` software renderer through `ro.umi.software_renderer=1`, while leaving all other devices unchanged by default. CI [#30](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47348147511) and [#31](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47348189893) both passed the exact-tag patch-application check, framebuffer/gralloc tests, Android 5.0 header checks, and ARM64 object compilation. The product property is now configured; runtime renderer selection and libagl buffer compatibility remain unproven.

- **libagl/gralloc contract test passed (2026-12-04):** exact Lollipop `libagl` window surfaces allocate with `SW_READ_OFTEN | SW_WRITE_OFTEN`, lock with the same combined flags, and use SW-read-only for preserved-buffer copies. Added a regression test for that exact combination. CI [#32](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47348662456) and [#33](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47348691830) passed. This proves only the EGL window-buffer contract. SurfaceFlinger still requests `HW_COMPOSER`, and app producers may request GPU usages that our CPU allocator intentionally rejects. GLES 1.x / HWUI software compatibility remains to be checked. Overall engineering progress is 28%.


## 2026-12-04 software display integration update

- Added exact Lollipop EGL/native-buffer findings: libagl supports EGL native-buffer images and software-read texture import; SurfaceFlinger can select GLES10RenderEngine for the GLES 1.0 version string.
- Added three exact-tag frameworks/native patches: opt-in EGL loader, omit HWC usage on software layers, and use CPU read/write flags for the framebuffer target while preserving HW_FB.
- Added Launcher2 manifest patch to disable HWUI/GLES2 for the first software-rendered boot.
- Added regression test for `HW_FB | SW_READ_OFTEN | SW_WRITE_OFTEN` allocation and lock compatibility.
- CI [#48](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47350972749) passed all patch application checks, existing host/sanitizer tests, exact Android 5.0 HAL header checks, and ARM64 HAL object compilation.
- Explicit `PRODUCT_PACKAGES += Launcher2` was added to `aosp_umi.mk`; CI validation of the product inclusion and SystemUI software-rendering path is still running.
- No target shared libraries, complete AOSP image, boot image, or device boot have been produced. Overall engineering progress is now **25%**; first boot remains 0%.


- **Launcher2 product inclusion verified:** exact AOSP Android 5.0.0_r1 module name is `Launcher2`; `aosp_umi.mk` now explicitly includes it. CI #49 passed.
- **SystemUI HWUI disabled for first boot:** added `patches/frameworks-base/0001-disable-systemui-hwui-for-software-first-boot.patch`, changing the application and two activity declarations to software rendering. CI [#51](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47351740819) passed patch application, sanitizer tests, Android 5.0 HAL header checks, and ARM64 HAL object compilation.
- Remaining SystemUI issue: `ImageWallpaper.java` creates a GLES 2.0 context directly, independent of manifest HWUI. CI #52 is auditing whether it is the default wallpaper component. Overall engineering progress is **26%**; first boot remains 0%.


- **Default wallpaper GLES2 dependency isolated:** Android 5.0 defaults to SystemUI `ImageWallpaper`, which requests an ES2 context directly. Added a Canvas-only `SoftwareWallpaper` service and changed the default wallpaper component to it. CI [#55](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47352374872) passed patch application and verified the default component and CPU Canvas implementation.
- Next gate: produce target-architecture shared libraries and verify their dependencies, then test the display stack. The product wiring is present, but no linked target library or first boot exists.


- **Product now wired to the software display stack:** `PRODUCT_PACKAGES += Launcher2 gralloc.umi libGLES_android`; properties `ro.umi.software_renderer=1` and `ro.hardware.gralloc=umi` are set.
- Exact AOSP 5.0 confirms `surfaceflinger` is `LOCAL_32_BIT_ONLY := true`; `libGLES_android` installs under the EGL relative path, so the first-boot compositor uses `/system/lib/egl/libGLES_android.so`. Android 5.0 HAL loader checks `ro.hardware.gralloc` for the gralloc module.
- CI [#58](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47353039164) passed. Added a 32-bit ARMv7 cross-compile job in addition to ARM64; its result is pending. Overall engineering progress remains **27%** until that runtime ABI check passes.


- **32-bit runtime ABI source compile passed:** GCC 4.8 ARMv7 produced ELF32 ARM EABI5 objects for `gralloc.cpp`, `fbdev_device.cpp`, and `fbdev_blit.cpp`; AArch64 object compilation also passed. CI [#61](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47353825741) passed end-to-end.
- Boundary remains: no ARM-linked `gralloc.umi.so` or `libGLES_android.so`; host x86-64 test shared library is not a device artifact. Overall engineering progress is **28%**; first boot remains 0%.


## Latest CI checkpoint (2026-12-04)

- CI #70 completed with failure only in the ARMv7 `libGLES_android` compile-check setup: the script explicitly tested a GCC C++ header path that is not present in the pinned Android 5.0 toolchain checkout. The framebuffer sanitizer tests, exact AOSP patch checks, SurfaceFlinger source audit, geometry/handle tests, and ARM64 plus ARMv7 HAL object compilation all passed.
- Commit `687e9d71ca5d334ed9b0ffc1e12f2ccb5d7dd640` removes the invalid hard-coded C++ header checks and `-nostdinc`, allowing GCC to use its own discovered C++ standard-library include paths.
- CI #71 completed with failure at the first libagl C++ source: the GCC prebuilt intentionally has no full libstdc++ headers, and the platform supplies the minimal `<new>` header from `bionic/libstdc++/include`. The preceding framebuffer tests, source audits and ARM64/ARMv7 HAL object builds passed.
- Commit `f0d2c21b59355205627a73382335ec92d19010a5` adds the exact Android 5.0 Bionic C++ header directory and asserts that `<new>` exists before compiling libagl.
- CI #77 confirmed the corrected ARMv7 compiler setup reaches real compilation: `egl.cpp`, `state.cpp`, `texture.cpp`, `Tokenizer.cpp`, `TokenManager.cpp`, `TextureObjectManager.cpp` and `BufferObjectManager.cpp` produced ARM ELF objects. It then exposed a test-harness mistake: Android's `.cpp.arm` source suffix maps to the underlying `.cpp` file with ARM instruction mode, rather than a literal filename.
- Commit `3cf2d11b49189226fea8900bf2b436701d3a0232` corrects that mapping and applies `-marm` to those ARM-mode sources. It also adds a separate ARM64 libagl compile gate.
- The Kona kernel audit confirmed `DRM_FBDEV_EMULATION` defaults to `n`; the Kona fragment does not enable it, while the MSM Makefile and driver init compile/register fbdev only when the option is enabled. The existing kernel patch now adds the option to both `kona-perf_defconfig` and `kona_defconfig`.
- CI #82 passed the exact patch-application check for `kona-perf_defconfig` and the preceding sanitizer/source-audit/HAL object steps, then stopped at the libagl check because the test list incorrectly named a non-existent `copybit.cpp`.
- CI #83 passed the kernel patch audit against both `kona-perf_defconfig` and `kona_defconfig`, plus the sanitizer, source-audit and HAL object stages. It later hit the same incorrect `copybit.cpp` entry.
- Commit `19ae6e442dfca65e1e6dd9fab6905f623eefdc38` removes that non-existent source and an unused compile define, bringing the libagl source list back in line with the exact Android 5.0 `Android.mk`. CI #84 is running this corrected check.
- No `libGLES_android.so`, target `gralloc.umi.so`, complete system image, boot image or device boot has been produced. Overall engineering progress remains **28%**; first boot remains 0%.

## Emergency work session checkpoint (2026-12-04)

- CI run [#84](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47358519539) completed successfully. It passed framebuffer/gralloc sanitizer tests, exact Android 5.0 patch/source audits, ARM64 and ARMv7 HAL object cross-compilation, and the listed libagl source/assembly compilation checks for ARMv7 and ARM64. This is source/object compilation, not a linked `libGLES_android.so` or `gralloc.umi.so`.
- Added `hardware/xiaomi/umi/legacy_fbdev/fbdev_smoke.cpp`, an explicitly invoked target diagnostic that resolves `gralloc`, opens `gpu0` and `fb0`, allocates a CPU framebuffer buffer, draws eight color bars, and posts it through the framebuffer HAL. It is included as `umi-fbdev-smoke` in `PRODUCT_PACKAGES`; it is not an init service and does not run automatically.
- Added the smoke client's Android 5.0 `Android.mk` target and ARMv7/ARM64 cross-compile CI gate. The first compile attempt exposed include-order and legacy GCC literal-suffix issues; the source and flags were corrected. The latest workflow reruns are still pending; do not mark the smoke client cross-compile as passed until the run completes.
- Retrieved the exact AOSP `android-5.0.0_r1` Bionic Binder header and compared it with the Mi 10 kernel header pinned at `f3d39dae3253e7f8bb623eb83a146088f3174148`. Both select Binder protocol v8 in the normal 64-bit mode, and the common Lollipop transaction structures/ioctl payload layouts align. Added `hardware/xiaomi/umi/tests/binder_abi_probe.cpp` plus ARMv7/ARM64 CI checks for structure sizes, offsets, protocol and ioctl command values. The automated comparison is pending; runtime `/dev/binder` validation remains outstanding.
- The exact stock Mi 10 Android 10 boot image is still unavailable to this workspace. The firmware index exposes an extracted `boot.img` link, but it leads to a verification endpoint that the available retrieval environment cannot access. The 4.5 GB Fastboot archive has not been downloaded.
- No complete AOSP 5.0 build, target-linked Android HAL libraries, kernel image, system image, boot image, or device boot has been produced. No device partition has been modified.

Current overall estimate remains **28%**. The first-device boot milestone remains **0%**. Do not increase either figure until the new target-side compile checks pass and a reproducible build artifact exists.

## CI checkpoint #94 (2026-12-04)

- GitHub Actions run [#94](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47394383009) completed successfully.
- Verified in that run: framebuffer/gralloc sanitizer tests; exact Android 5.0 header checks; software-renderer patch application; SurfaceFlinger buffer-usage audit; ARM64 and ARMv7 HAL object compilation; ARMv7 and ARM64 `libGLES_android` source compilation; exact Lollipop-versus-SM8250 Binder UAPI layout comparison; and ARMv7/ARM64 compilation of the explicit framebuffer smoke client.
- This closes the compile-check gaps recorded under the emergency work-session checkpoint. It does **not** mean the smoke client has run on the phone, that target shared libraries have been linked, or that a full AOSP system/boot image exists.
- The next engineering gate is to produce and validate target-linked `gralloc.umi.so` and `libGLES_android.so`, then build the minimal system image. The exact stock Global Android 10 `boot.img` is still missing, so boot-image packing and device boot remain blocked.
- No phone test was performed and no device partition was modified. Overall engineering progress remains **28%**; first-device boot remains **0%**.


## CI checkpoint #104–#107 (2026-12-05)

- CI #104 passed. It validated the framebuffer/gralloc sanitizer tests, exact Android 5.0 header path, software-renderer patch application, SurfaceFlinger buffer audit, ARM64/ARMv7 HAL object compilation, and the focused Android 5.0 libcutils subset link used by gralloc.
- CI #105 failed at the newly added libGLES_android target ELF link gate because the test incorrectly required an EGL loader symbol from the wrong library boundary.
- CI #106 compiled the complete listed libagl source set for ARMv7 and ARM64, and linked both target ELF shared objects. Its verification then failed because it looked for glGetString/glClear in libGLES_android; GLES dispatch is provided through the EGL/GLES wrapper boundary, while libGLES_android is the software EGL driver.
- Commit 71812b5 corrected the test to check the software EGL driver's eglGetDisplay, eglGetProcAddress, and eglInitialize entry points. CI #107 compiled the GLES source set for both ABIs and linked the ELF files, but failed because those functions were absent from the dynamic symbol table. This is a real unresolved driver-ABI issue, not a successful link.
- Commit 2354b90 added symbol-table diagnostics. CI #108 confirmed the three EGL functions exist in the full ELF symbol table as local (`t`) symbols, but are absent from `.dynsym`: `egl.cpp` was compiled under `-fvisibility=hidden`. This identifies the cause as symbol visibility, not missing EGL implementation.
- Commit a6b7ab4 compiles only `egl.cpp` with default visibility and applies a linker version script exporting `egl*` while keeping other symbols local. CI #109 is queued to verify this narrower ABI fix.
- The gralloc link result is still a focused link smoke: exact Android 5.0 Ashmem and Native Handle sources are linked into a minimal libcutils subset, and gralloc links against it. It is not the full libcutils library or a complete AOSP dependency link.
- No complete AOSP build, system image, boot image, or device boot exists. No phone-side action or partition write has been performed. Overall engineering progress remains 28%; first desktop remains 0%.

## Stock boot image retrieval follow-up (2026-12-05)

- The FindMyROM Mi 10 Global firmware index now independently confirms that the exact Global V12.0.1.0.QJBMIXM Android 10 release has a `boot.img` extraction entry, marked "Extracted on demand"; its page-2 entry identifies the 2020-07-09 Fastboot ROM and the matching partition-image download link.
- The partition link resolves to a verification endpoint rather than a directly retrievable image in the current research environment. The actual `boot.img` bytes, header, page size, DTB placement and ramdisk are therefore still unverified. Do not treat the listing as possession of the image.
- The 4.5 GB Fastboot archive remains intentionally undownloaded. Continue preferring a direct extracted-image route.


## Framebuffer HAL object-lifetime correction (2026-12-05)

- Review against the Android framebuffer HAL ABI found that `framebuffer_device_t` exposes its geometry/format/timing fields as `const`. The previous implementation wrote those fields through `const_cast`, which is undefined behavior for an object whose members are actually const.
- Reworked construction so the const fields are initialized in the aggregate's placement-new initializer. The enclosing `FbdevContext` now has a valid C++ allocation/deallocation lifetime (`new (std::nothrow)` / `delete`) instead of being allocated with `calloc` and freed as raw storage.
- The change is committed as [`a5309a6`](https://github.com/IpadMolodec/lollipop-umi/commit/a5309a63975280a456c679f6f6de69aaa8855741). GitHub Actions run [#95](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47418439828) stopped before compiling the HAL because the standalone cross-compile command omitted Android's C++ standard-library include directory. This was a CI harness configuration error, not a source diagnostic. The workflow now includes the exact AOSP 5.0 libstdc++ headers for both target ABIs; the new run must pass before this change is considered compile-verified.
- This is a source correctness fix, not evidence that the framebuffer path works on the Mi 10. The real panel format, fbdev-emulation behavior, and runtime posting path remain untested on hardware.


## CI checkpoint #109 (2026-12-05)

- GitHub Actions run [#109](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47506494960) completed successfully on commit `a6b7ab4278a12a3a6fe2fb6b88337a59ba33b064`.
- Both ARMv7 and ARM64 `libGLES_android.so` source sets compiled and passed target ELF link-shape checks. The dynamic symbol table contains the required `eglGetDisplay`, `eglGetProcAddress`, and `eglInitialize` exports after compiling `egl.cpp` with default visibility and applying the narrow EGL export map.
- This closes the previous EGL dynamic-symbol visibility gate for both ABIs. The produced libraries are still `-nostdlib` link-shape artifacts with platform imports intentionally unresolved; they are not complete Android shared libraries and are not yet integrated with the Android 5.0 EGL loader.
- The artifact's unresolved-import audit identifies the next dependency closure: libpixelflinger symbols (`ggl*`), Android VectorImpl/SortedVectorImpl and Fence APIs, libETC1, `hw_get_module`, Android logging/atomics, Bionic libc/libm and pthread, and the target C++ runtime. ARMv7 and ARM64 import lists differ slightly due to ABI and math-runtime symbols.
- CI #109 also passed ARMv7/ARM64 HAL compilation, the focused Android 5.0 libcutils subset link used by gralloc, Binder UAPI layout comparison, framebuffer smoke-client cross-compilation, and the host HAL compile check.
- Artifacts: `gralloc-umi-target-elf-link-smoke` and `libgles-android-target-elf-link-smoke`. These are temporary CI artifacts, not boot images.
- No complete AOSP build, system image, boot image, or device boot exists. No phone-side action or partition write has been performed. Overall engineering progress remains 28%; first desktop remains 0%.


## CI consolidation and GLES source-set correction (2026-12-05)

- CI #110 (run 47506676023) and #111 (run 47506686750) both stopped in the ARMv7 GLES compile step because the workflow assumed `copybit.cpp` existed under the checked-out `frameworks/native/opengl/libagl` tree; the pinned checkout did not contain that path. This was a workflow source-path error, not a compiler diagnostic in the existing libagl sources.
- Removed the unsupported copybit source/macro addition from the standalone GLES smoke. The smoke is explicitly limited to the source files present in the pinned frameworks/native checkout; it must not be described as the complete default Android 5.0 libGLES_android configuration. The AOSP Android.mk's optional Copybit path remains an integration item to resolve against the exact source tree.
- The correction is committed as `bfc3c056b750c8826e5e4101447a1b0596a2d741`. CI #112 (run 47506839732) was queued at the time of this update.
- Consolidation policy: use the existing single workflow as the main validation gate; do not add one-off workflows for individual symbols or repeat checks unless a real regression requires them. No overall progress increase is justified by this harness correction.


## GLES dependency closure from CI #112 artifacts (2026-12-05)

CI #112 completed successfully on both ARMv7 and ARM64. Its artifacts were downloaded and their dynamic undefined-symbol tables inspected directly. The remaining imports are now grouped by their Android 5.0 provider libraries:

- `libpixelflinger`: `ggl*`, `gglGetPixelFormatTable`, `gglInit`, `gglUninit`, and the `android::ggl_*context` entry points.
- `libutils`: `VectorImpl` and `SortedVectorImpl`.
- `libui`: `android::Fence` constructor, destructor, and wait.
- `libETC1`: `etc1_decode_image`, `etc1_get_encoded_data_size`.
- `libhardware`: `hw_get_module`.
- `liblog`: `__android_log_assert`, `__android_log_print`.
- `libcutils`: `android_atomic_inc`, `android_atomic_dec`.
- Bionic libc/libm/pthread: allocation, memory/string, math, and pthread symbols.
- Android C++ runtime/compiler support: allocation operators, `__cxa_pure_virtual`, and ARMv7 division helper.

The two ABI import lists are not identical: ARM64 has `ceilf`, `floorf`, and additional libm imports; ARMv7 has `__aeabi_idiv`. This is a dependency inventory, not evidence that these libraries have already been built or linked.

CI #112 also confirms the HAL/gralloc checks and the GLES compile plus ELF link-shape checks pass for both ABIs. The next engineering milestone is to build/link the actual AOSP dependency libraries and replace the `-nostdlib` smoke link with a real shared-library link. Overall progress remains 28%; no boot image or device boot exists.

## CI audit consolidation

- Commit `ee52e3c766f03b7c357d18b3fe11b25d43fd9901` reduces the Lollipop display integration audit from 190 lines to 56 by removing repeated source dumps and duplicate inventory scans while retaining source-patch application and product integration assertions.
- Commit `ea4fa809a2aec04459b0f307d2b01f1991649783` corrects the audit's Make variable matcher to accept the exact AOSP `LOCAL_MODULE:=` spelling.
- CI #113 and #114 are the validation runs for this cleanup; their final conclusions are pending at the time of this note.

## CI checkpoint #114 (2026-12-05)

- GitHub Actions run [#114](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47507051137) completed successfully. The corrected exact-Lollipop display integration audit passed, including the product/software-renderer wiring and the ARM32-only SurfaceFlinger check.
- The same run passed framebuffer geometry and gralloc-handle sanitizer tests; ARM64 and ARMv7 HAL object compilation; the focused Android 5.0 libcutils subset build and gralloc ELF link; ARMv7 and ARM64 libGLES_android source compilation and ELF link-shape/export checks; Binder UAPI comparison; and framebuffer smoke-client cross-compilation.
- The successful GLES artifacts remain `-nostdlib` link-shape outputs with unresolved Android platform imports. They are not complete shared libraries. The limited source list also still needs reconciliation with the exact AOSP Android.mk Copybit configuration.
- The next substantive gate is to build real Android 5.0 dependency libraries for the GLES import closure (starting with libpixelflinger, libutils, libui, libETC1, libhardware, liblog and the remaining libcutils symbols), then replace the unresolved-import smoke link with a genuine target shared-library link. Do not add duplicate audit-only CI runs or claim progress from the #114 success alone.
- No complete AOSP build, system image, boot image, or device boot exists. No phone-side action or partition write has been performed. Overall engineering progress remains 28%; first desktop remains 0%.

## GLES dependency build planning (2026-12-05)

- Read the Android 5.0.0_r1-tagged AOSP `system/core` module makefiles from the public AOSP mirror to map transitive dependencies before attempting a target link. This is source inspection, not a build.
- The exact `libpixelflinger` makefile selects ARM64-specific assembler sources and links `libcutils` and `liblog`; in a non-`BUILD_TINY_ANDROID` build it additionally enables `libhardware_legacy` and `WITH_LIB_HARDWARE`. A tiny-build-only shortcut would therefore not represent the normal product configuration.
- The exact `libutils` target is not a two-library leaf: it whole-archives its static implementation and declares `libbacktrace`, `libcutils`, `libdl`, and `liblog`, while also importing the platform STLPort build configuration. `libbacktrace` itself pulls in further unwind/demangle dependencies.
- The exact `libsync` target depends on `liblog`; the exact `libhardware` target depends on `libcutils`, `liblog`, and `libdl`. The current libGLES import closure therefore cannot be honestly closed by compiling only the seven direct libraries as isolated one-off DSOs.
- The next build must use the Android 5.0 target module rules or faithfully reproduce their full source/flag/static/shared dependency closure. Do not hand-write dummy providers, omit transitive dependencies silently, or use unresolved-symbol linking and call it complete. The framework/native-side `libui` and `libETC1` module rules still need exact-tag verification alongside the platform build environment.
- No code or target artifact was changed by this source inspection. Overall engineering progress remains 28%; first desktop remains 0%.

## GLES dependency closure follow-up (2026-12-05)

- Added `docs/gles-dependency-closure.md` (commit `ed19af4e480474d71e09d7850885b4aab3ce378e`) to preserve the dependency graph and source provenance.
- Confirmed in period-correct `frameworks/native` makefiles (LineageOS `cm-12.0`, not yet exact AOSP r1) that `libui` depends on `libcutils`, `libhardware`, `libsync`, `libutils`, and `liblog`; `libETC1` is a target shared module from `opengl/libs/ETC1/etc1.cpp` with no additional Android shared-library dependency declared.
- The AOSP `system/core` Android 5.0.0_r1 makefiles confirm that normal non-tiny `libpixelflinger` also enables `libhardware_legacy`; `libutils` brings in `libbacktrace`, and `libbacktrace` further depends on unwind and demangler modules. This makes a manually shortened seven-library link invalid as a representation of the normal product build.
- Important provenance limit: the public GitHub AOSP mirror endpoint for `platform/frameworks/native` was unavailable. The framework/native details are therefore marked as a CM12-era reference pending comparison against the exact AOSP checkout used in CI. No code build was attempted from this provisional source.
- No new library or boot artifact was produced. Overall engineering progress remains 28%; first boot remains 0%.

## Exact AOSP r1 dependency audit completed (2026-12-05)

- CI #116 completed successfully on commit `45da962d931d241efe30cb8a0aacc338830d6dc0`.
- The exact `frameworks/native` checkout commit is `9094ee238458bf1e8a9e8335fd824acc4963d7f4`.
- `libui` is declared with shared dependencies `libcutils`, `libhardware`, `libsync`, `libutils`, and `liblog`.
- `libETC1` is a device shared library built from `ETC1/etc1.cpp`; the module block declares no additional Android shared-library dependencies.
- Artifact `aosp-r1-gles-module-audit` (ID `15927388657`) was downloaded and its four files inspected. These are exact source-level facts, not compiled library artifacts.
- This supersedes the earlier CM12-era provisional mapping for `libui` and `libETC1`. Overall engineering remains 28%; first boot remains 0%.


## CI checkpoint #116 (2026-12-05)

- GitHub Actions run [#116](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47508069767) completed successfully. The exact AOSP r1 `libui` and `libETC1` module audit ran and its artifact was downloaded and inspected.
- The same workflow passed ARMv7 and ARM64 `libGLES_android` compilation and `-nostdlib` ELF link-shape checks, ARM64/ARMv7 HAL object compilation, the focused `libcutils` subset plus gralloc link, Binder UAPI comparison, and framebuffer smoke-client cross-compilation.
- The GLES ELF outputs remain smoke artifacts with unresolved platform imports. This is not a complete shared-library link, AOSP build, `boot.img`, or device boot.
- Next substantive milestone: establish a real Android 5.0 target runtime/toolchain build path and build `libETC1.so` for ARM64 and ARMv7 as the first genuine leaf DSO; then work through `libui`'s exact dependency closure. Do not count the source audit as a library build.
- Overall engineering progress remains 28%; first boot remains 0%.


## CI checkpoint #139 (2026-12-05)

- GitHub Actions run [#139](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47512309121) completed successfully on commit 16fde63d6cb5d570a222497d7ede65349d427a9b. Explicit ARMv7/ARM64 target flags fixed the libcutils build; both target libcutils subsets linked, and the gralloc.umi.so link completed for both ABIs.
- The same run produced target libETC1.so ELF artifacts for ARMv7 and ARM64, compiled the exact AOSP r1 libui sources for both ABIs, and produced Android 5.0 libutils vector-provider and liblog write-provider objects for both ABIs.
- libGLES_android compiled for both ABIs and its existing ELF link-shape smoke completed. AOSP libpixelflinger sources were cross-compiled and combined with pixelflinger software-renderer objects for both target ABIs. These are build artifacts and object/link-shape milestones, not proof of a complete platform shared-library dependency closure.
- The framebuffer/gralloc sanitizer checks, Binder UAPI comparison, HAL cross-compilation, and framebuffer smoke-client cross-compilation also passed.
- Artifact set for this run includes libetc1-target-elf-smoke, libui-aosp-r1-target-objects, libutils-aosp-r1-vector-provider-objects, liblog-aosp-r1-write-provider-objects, libgles-android-target-elf-link-smoke, libpixelflinger-aosp-r1-target-objects, lollipop-umi-combined-software-graphics, and gralloc-umi-target-elf-link-smoke.
- Still outstanding: a complete AOSP 5.0 build environment, full target dependency DSOs with resolved imports, kernel/device integration, boot image generation, and first fastboot boot. No boot image or device boot exists; no partition write has been performed. Overall progress remains 28%; first desktop remains 0%.


## libui provider build checkpoint (2026-12-05)

- The expanded CI run on commit `6dc995e265d57bd562add080e321a22a50e98315` reached the new Android 5.0 `libutils` provider step after 38 earlier steps had completed, but that step failed on its first ARMv7 source: `RefBase.cpp`.
- Failure cause: the legacy `system/core/include/log/uio.h` fallback redeclared `struct iovec` after Bionic had already supplied it through `sys/uio.h`. This was a build-configuration mismatch, not a missing implementation or device-side failure.
- Corrected the target compile flags to define `HAVE_SYS_UIO_H`, selecting the Bionic `sys/uio.h` interface that the Android target actually provides. The undefined-symbol report is also now demangled with `nm -C`.
- Fix commit: `943cef82ec0518688c6baca1867791b236bb96c8`. A follow-up Actions run for this exact commit has not yet been confirmed, so the libutils/libui aggregate remains unverified.
- No new `libui.so`, boot image, or device boot was produced. Overall engineering progress remains 28%; first desktop remains 0%.

## libui/libutils aggregate checkpoint (2026-12-05, CI #163)

- CI [#163](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47516159926) completed successfully: all 41 substantive workflow steps passed.
- The new ARMv7 and ARM64 aggregate artifacts were downloaded and inspected. Both are valid relocatable ELF objects (ARM EABI / AArch64), not shared libraries.
- The aggregate now contains the selected AOSP r1 `libui` objects and exact `libutils` provider objects. `VectorImpl::finish_vector` is defined in both outputs, so the earlier missing VectorImpl provider is resolved.
- The symbol audit exposed remaining dependencies: `android::CallStack` (traced to an unconditional diagnostic call in AOSP r1 `Region.cpp`), C++ runtime, Bionic libc/pthread, logging, hardware, and libcutils interfaces. The ARM/ARM64 target configuration also fixed the previously unresolved `android::Mutex` constructors.
- CI #164 completed successfully on commit `f7f7d0be28f7dd9c64254c9267cf53c6ded01c14`. Its aggregate still showed the Region diagnostic's `CallStack` imports, which led to the focused source patch in the next checkpoint.
- Follow-up commit `bf7d51d850b0ef2731871c1dc75b629f0cc18aaf` guards only the debug stack capture in `Region::validate()` behind the already-disabled `VALIDATE_REGIONS` macro, preserving region validation and error logging, and restores the complete selected `libui` source list including `FrameStats.cpp`.
- CI #165 completed successfully. Both aggregate artifacts were downloaded and audited locally: ARMv7 is ELF32/ARM EABI5 and ARM64 is ELF64/AArch64; both are relocatable objects. `VectorImpl::finish_vector`, `Mutex` constructors, and `Region::validate` are defined in both. The undefined-symbol lists contain no unresolved `android::` C++ symbols and no `CallStack` references; remaining imports are platform C APIs (logging, tracing, hardware, sync), Bionic libc/pthread, and C++ runtime. The complete selected `libui` source set, including `FrameStats.cpp`, compiled for both ABIs.
- Follow-up commit `9258bf007a1d25ab7d33d5542f1c647da5cdbeec` adds the next stage: link the aggregate into a real shared ELF named `libui.so`, attach the known platform dependencies (`libcutils`, `liblog`, `libhardware`, `libsync`), and reject unresolved internal Android C++ symbols. This is a shared-library link-shape milestone, not yet a full system-runtime closure.
- CI #166 is running the new shared-library link stage. Its result and dynamic-import audit are pending.
- No complete `libui.so`, boot image, or device boot exists yet. Overall engineering progress remains 29%; first desktop remains 0%.


- **CI #166 shared-library link attempt:** the aggregate compile and artifact upload succeeded, but ARMv7 shared linking exposed two concrete issues. First, the intermediate relocatable aggregate retains 222 `R_ARM_REL32` relocations against local section symbols; GNU ARM ld rejects these when converting the aggregate into a shared object. Second, `-nostdlib` omitted GCC's shared-library CRT objects, leaving hidden `__dso_handle` undefined. The artifact relocation audit confirmed the ARM64 aggregate has no `R_ARM_REL32` entries. Follow-up fix: link the original PIC translation units directly instead of the ARM32 relocatable aggregate, and include the toolchain's `crtbegin_so.o` / `crtend_so.o` around the object set. This preserves the aggregate artifact for inspection but avoids using it as the final shared-link input. CI #166 failed at this new link step; no successful `libui.so` has been produced yet.


## CI #167 libui shared-link failure and CRT correction (2026-12-05)

- CI [#167](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47517374984) completed with 40 substantive steps successful before the shared-library link step stopped. The immediate failure was not a linker relocation: GCC's `-print-file-name=crtbegin_so.o` returned the literal filename, and the workflow then failed its existence check. The Android 5.0 GCC prebuilts do not include Bionic's platform CRT objects.
- Confirmed the exact Android 5.0.0_r1 Bionic CRT sources and build rules: `libc/arch-common/bionic/crtbegin_so.c` and `crtend_so.S`, with the architecture flags defined in `libc/arch-arm/arm.mk` and `libc/arch-arm64/arm64.mk`. These provide the real `__dso_handle`, DSO finalizer and end-array support; do not substitute a hand-written symbol stub.
- Follow-up workflow change compiles those exact Bionic CRT sources for ARMv7 and ARM64, verifies object architecture and `__dso_handle`, then retries the shared link. This is a targeted fix to the failed step, not a new feature or boot milestone.
- The 40 preceding substantive steps remain successful. No complete `libui.so`, boot image, or device boot has been confirmed. Overall progress remains 29%; first desktop remains 0%.

## CI #168: first dual-ABI libui shared ELF link (2026-12-05)

- GitHub Actions run [#168](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47517723883) completed successfully on commit `29fdda3a7948fb1b149088b87f1e44e9c1a71886`. The exact AOSP r1 `libui` source set and selected `libutils` providers were linked into shared ELF outputs for ARMv7 and ARM64. The Bionic Android 5.0 `crtbegin_so.c` and `crtend_so.S` sources were compiled for each ABI and included in the link.
- Artifact `libui-aosp-r1-shared-elf-armv7-arm64` (ID `15930859859`) was downloaded and inspected locally. `libui.armv7.so` is ELF32 ARM EABI5; `libui.arm64.so` is ELF64 AArch64. Both are ET_DYN shared objects with SONAME `libui.so`, expected `DT_NEEDED` entries for `libcutils.so`, `liblog.so`, `libhardware.so`, and `libsync.so`, and export `android::Region::validate`.
- Both outputs passed the workflow's internal Android C++ undefined-symbol gate. The local dynamic-symbol audit confirms remaining external imports from the Bionic libc/pthread and C++ runtime, plus platform APIs including Android atomics, tracing, scheduling policy, native handles, hardware module lookup and sync fences. These providers and the complete AOSP `libui` shared-dependency closure are not yet verified as a loadable runtime set. This is a genuine dual-ABI shared-ELF link milestone, not a complete platform `libui.so` package.
- The HAL source compile-check also passed and the entire CI #168 job completed successfully. No boot image, system image, or device boot was produced. Overall project progress remains 29%; first desktop remains 0%.

## libui dynamic-import audit (2026-12-05)

- Downloaded and inspected CI #168's actual target artifacts for `libui`, `libhardware`, `libsync`, `liblog`, and `libdl` with `readelf` and `nm -D`.
- Confirmed the ARMv7 and ARM64 `libui.so` files are ET_DYN shared ELF objects with the expected SONAME and direct DT_NEEDED entries. Their remaining imports are now grouped by provider: Bionic libc/pthread/C++ runtime, libcutils atomics/tracing/scheduling/native handles, liblog, libhardware, and libsync.
- The provider audit exposed why the current artifacts are not yet a runtime-closed set: the `libcutils` artifact is a focused subset; `liblog` is only the selected write-provider object; `libsync` lacks its real dependency declaration in this smoke artifact; and the selected `libutils` providers are not the complete AOSP module.
- Added [docs/libui-shared-elf-audit.md](docs/libui-shared-elf-audit.md) with the verified ELF properties, actual unresolved import groups, provider artifact findings, and the next dependency-closure gate.
- No progress percentage increase: this is an import audit and planning checkpoint, not a new runtime library or boot milestone. Overall remains 29%; first desktop remains 0%.

## Exact platform dependency source closure mapped (2026-12-05)

- Compared the target module declarations in AOSP `platform/system/core` tag `android-5.0.0_r1` for `liblog`, `libcutils`, `libsync`, `libutils`, and `libbacktrace`.
- Recorded the actual target source lists and declared shared/static dependencies in [docs/libui-shared-elf-audit.md](docs/libui-shared-elf-audit.md). This confirms the current CI providers are deliberately partial: `liblog` is currently only its write provider; `libcutils` is a subset; `libsync` still needs its declared `liblog` dependency; and `libutils` requires its full device source set, STLPort configuration, and the backtrace/unwind subtree.
- No source compilation or new runtime DSO is claimed by this source audit. The next implementation should build full target providers against these exact declarations rather than growing the current hand-selected object lists blindly. Overall remains 29%; first desktop remains 0%.


## CI #183: corrected libhardware provider link (2026-12-05)

- GitHub Actions [#183](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47520221793) completed successfully; all workflow steps passed.
- Re-linked `libhardware.so` for ARMv7 and ARM64 with the corrected AOSP 5.0 provider dependencies. Direct `DT_NEEDED` entries are `libcutils.so`, `liblog.so`, and `libdl.so`; both outputs have the expected `libhardware.so` SONAME.
- Downloaded and inspected artifact `libhardware-aosp-r1-corrected-provider-dependencies-armv7-arm64` (ID `15932149429`). Remaining imports are the expected logging, property, libc and libdl APIs; they are not yet proven against the complete target runtime export set.
- This closes the corrected direct-link step, not runtime HAL operation or the complete library dependency graph. Overall estimate remains **32%**; first desktop remains 0%.


## First-boot product package cleanup (2026-12-05)

- Removed `umi-fbdev-smoke` and `umi-binder-device-probe` from the default `aosp_umi` product package list. Both remain available as explicitly buildable diagnostics in their Android.mk files; neither belongs in the normal first-boot image.
- Kept the actual display path package, `gralloc.umi`, and the software graphics dependencies in the product.
- Documented the package boundary in `docs/product-config-audit.md`.
- CI run [#217](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47551338364) failed in the product audit because its assertion still required `umi-fbdev-smoke` after that package had intentionally been removed. The product itself was not built; this was a stale CI assertion, not a HAL compile failure. The assertion was corrected in commit `81231276` and re-run as CI #218.
- No new boot/build milestone is claimed. No boot image exists, no device boot has occurred, and no partitions have been modified.


## Work checkpoint (2026-12-06, current build-path correction)

- Created working branch `work/2026-12-06` from current `main` commit `be46e47bca8363259b439502ae6329d84fa13da7`. This avoids continuing from the older overnight branch, which predates the latest main-branch kernel audit.
- Replaced the stale root `TASK.md`: the earlier GCC/JDK resolver failure is already superseded by successful product-resolution CI. The current milestone is a real, reproducible full AOSP build, beginning with validation of the legacy x86_64 host.
- Updated `build/legacy/check-host.sh` to check for Java 7 specifically, the JDK compiler, and `$JAVA_HOME/lib/tools.jar`, in addition to Python 2, GNU make, x86_64 and 32-bit host compilation.
- These are source changes only. The legacy Docker image has not yet been built, the revised preflight has not yet run inside it, and no full AOSP checkout/build has been attempted.
- Current concrete blocker: the repository has no verified x86_64 legacy build host with sufficient disk/RAM for both a complete AOSP 5.0 checkout and its output directory. Do not launch a full sync in a small GitHub-hosted runner or on the ARM64 phone.
- No image or boot artifact exists. No phone-side operation or partition write has been performed.


- Tightened the host preflight once more: it now checks that both `java` and `javac` are specifically Java 7 and that `JAVA_HOME` is set to a JDK containing `lib/tools.jar`. This avoids a false pass from a Java runtime without the matching compiler.
- CI run [#248](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47624323947) was observed running on the branch. Its long graphics/library checks were still in progress at the time of this note; they do not execute the legacy Docker build or full AOSP source build, so they cannot establish those milestones.

## Exact Android 5.0 legacy host and toolchain validation (2026-12-06)

- CI [#24](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47626027769) completed successfully on commit `904db847138ba498b4e9ac4140efa006d4b5be59`; all workflow steps passed.
- The workflow audited the required project pins in the exact `android-5.0.0_r1` manifest, built the pinned Ubuntu 14.04 Trusty / OpenJDK 7 container, and passed the read-only legacy host preflight.
- It then executed the pinned Android 5.0 ARM64 GCC 4.9 and ARMv7 GCC 4.8 toolchains inside that Trusty container. Both target compiler checks passed.
- This confirms a reproducible legacy host environment and working official target compilers. It does not mean the complete AOSP source tree has been synced or built, and it does not produce a system image or boot image.
- Next gate: fetch a bounded set of exact manifest-pinned AOSP projects and establish a practical source/build workspace. Do not start a full source sync on the undersized hosted runner.
- Full AOSP product build, boot image assembly, and temporary boot on Mi 10 remain incomplete. First boot remains **0%**; no phone partitions have been modified.


## Exact AOSP r1 source-patch validation (2026-12-06)

- Legacy host CI #24 passed all 8 workflow steps. It confirmed the exact `android-5.0.0_r1` manifest audit, Ubuntu 14.04/JDK 7 container, read-only host preflight, and official ARM64 GCC 4.9 / ARMv7 GCC 4.8 compiler execution.
- Added `build/legacy/check-source-patches.sh`. The new workflow step fetches only `frameworks/native`, `frameworks/base`, and `packages/apps/Launcher2` at their effective revisions from the pinned r1 manifest, then checks all seven local patches against those source trees without applying them.
- This targeted source fetch is deliberately not a full AOSP sync. The new compatibility check is pending CI; no patch-compatibility result is claimed yet.
- Full AOSP build, boot image, and phone boot remain incomplete. First boot remains **0%**; no phone partitions have been modified.


### Exact-source patch validation (2026-12-06)

- The checker was corrected to pass `git apply --unidiff-zero --check`, required for the repository's zero-context patch hunks.
- GitHub Actions run #34, commit `4bc912ad75cdbbf16d94dd676647796b9b189351`, completed the exact-source patch-validation step successfully: **all seven local patches apply** to the official manifest-pinned Android 5.0.0_r1 revisions.
- The check fetches only `frameworks/native`, `frameworks/base`, and `packages/apps/Launcher2`; it does not sync or build the complete AOSP tree.
- This is a meaningful source-compatibility milestone, but it does not yet prove a full platform build, boot image creation, or device boot.

### Legacy host and toolchain verification (2026-12-06)

- GitHub Actions run #34 completed successfully end-to-end after the patch fix: exact AOSP r1 manifest audit, all seven source-patch checks, pinned Ubuntu 14.04/JDK 7 container build, read-only host preflight, and official AOSP r1 ARM64/ARMv7 toolchain execution.
- This confirms the legacy host/toolchain environment is reproducible in CI. It is still not a full AOSP platform build.


## Latest verified target-library run (2026-12-06)

- HAL/graphics CI [#259](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47626540283) completed successfully: **66/66 steps** on commit `4bc912ad75cdbbf16d94dd676647796b9b189351`.
- The run repeated the selected Android 5.0 ARMv7/ARM64 library pipeline and uploaded linked target ELFs for `libui`, `libutils`, `libbacktrace`, `libunwind`, plus supporting libraries and object bundles.
- Downloaded ELF artifacts were independently inspected: `libui`, `libutils`, and `libbacktrace` have the expected ELF machine/class for ARMv7 and ARM64, and their SONAME/DT_NEEDED metadata was recorded in `docs/ci-2026-12-06-platform-library-link-milestone.md`.
- Scope note: the current `libui.so` artifact is a selected-source link-smoke built from 10 translation units, not the complete AOSP `libui` module. The workflow's selected link harness also uses API 21 `libc.so`/`libm.so` stubs for link-time modeling only. These outputs are not installable system libraries or a complete `/system` image.
- Next implementation gate: compile the full exact-tag graphics module set, then the 32-bit-only SurfaceFlinger service and its Binder/GUI dependency closure. Full AOSP product build, boot image, and actual phone boot remain incomplete. First boot remains **0%**; no phone partitions were modified.


## SurfaceFlinger product wiring correction (2026-12-06)

- Reviewing the exact Lollipop SurfaceFlinger makefile showed that the 32-bit-only executable behavior is conditional on `TARGET_32_BIT_SURFACEFLINGER`. The board file previously documented the intended 32-bit service but did not actually set the variable.
- Added `TARGET_32_BIT_SURFACEFLINGER := true` to `device/xiaomi/umi/BoardConfig.mk`.
- Added the `surfaceflinger` executable explicitly to `PRODUCT_PACKAGES`.
- Extended CI to require the exact makefile conditional, the board variable, and the product package/module declaration. This is now under validation in the latest workflow run; it is not yet a full SurfaceFlinger compile.
- The exact AOSP r1 `libui` makefile audit and uploaded object bundle confirm all ten device translation units were compiled for both ARMv7 and ARM64. The workflow now derives this source list from the pinned `Android.mk` and checks the exact dependency set of the linked `libui.so`.


## Strict libui dependency audit correction (2026-12-06)

- CI run #271 compiled and linked the complete ten-file `libui` source set for ARMv7, then failed in the newly added exact `DT_NEEDED` comparison. The ELF link itself succeeded; the failure was the audit's over-escaped `sed`/shell format strings, which caused the parser to read an empty dependency list.
- Corrected the extraction expression and newline format in commit `f6918b2489635d3f66d7f1d1f9e46c23ee62fc69`.
- The current workflow run #278 contains that correction plus the explicit 32-bit SurfaceFlinger board/product checks. Its result is pending. No claim is made yet that the stricter dependency audit has passed.


### CI #278 live checkpoint

At the latest check, workflow run [#278](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47627303355) had completed 53 of 65 steps with no failed steps. It was compiling the exact Android 5.0 `libunwind` and `libunwind-ptrace` targets for ARMv7 and ARM64. The final strict `libui.so` dependency audit and remaining upload steps had not yet run.


## SurfaceFlinger compile bring-up (2026-12-06)

- Added a CI stage that reads the SurfaceFlinger source list from the exact `android-5.0.0_r1` `services/surfaceflinger/Android.mk`, verifies every listed source exists, and cross-compiles three initial 32-bit ARM translation units: `Transform.cpp`, `FrameTracker.cpp`, and `main_surfaceflinger.cpp`.
- This is the first actual SurfaceFlinger translation-unit compilation attempt, beyond the existing product/module wiring audit.
- Validation is pending in CI run #283: https://github.com/IpadMolodec/lollipop-umi/actions/runs/47627772860
- This stage is not a full `libsurfaceflinger.so` or `surfaceflinger` executable link. Any compiler errors will be used to expand the Android 5.0 include/configuration closure before attempting the complete module.


## Full library-link milestone and next build gate (2026-12-06)

- HAL/graphics CI [#309](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47629982245) completed successfully: **67/67 steps**.
- In addition to the earlier platform objects, this run built `libunwind` and `libunwind-ptrace`, linked `libbacktrace.so`, linked `libutils.so`, passed the C++ provider closure audit, linked `libui.so`, and compile-checked HAL sources against exact Android 5.0 headers for ARMv7 and ARM64.
- This is a successful selected-library build/link milestone. It is not a complete AOSP `/system`, a product build, or a bootable image.
- Strengthened `build/legacy/check-host.sh` to verify `JAVA_HOME` points to a JDK, Java/Javac are both JDK 7, `tools.jar` exists, PATH resolves to that JDK, and both 32-bit C and C++ programs link and execute. The script now prints an informational disk/RAM snapshot and still performs no source sync.
- Added `docs/full-build-readiness.md` and updated `build/legacy/README.md` with the full-build capacity and reproducibility gates. Version-specific historical AOSP guidance for Android 5.x lists 100 GB checkout plus 150 GB build output and 16 GB RAM/swap for a Linux VM; current-branch AOSP requirements are higher and are not directly transferable.
- Host workflow [#47630402765](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47630402765) passed all 9 steps, including the strengthened preflight and both pinned AOSP r1 target toolchains.
- The exact manifest tag is known, but its resolved manifest commit SHA and Repo-tool revision/checksum still need to be recorded before any full sync. Docker base-image digest/package lock also remains outstanding.
- Full AOSP source sync and generic ARM64 build have **not** started. No `system.img`, `boot.img`, or device boot exists. First boot remains **0%**. No phone partitions have been modified.


## Independent inspection of CI #309 artifacts (2026-12-06)

- Downloaded the CI #309 artifacts for `libui.so`, `libutils.so`, and `libbacktrace.so` and inspected both ABI outputs with `file` and `readelf`.
- Confirmed the ARMv7 outputs are ELF32 ARM EABI5 and the ARM64 outputs are ELF64 AArch64. SONAMEs match the expected library names.
- Confirmed the direct `DT_NEEDED` entries match the dependency closure recorded in `docs/ci-2026-12-06-platform-library-link-milestone.md`.
- This verifies architecture and dynamic-link metadata only. It does not prove runtime loading on the Mi 10, full transitive runtime closure, AOSP module installation, or bootability.
- Strengthened host preflight and added a capacity/reproducibility gate. Host-container run [#47630402765](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47630402765) completed successfully (9/9). It verified Ubuntu 14.04, OpenJDK/Javac 7.0.201, Python 2.7.6, GNU Make 3.81, and 32-bit C/C++ host execution; pinned AOSP r1 ARM64 GCC 4.9 and ARMv7 GCC 4.8 both emitted valid target ELF objects.


## Correction: historical AOSP host guidance (2026-12-06)

- Corrected the disk-space planning figures in `docs/full-build-readiness.md`. The AOSP historical requirements page states 250 GB for checkout plus another 150 GB for the build, and at least 16 GB RAM/swap for a Linux VM. These are conservative planning figures, not a measured minimum for this exact manifest.
- The previous note in this file citing 50 GB checkout + 100 GB output was inaccurate and is superseded by the official AOSP guidance above.
- Clarified in `build/legacy/README.md` that AOSP lists Ubuntu 12.04 for Android 5.x in its manual legacy setup, while the AOSP Docker tooling explicitly describes Ubuntu Trusty as a compatible container for branches from Lollipop onward. Trusty remains a candidate container baseline, not a proven full-build environment.
- Fixed the JDK 7 `javac -version` preflight pattern to avoid ambiguous backslash escaping.
- These documentation/preflight changes do not constitute a source sync or a build. Full AOSP build remains unstarted.


## Legacy host success and measured resource blocker (2026-12-06)

- Host CI [#47630402765](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47630402765) completed **9/9 steps successfully**: exact r1 manifest audit, all seven patch checks, Ubuntu 14.04/JDK 7 container build, strengthened preflight, and exact AOSP r1 ARM64/ARMv7 C/C++ compiler probes.
- Verified versions: OpenJDK/Javac `1.7.0_201`, Python `2.7.6`, GNU Make `3.81`, Git `1.9.1`, host GCC/G++ `4.8.4`; target compilers are ARM64 GCC `4.9 20140514` and ARMv7 GCC `4.8`.
- Actual runner capacity measured inside the container: 73 GB filesystem, 11 GB free; 7.8 GB RAM and 3.0 GB swap. This is nowhere near enough for a full AOSP checkout plus build output. A full `repo sync` was deliberately not started.
- Corrected the build-readiness document to distinguish Android 5.x historical host guidance (Ubuntu 12.04/OpenJDK 7; historical disk guidance 100 GB checkout + 150 GB build, 16 GB RAM/swap for a VM) from current-branch requirements. Ubuntu Trusty remains a successfully tested container/toolchain environment here, not a claim that the full Lollipop build is proven.
- The latest AOSP product-resolution workflow [#47630528246](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47630528246) has reached the real AOSP r1 product resolver after fetching the pinned build system, verifying manifest toolchain pins, installing JDK, and fetching target cross-compilers. Resolver result is pending.
- The current GitHub-hosted runner is blocked for full source sync/build due measured disk and memory capacity. Continue only bounded source/product-resolution checks until a sufficiently provisioned build host is available.
- No complete source sync, `system.img`, `boot.img`, or phone boot exists. First boot remains **0%**. No phone partitions have been modified.


## AOSP r1 product resolver milestone (2026-12-06)

- Product-resolution workflow [#47630528246](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47630528246) completed successfully, **10/10 steps**.
- The harness fetched the exact Android 5.0.0_r1 build-system tag and ran the real AOSP r1 product discovery/import checks, config.mk dumpvar entry point, and source build/envsetup.sh followed by lunch aosp_umi-eng.
- Resolved product: aosp_umi, device umi, model Mi 10, Android 5.0 / build ID LRX21L.
- Resolved architecture: ARM64 armv8-a primary and ARM armv7-a-neon secondary. ABI lists: arm64-v8a, armeabi-v7a, armeabi.
- Product resolver found 338 packages, including Launcher2; AOSP r1 selected the expected GCC 4.9 ARM64 and GCC 4.8 ARMv7 toolchain paths.
- This is a genuine product/configuration-resolution milestone, not compilation of those 338 packages. The resolver workflow uses JDK 8 only for its make/configuration harness; its step label was corrected to avoid claiming that this is the Lollipop build JDK. The separate legacy-host workflow verifies OpenJDK 7.
- The measured hosted runner remains insufficient for full AOSP sync/build (11 GB free disk, 7.8 GB RAM + 3 GB swap). No full source sync or full m invocation was started.


## Kernel probe repair and configuration matrix (2026-12-11)

- Audited failed kernel probe runs #108–#119. Run #119 stopped in the post-patch validation because the ICP format-string assertion still expected the old `%zu` field after the source patch changed it to `%u`.
- Corrected the stale assertion; made the DP disconnect error exit safe when `dev` or driver data is absent; corrected two CoreSight debug format strings reported by GCC 4.9 (`long` and `size_t`).
- Added explicit source assertions for these fixes and removed a duplicated CSID assertion.
- Added three serial build profiles: baseline user defconfig, DEBUG_FS diagnostics, and DEBUG_INFO + DEBUG_FS diagnostics. Each profile uses a distinct output directory and manifest; jobs are pinned per profile (2, 4, 4). Matrix concurrency is limited to one runner to avoid resource contention.
- These are kernel Image probes only. No boot image or device boot is implied.
