# CM12.1 donor: GLES/EGL import requirements

Date: 2026-12-04

Source: the extracted ARM32 ELF binaries from the user-provided CM12.1 Nexus 5 system image. This is a dependency inventory, not a claim that the donor binaries are compatible with Mi 10 or Android 5.0.

## Measured dynamic imports

Using `readelf -Ws`, collecting unique undefined dynamic symbols whose names begin with `gl` or `egl`:

| Binary | Unique imported GL/EGL symbols |
|---|---:|
| `lib/libhwui.so` | 103 |
| `lib/libsurfaceflinger.so` | 106 |

The counts are symbol names, not function calls and not a test count.

### HWUI requirements visible in the donor

The donor `libhwui.so` imports GLES2 shader/program APIs, including:

- shader/program lifecycle: `glCreateShader`, `glShaderSource`, `glCompileShader`, `glCreateProgram`, `glAttachShader`, `glLinkProgram`
- uniforms and attributes: `glGetUniformLocation`, `glUniform1i`, `glUniformMatrix4fv`, `glGetAttribLocation`, `glVertexAttribPointer`
- buffers and FBOs: `glBindBuffer`, `glBufferData`, `glMapBufferRange`, `glBindFramebuffer`, `glFramebufferTexture2D`
- EGL image/synchronization: `eglCreateImageKHR`, `eglCreateSyncKHR`, `eglClientWaitSyncKHR`, `glEGLImageTargetTexture2DOES`
- Qualcomm/extension entry points also appear, including `glStartTilingQCOM`, `glEndTilingQCOM`, and debug marker functions.

### SurfaceFlinger requirements visible in the donor

The donor `libsurfaceflinger.so` imports both GLES1-style fixed-function calls and GLES2 shader APIs. Examples include:

- fixed-function GLES1: `glMatrixMode`, `glLoadIdentity`, `glOrthof`, `glShadeModel`, `glTexEnvx`
- GLES2: `glCreateShader`, `glCompileShader`, `glCreateProgram`, `glLinkProgram`, `glUniform1i`
- FBO and EGL image support: `glBindFramebufferOES`, `glCheckFramebufferStatusOES`, `glEGLImageTargetTexture2DOES`
- EGL sync/image calls: `eglCreateSyncKHR`, `eglClientWaitSyncKHR`, `eglCreateImageKHR`

## Porting consequence

The project currently investigates Android's `libagl` software renderer and framebuffer-backed presentation. This donor inventory shows why passing a subset of `libagl` compilation is not enough to claim that HWUI can render: the donor HWUI binary imports a large GLES2/shader interface. The exact Android 5.0 target source and its selected HWUI path must be checked before concluding whether software GLES2 exists or whether a Canvas-only/minimal UI fallback is required.

Do not infer that every imported extension is mandatory on every boot path; dynamic imports establish link-time symbol requirements for this donor binary, while runtime use depends on code paths and EGL capabilities. This donor is Android 5.1.1/API 22, while the port target is Android 5.0/API 21, so use this as a checklist, not as an exact ABI contract.

## Required next checks

1. Inspect the project's exact Android 5.0 `libagl` exports and confirm whether it provides any GLES2 symbols. Do not equate GLES1 support with GLES2.
2. Inspect Android 5.0 `libhwui` build configuration and runtime renderer selection; determine whether the framework can be built with a non-GLES2 Canvas path for the first milestone.
3. Inspect the project's exact Android 5.0 SurfaceFlinger GL import set and compare it with the software renderer and EGL dispatch implementation.
4. Add compile/link checks against the actual Android 5.0 headers and libraries. Object compilation alone does not validate shared-library symbol resolution.
5. Keep the first milestone honest: Launcher2 visible on display requires a viable app rendering path, not merely a kernel framebuffer and a SurfaceFlinger process.

## Scope limits

No donor ELF was copied into the Mi 10 project. No vendor binary was relinked, patched, or installed. This commit records static inspection only.
