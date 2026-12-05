# Android 5.0 software GLES dependency closure

This note tracks the real platform-library dependency graph needed to replace the current
`-nostdlib` `libGLES_android` ELF smoke link with a genuine target shared-library link.

## Source provenance

- `platform/system/core`: inspected from the AOSP mirror's `android-5.0.0_r1` tag.
- `platform/hardware/libhardware`: inspected from the AOSP mirror's `android-5.0.0_r1` tag.
- `platform/frameworks/native`: inspected from the LineageOS `cm-12.0` branch (commit
  `7d7593f1e45804278819f06a589e4777e3780fd3`, dated 2015-08-12). The AOSP mirror repository
  for this project was not available at the same GitHub mirror endpoint, so these makefiles
  are a near-period reference, **not yet verified as the exact AOSP r1 revision**.
- This is source-level dependency analysis only. No library listed below has been newly
  built by this note.

## Direct GLES dependencies

The Android 5.0 `libGLES_android` makefile in the existing CI checkout declares:

- `libcutils`
- `libhardware`
- `libutils`
- `liblog`
- `libpixelflinger`
- `libETC1`
- `libui`

## Dependency edges confirmed by inspected makefiles

| Module | Relevant dependencies / build details |
|---|---|
| `libpixelflinger` | `libcutils`, `liblog`; in non-`BUILD_TINY_ANDROID` builds also `libhardware_legacy` and `WITH_LIB_HARDWARE`. ARM64 has its own assembler and blend sources. |
| `libutils` | Device shared module whole-archives its static `libutils` implementation; shared dependencies include `libbacktrace`, `libcutils`, `libdl`, `liblog`. The source also includes the platform STLPort make configuration. |
| `libbacktrace` | Target dependencies include `libcutils`, `libgccdemangle`, `libunwind`, and `libunwind-ptrace`; requires headers from `external/libunwind`. |
| `libhardware` | `libcutils`, `liblog`, `libdl`. |
| `libui` | `libcutils`, `libhardware`, `libsync`, `libutils`, `liblog`. |
| `libsync` | `liblog`. |
| `libETC1` | Built as a target shared library from `opengl/libs/ETC1/etc1.cpp`; the inspected makefile declares no additional Android shared-library dependency. It still needs the target C runtime at final link/load time. |

## Consequences for a real link

1. Building only the seven direct GLES dependencies is insufficient. At minimum, the closure
   must account for the transitive edges above, including the non-tiny `libhardware_legacy`
   path selected by `libpixelflinger`.
2. The platform C runtime, math library, dynamic loader, pthread support, and Android C++
   runtime/STL implementation must come from the matching Android 5.0 target environment.
   Host libraries are not acceptable substitutes.
3. `libETC1` is a useful small leaf module for a later genuine target build, but compiling
   it alone does not close the GLES dependency graph.
4. Do not use empty provider libraries, silently drop `libhardware_legacy`, or leave undefined
   imports and label the result a completed shared library.
5. Before encoding these rules into CI, compare the `frameworks/native` makefiles against the
   actual AOSP `android-5.0.0_r1` checkout used by the build. The current public GitHub mirror
   lookup did not expose that repository/tag, so this exact-revision check remains open.

## Current milestone

The existing #112/#114 GLES outputs remain compile and ELF-shape smoke artifacts linked with
`-nostdlib`, with unresolved Android imports. No complete `libGLES_android.so`, AOSP system
image, `boot.img`, or device boot has been produced.
