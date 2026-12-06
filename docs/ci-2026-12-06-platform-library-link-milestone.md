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


## Repeat validation: CI #259

Workflow run: [#259](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47626540283)  
Tested commit: `4bc912ad75cdbbf16d94dd676647796b9b189351`

The expanded HAL/graphics workflow completed successfully: **66/66 steps**. It repeated and extended the selected-library pipeline, including the target-ABI builds for `libpixelflinger`, `libGLES_android` relocatable integration, `libunwind`, `libbacktrace`, `libutils`, and the selected `libui` source set.

I downloaded and inspected the published target ELF artifacts from this run:

- `libui.armv7.so`: ELF32 / ARM / EABI5; `libui.arm64.so`: ELF64 / AArch64. Both report SONAME `libui.so`.
- Both `libui` artifacts declare direct dependencies on `libcutils.so`, `liblog.so`, `libutils.so`, `libhardware.so`, `libsync.so`, `libstdc++.so`, `libc.so`, and `libm.so`.
- `libutils.so` was produced for both ABIs and declares `libbacktrace.so`, `libcutils.so`, `libdl.so`, `liblog.so`, `libstlport.so`, `libstdc++.so`, `libc.so`, and `libm.so`.
- `libbacktrace.so` was produced for both ABIs and declares `libunwind-ptrace.so`, `libunwind.so`, `libcutils.so`, `libdl.so`, `libgccdemangle.so`, `libstlport.so`, `libstdc++.so`, `libc.so`, and `libm.so`.

### Scope correction

The earlier wording "selected-source link-smoke" understated the `libui` source coverage. The exact `android-5.0.0_r1` `libs/ui/Android.mk` artifact lists exactly these 10 device translation units:

`Fence.cpp`, `FramebufferNativeWindow.cpp`, `FrameStats.cpp`, `GraphicBuffer.cpp`, `GraphicBufferAllocator.cpp`, `GraphicBufferMapper.cpp`, `PixelFormat.cpp`, `Rect.cpp`, `Region.cpp`, and `UiConfig.cpp`.

The CI #259 object artifact contains all 10 objects for both ARMv7 and ARM64, and the shared ELF artifacts were linked from those objects. Thus the current `libui` output covers the **complete device source list declared by the exact AOSP r1 makefile**, not a hand-picked subset. The build is still a manually orchestrated cross-compile/link harness rather than the AOSP `build/core` module pipeline, so it does not yet prove the full product build integration.

The API 21 `libc.so` and `libm.so` inputs are link-time stubs, not runtime files. The artifacts must not be treated as an installable `/system` tree.

## Next implementation gate

1. Complete the remaining first-boot graphics dependency closure: full AOSP `libui` module, `libpixelflinger.so`, `libEGL.so`, and the GLES module set, using exact `android-5.0.0_r1` source declarations.
2. Build the first required service path, beginning with the exact AOSP r1 32-bit-only SurfaceFlinger source/module and its Binder/GUI dependencies.
3. Only after these modules and their runtime dependencies are built, return to full product parsing and the incomplete kernel/boot-image integration.

No full AOSP product build or boot image has been produced. First boot remains **0%**; no phone partitions were modified.


## Source-list reproducibility hardening

After inspecting the exact-tag makefile audit and the uploaded object bundle, the workflow was changed to derive `SOURCES` directly from `/tmp/frameworks-native/libs/ui/Android.mk` and compare the parsed list against the reviewed ten-file device source set before compiling. This removes the risk that the build silently drifts away from the pinned module declaration. The updated parser is being revalidated by CI run #266.


## Expanded repeat: CI #309

Workflow run: [#309](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47629982245)  
Tested commit: `eecf21ad5acd3efdb4f447109fef5fa636c61689`

The expanded workflow completed successfully: **67/67 steps**. It passed the full selected HAL/graphics/library sequence, including the complete ARMv7 SurfaceFlinger source-set compile, framebuffer and gralloc sanitizer tests, Binder UAPI layout comparison, and both target ABIs for the selected platform libraries.

I independently downloaded and inspected three artifacts from this run with `file` and `readelf`:

- `libui.so`: ELF32 ARM EABI5 and ELF64 AArch64, both with SONAME `libui.so`; both have the expected direct dependency list on `libcutils`, `liblog`, `libutils`, `libhardware`, `libsync`, `libstdc++`, `libc`, and `libm`.
- `libutils.so`: ELF32 ARM EABI5 and ELF64 AArch64, both with SONAME `libutils.so`; direct dependencies include `libbacktrace`, `libcutils`, `libdl`, `liblog`, `libstlport`, `libstdc++`, `libc`, and `libm`.
- `libbacktrace.so`: ELF32 ARM EABI5 and ELF64 AArch64, both with SONAME `libbacktrace.so`; direct dependencies include `libunwind-ptrace`, `libunwind`, `libcutils`, `libdl`, `libgccdemangle`, `libstlport`, `libstdc++`, `libc`, and `libm`.

This confirms the architecture and dynamic-link metadata of the uploaded files. It does not prove that the libraries load against the phone's runtime Bionic, that every transitive runtime dependency is present, or that the AOSP module pipeline can install them in a complete product. The API 21 `libc.so`/`libm.so` inputs remain link-time stubs only.

The next gate is a genuine full-source build, beginning with a verified host/capacity gate and a clean generic AOSP target. No source sync, complete `/system`, boot image, or phone boot has been performed.
