# CI #243: Android 5.0 platform library link and provider milestone

Date: 2026-12-06  
Workflow run: [#243](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47560321319)  
Tested commit: `25d84906a47a9dc9e266fb52120fc64b06941995`

## Result

The complete `host-tests-and-aosp-header-check` job completed successfully. The workflow's 63 numbered steps passed, including the previously blocked API 21 NDK link-stub retrieval and the following ARMv7/ARM64 platform-library stages:

- Built the Android 5.0 `libunwind.so` and `libunwind-ptrace.so`, including Android map-cursor and generic unwind entry points.
- Built AOSP STLport and the Bionic `libstdc++` ABI provider for both target ABIs.
- Linked AOSP `libbacktrace.so` and `libutils.so`.
- Audited the C++ and unwind imports of `libbacktrace` and `libutils` against their declared direct providers. The audit passed for ARMv7 and ARM64.
- Linked AOSP `libui.so` against the selected platform providers. Its Android C++ imports were found in the declared direct providers for both ABIs.
- Compiled the framebuffer HAL sources against the exact Android 5.0 headers.

The run uploaded target ELF artifacts for `libbacktrace`, `libutils`, `libui`, `libunwind`, and supporting libraries. These are CI artifacts, not a complete Android system image.

## Important limits

The manually assembled shared-library links use Android 5.0-era toolchains and selected AOSP sources. The API 21 `libc.so` and `libm.so` files fetched in this workflow are **link-time stubs only**. They are used to express expected ABI dependencies and are not runtime libraries; they must never be copied into a device image.

The provider audit is scoped to C++ and unwind imports for the named libraries. It does not prove that every dynamic import across the full system has a runtime implementation, nor that the libraries load or work on the phone. The workflow does not perform a full AOSP product build or boot-image build.

## Next boot-image research finding

Independent Xiaomi Mi 10 device trees and bring-up projects do not justify assuming one universal boot-image layout:

- The community TWRP device tree for `umi` declares a 4096-byte page size and boot header version 2, and keeps a DTB as a separate boot-image input. Its README says its kernel and blobs were extracted from a 2020 MIUI firmware. This is a useful device-specific reference, but it is not a dump of the exact stock image for the handset being targeted: [TWRP BoardConfig.mk](https://raw.githubusercontent.com/simonsmh/android_device_xiaomi_umi/android-11.0-new/BoardConfig.mk), [README](https://github.com/simonsmh/android_device_xiaomi_umi).
- The independent `umi-mainline` project also documents a v2 image with a compressed kernel and appended DTB, but that is its own mainline-kernel packaging recipe, not evidence of the original MIUI boot image: [project README](https://github.com/colorgarden/umi-mainline).
- The UniXNU `umi` device page reports a v1, 4096-byte-page Android boot image. That is another project-specific observation, not enough to settle the stock firmware format: [device page](https://unixnu.com/devices/umi).

Therefore the repository must not hard-code header version, offsets, or DTB placement based only on these secondary references. The exact stock `boot.img` still needs to be obtained and parsed before the incomplete board configuration can be treated as build-ready.

## Project state

- Selected Android 5.0 platform libraries: linked for ARMv7 and ARM64 in CI.
- Selected C++/unwind provider audits: passed for the named libraries and both ABIs.
- Full AOSP `lunch aosp_umi-eng` / product build: not run.
- Boot image: not built.
- Actual Mi 10 boot: not attempted.
- No phone partitions were modified.
