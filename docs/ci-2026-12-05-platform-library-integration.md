# CI #47550174551: Android 5.0 platform library integration

Date: 2026-12-05  
Workflow commit: `6f8d6949195c18792d70ab31557faf12654abcf5`  
Result: **success**, all 64 workflow steps completed.

Workflow: https://github.com/IpadMolodec/lollipop-umi/actions/runs/47550174551

## What completed

The run completed the reproducible source-integration validation, Kona framebuffer patch verification, host framebuffer tests with sanitizers, Android 5.0 HAL-header retrieval, software-renderer integration audit, and the Binder UAPI comparison.

It then built or linked exact AOSP `android-5.0.0_r1` components for both ARMv7 and ARM64, including:

- `libunwind.so` and `libunwind-ptrace.so`
- `libbacktrace.so`
- `libutils.so`
- `libui.so`
- supporting `libcutils.so`, `liblog.so`, `libhardware.so`, `libsync.so`, `libETC1.so`, and software graphics objects
- `libGLES_android` target ELF link-shape outputs
- combined software graphics target objects
- `gralloc.umi.so` target-architecture link-smoke ELFs

The final `libui.so` link audit verified its ARM machine type, SONAME, expected direct platform dependencies, and that its Android C++ imports are provided by the declared dependencies.

### Important scope of the gralloc result

The workflow cross-compiled the gralloc source files for ARMv7 and ARM64 and linked `gralloc.umi.so` for both architectures. For this isolated link-shape check, it used a small purpose-built `libcutils.so` provider containing the required Ashmem/native-handle exports. It did **not** link the gralloc HAL against the complete Android 5.0 runtime closure, and it did not validate the HAL against the phone's kernel or framebuffer at runtime.

The final HAL step separately compiled `gralloc.cpp`, `fbdev_device.cpp`, and `fbdev_blit.cpp` against Android 5.0 headers on the CI host, then linked a host-side smoke shared object with libcutils stubs. That confirms source/header compatibility and host link closure only; it is not an ARM target build.

## Selected artifacts

All artifacts belong to this workflow run and are available from GitHub Actions:

- [libui shared ELFs, ARMv7 + ARM64](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47550174551)
- [libutils shared ELFs, ARMv7 + ARM64](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47550174551)
- [libbacktrace shared ELFs, ARMv7 + ARM64](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47550174551)
- [libunwind target ELFs, ARMv7 + ARM64](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47550174551)
- [gralloc.umi target ELF link-smoke](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47550174551)
- [combined software graphics objects](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47550174551)

The workflow uploaded 22 artifacts. They expire according to the retention dates shown by GitHub Actions; they are build evidence, not a checked-in flashable package.

## What this does not prove

- The full AOSP product has not been parsed with `lunch aosp_umi-eng`.
- No complete Android system image or boot image has been assembled.
- The gralloc HAL has not been linked against the complete target runtime closure or run on the phone.
- The framebuffer path, SurfaceFlinger, Binder runtime, and Launcher2 have not been tested on-device.
- The stock Mi 10 boot image has not yet been obtained and parsed.
- No device partitions have been modified.

## Next engineering gate

Move from separately linked platform components to a reproducible AOSP product build. In parallel, obtain and inspect the exact stock Mi 10 boot image before making any device-test image. Do not treat this successful component workflow as a bootable ROM milestone.
