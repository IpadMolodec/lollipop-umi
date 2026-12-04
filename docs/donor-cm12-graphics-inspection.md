# CyanogenMod 12.1 hammerhead donor: graphics stack inspection

Date: 2026-12-04

## Scope and provenance

Inspected the user-provided archive:

- `cm-12.1-20150901-SNAPSHOT-YOG4PAO237-hammerhead.zip`
- Target: Nexus 5 (`hammerhead`)
- Build: CyanogenMod 12.1, Android 5.1.1, SDK 22
- ABI reported by `build.prop`: `armeabi-v7a,armeabi`; no 64-bit ABI
- Extracted system image: ext4, approximately 897 MiB
- This is a compiled donor image, not source code and not a Mi 10 image.

All observations below come from the extracted donor filesystem unless explicitly marked as interpretation.

## Verified graphics components

| Path | Size | ELF / status |
|---|---:|---|
| `system/lib/libEGL.so` | 420,072 B | ELF32 ARM |
| `system/lib/libGLESv1_CM.so` | 21,540 B | ELF32 ARM |
| `system/lib/libGLESv2.so` | 37,924 B | ELF32 ARM |
| `system/lib/libGLES_trace.so` | 435,412 B | ELF32 ARM |
| `system/lib/libhwui.so` | 300,960 B | ELF32 ARM |
| `system/lib/libsurfaceflinger.so` | 226,736 B | ELF32 ARM |
| `system/vendor/lib/egl/libEGL_adreno.so` | 161,856 B | ELF32 ARM |
| `system/vendor/lib/egl/libGLESv1_CM_adreno.so` | 206,236 B | ELF32 ARM |
| `system/vendor/lib/egl/libGLESv2_adreno.so` | 1,313,276 B | ELF32 ARM |
| `system/lib/hw/gralloc.msm8974.so` | 14,132 B | ELF32 ARM |
| `system/lib/hw/hwcomposer.msm8974.so` | 75,132 B | ELF32 ARM |

The file `system/lib/libGLESv3.so` exists but is zero bytes. It is not a usable implementation.

No `libGLES_android.so` was found in the extracted donor filesystem. The donor's `libEGL.so` contains the literal fallback path `/system/lib/egl/libGLES_android.so`, but that path does not prove the fallback library is included or usable in this image.

## Link dependencies observed

- `libhwui.so` needs `libEGL.so` and `libGLESv2.so`, in addition to Android UI/Skia/RenderScript libraries.
- `libsurfaceflinger.so` needs `libEGL.so`, `libGLESv1_CM.so`, and `libGLESv2.so`.
- Donor Adreno GLES libraries depend on Qualcomm-specific libraries such as `libgsl.so`; the Adreno EGL library also needs `libadreno_utils.so` and `libhardware.so`.

This confirms the donor uses a hardware GLES stack. It does not provide a ready software-renderer implementation for the Mi 10 port.

## Consequences for lollipop-umi

1. Do not copy donor `gralloc.msm8974.so`, `hwcomposer.msm8974.so`, Adreno EGL/GLES libraries, or any other MSM8974 hardware binary to the SM8250 Mi 10.
2. Do not treat the donor's EGL fallback string as proof that `libGLES_android.so` is present. It is absent from the extracted filesystem.
3. Android 5.1.1 / API 22 is one minor release newer than the project's Android 5.0 / API 21 target. Compiled framework and native binaries are references for dependency/behavior analysis only; they are not drop-in replacements.
4. The donor's 32-bit-only ABI means it cannot supply the project's ARM64 native graphics path.
5. The donor confirms the dependency pressure: HWUI requires GLES2, and SurfaceFlinger links both GLES1 and GLES2. The project's software-rendering path must be validated against the exact Android 5.0 source and the actual target libraries, not inferred from this donor.

## Next engineering tasks

- Inspect the exact Android 5.0 `libEGL` loader and `libGLES_android` source/module build rules already targeted by the project.
- Confirm which GLES2 entry points HWUI needs and whether the Android 5.0 software renderer implements them. If not, define a separate HWUI fallback/limitation rather than claiming full UI rendering.
- Keep the 32-bit SurfaceFlinger ABI path as a required milestone; 64-bit object compilation is additional coverage, not a substitute.
- Continue with the existing gralloc/fbdev and SurfaceFlinger usage audit. In particular, do not relax unsupported hardware gralloc usage flags without checking the exact producer paths.

## Safety and scope

The donor ZIP's installer and partition map are specific to Nexus 5. Do not run its updater-script on the Mi 10. No donor boot image, kernel, fstab, radio, bootloader, gralloc, HWC, or Qualcomm hardware blobs are to be flashed or transplanted.
