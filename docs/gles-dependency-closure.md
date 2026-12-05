# Android 5.0 software GLES dependency closure

This note tracks the real platform-library dependency graph needed to replace the current
`-nostdlib` `libGLES_android` ELF smoke link with a genuine target shared-library link.

## Source provenance

- `platform/system/core`: inspected from the AOSP mirror's `android-5.0.0_r1` tag.
- `platform/hardware/libhardware`: inspected from the AOSP mirror's `android-5.0.0_r1` tag.
- `platform/frameworks/native`: inspected from the exact AOSP `android-5.0.0_r1` checkout
  used by CI, commit `9094ee238458bf1e8a9e8335fd824acc4963d7f4`. The CI artifact preserves
  the exact `libui` module context and `libETC1` module block. The older LineageOS `cm-12.0`
  inspection is superseded for these two module declarations.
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
   actual AOSP `android-5.0.0_r1` checkout used by the build. CI #116 performs this comparison directly against the exact AOSP checkout; see the
   recorded module makefile context and source commit above.

## Current milestone

GitHub Actions [#107](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47510740377)
completed successfully with all 33 steps. It produced exact-tag ARMv7 and ARM64 target objects
for `libpixelflinger`, the selected `libGLES_android` source set, `libETC1`, and `libui`.
The new combined relocatable objects include pixelflinger and ETC1, and the undefined-symbol
check confirms that no `ggl*` or `etc1_*` references remain inside the combined GLES object.

Artifacts from #107:
- `lollipop-umi-combined-software-graphics`: combined ARMv7/ARM64 relocatable objects and remaining external-import lists.
- `libui-aosp-r1-target-objects`: ARMv7/ARM64 libui object files.
- `libpixelflinger-aosp-r1-target-objects`: exact AOSP pixelflinger object files.
- `libetc1-target-elf-smoke`: ETC1 target ELF and symbol reports.

This is a genuine source-integration milestone, but not a final shared-library link. The
remaining external imports still include Android platform services and Bionic/C++ runtime
symbols. No complete `libGLES_android.so`, AOSP system image, `boot.img`, or device boot
has been produced.

### Undefined-import triage from the #107 artifacts

The combined ARMv7 and ARM64 objects were downloaded and their actual `nm --undefined-only`
reports inspected. The remaining imports now identify the next closure work precisely:

| Symbol family | Provider to build/link from Android 5.0 sources |
|---|---|
| `android::VectorImpl`, `android::SortedVectorImpl` | `libutils` |
| `android::Fence` constructors/destructor/wait | `libui` |
| `__android_log_assert`, `__android_log_print` | `liblog` |
| `android_atomic_*`, `ashmem_create_region`, `android_memset16/32` | `libcutils` |
| `hw_get_module` | `libhardware` |
| `__sF`, allocation, pthread, math, file and time symbols | matching Bionic libc/libm/pthread runtime |
| `__cxa_*`, `__dso_handle`, C++ new/delete | matching Android 5.0 C++ runtime/toolchain support |

ARMv7 also reports `qemu_add_mapping`. Its provider is now traced to the exact Android
5.0-era `hardware/libhardware_legacy/qemu_tracing/qemu_tracing.c` source, which is included
by the `libhardware_legacy` module's makefile. This is the emulator's QEMU symbol-tracing
hook, not a Mi 10 hardware interface. The AOSP non-tiny `libpixelflinger` build enables
`WITH_LIB_HARDWARE` and declares `libhardware_legacy` as a shared dependency, so the
reference is expected to be satisfied by that separate runtime library. It must not be
stubbed or folded into the renderer. The ARM64 build uses its separate Arm64 assembler path,
which explains why this ARM-only symbol does not appear there.

The current implementation block now adds an exact AOSP r1 ARMv7/ARM64 compile of
`libutils/SharedBuffer.cpp` and `libutils/VectorImpl.cpp`. These two translation units contain
the reported `VectorImpl`, `SortedVectorImpl`, and `SharedBuffer` implementations. CI emits
a separate relocatable provider object and symbol reports; it does not merge `libutils` into
`libGLES_android` or misrepresent the result as a completed shared library. The existing
`libui` source compile already covers all ten sources from its AOSP r1 module declaration.

The workflow now also compiles the exact AOSP r1 `liblog/logd_write.c` target source
for ARMv7 and ARM64, and verifies that the real `__android_log_print`,
`__android_log_assert`, and `__android_log_write` implementations are present. This is a
provider object milestone, not a complete `liblog.so`: the remaining target sources
(`logprint.c`, `event_tag_map.c`, `log_time.cpp`, and `log_read.c`) and final link closure
remain outstanding.

After this provider milestone, the remaining implementation sequence is the complete
`libcutils` target source set and its architecture-specific atomics, then `libhardware`,
followed by the transitive `libbacktrace`/unwind and Bionic/C++ runtime boundary required for
real shared-library links. These imports are not errors in the relocatable-object milestone;
they are expected unresolved external references until their actual providers are built.

## Exact AOSP r1 module audit (CI #116)

- Workflow run [#116](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47508069767) completed successfully.
- Exact `frameworks/native` checkout: `9094ee238458bf1e8a9e8335fd824acc4963d7f4`.
- `libs/ui/Android.mk` declares `libui` with shared dependencies: `libcutils`, `libhardware`, `libsync`, `libutils`, and `liblog`.
- `opengl/libs/Android.mk` declares device shared module `libETC1` from `ETC1/etc1.cpp`; no additional `LOCAL_SHARED_LIBRARIES` are declared in that module block.
- These are exact source-level makefile facts, not proof that either target library has been compiled or linked. `libETC1` still needs the matching target C runtime/C++ toolchain environment.
- Artifact `aosp-r1-gles-module-audit` (ID `15927388657`) was downloaded and inspected; it contains the exact checkout commit and extracted makefile contexts.
