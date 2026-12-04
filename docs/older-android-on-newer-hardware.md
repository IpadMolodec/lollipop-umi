# Precedents: older Android userspace on newer phones

Date: 2026-12-04

Purpose: collect proven engineering approaches for running Android releases older than a phone's launch software. These are precedents, not drop-in device ports. No code has been copied and no Mi 10 build or boot test has been performed.

## 1. Pixel 2 XL: KitKat 4.4.4 on Android 11 kernel and firmware

Project: https://github.com/DoomGuy41/Taimen-KitKat

The Pixel 2 XL shipped with Android 8. The project reports Android 4.4.4 userspace running on its stock Android 11 kernel and firmware. Its README reports working display/touch, Adreno 540 hardware acceleration, audio, sensors, camera, codecs, Wi-Fi, GPS and NFC, with some features partial or unavailable.

Important architecture:
- Keep the newer kernel, bootloader, firmware and vendor stack.
- Run the old Android framework and system services as the primary userspace.
- Use a custom in-process ELF loader called `libhyb` to load newer 32-bit vendor libraries (Adreno EGL/GLES, QTI gralloc, camera and codecs) into old 32-bit processes.
- Run newer 64-bit Qualcomm daemons in a separate Android 11 chroot and expose selected functions to old userspace through bridge daemons and sockets.
- Write old-version HAL adapters around the newer vendor interfaces.

This is the closest conceptual precedent found so far: old Android userspace on a phone whose supported software generation is much newer. It demonstrates that a legacy Android graphics stack does not always require replacing the modern kernel or vendor drivers. It does NOT prove that Mi 10's proprietary binaries can be loaded this way.

Important differences from Mi 10:
- Pixel 2 XL uses Snapdragon 835 / Adreno 540; Mi 10 uses Snapdragon 865 / Adreno 650.
- The demonstrated `libhyb` path loads 32-bit libraries. Mi 10's actual vendor library bitness and dependencies must be inventoried; a 64-bit Lollipop process cannot directly load 32-bit ELF objects.
- Pixel's Android 11 vendor closure, kernel interfaces and firmware are device-specific. The loader, hooks and bridge protocol need a fresh ABI analysis for SM8250.
- The project uses a flash-based install and modifies the system layout. That installation method is not adopted here; the Mi 10 project's first test remains temporary `fastboot boot` only, with ramdisk and mount behavior audited first.

## 2. Xperia XZ Premium: KitKat on post-2014 hardware

Research/bring-up notes: https://github.com/pukikiko/retro-android-ports/blob/main/docs/advanced/porting-notes/kitkat.md

The notes describe AOSP KitKat on the 2017 Xperia XZ Premium (MSM8998). They include hardware-verified lessons for Binder, EGL, framebuffer presentation, init, logging and display ownership.

Especially relevant findings:
- Binder on a 64-bit-only kernel requires a coherent 64-bit-clean userspace ABI, not just a kernel config switch. The notes describe updating Binder typedefs/layouts and related Parcel, IPCThreadState and servicemanager code.
- The graphics path must be tested as a complete chain. The notes document cases where EGL selection or missing ES2 support prevents SurfaceFlinger from starting.
- Exactly one component must own framebuffer page flips. Competing framebuffer presenters can freeze the panel even when screenshots and framebuffer contents look correct.
- Old init scripts can silently reject unsupported commands or malformed mount actions. Logging must be validated rather than assumed.
- Their newer-library loader work is a separate, later experiment; the notes distinguish built code from hardware-verified code.

The Xperia XZ Premium uses the same broad Qualcomm generation family as the Pixel 2 XL, not the Mi 10's SM8250. Reuse the failure patterns and test discipline, not device-specific offsets or commands.

## 3. Fairphone 1: why old proprietary HALs can stop a port

Discussion and developer report: https://forum.fairphone.com/t/android-lollipop-5-0-for-the-fairphone-1/23644

This is the opposite hardware/software direction (newer Android on older phone), but it documents the same HAL boundary problem. The developer got a partial Lollipop port working, but some features remained unavailable because proprietary binary blobs depended on interfaces that could not be adapted without source code. Some features were optional and could simply be omitted; others were not realistically replaceable.

Lesson for Mi 10: identify which hardware services can be deferred and which interfaces are essential for the first desktop. Do not make camera, radio, fingerprint or advanced sensors blockers for the initial Launcher milestone.

## 4. Implications for Lollipop on Mi 10

The strongest practical direction to investigate is not "make Android 5.0's old HWC talk directly to every modern Qualcomm service". Instead, investigate a narrow compatibility layer:

1. Keep the known Mi 10 kernel and its required firmware as the hardware foundation, subject to boot-image and security constraints.
2. Start with the minimum Lollipop framework and a minimal display path.
3. Inventory the actual Mi 10 vendor EGL/GLES/gralloc binaries: ELF class, dependencies, imported symbols, exported entry points, Android linker assumptions and required HAL interfaces.
4. Determine whether the needed vendor graphics libraries have a compatible bitness for the chosen Lollipop process. If not, assess a separate process/bridge or a carefully scoped loader; do not assume cross-bitness in-process loading.
5. Build a small compatibility HAL for the Lollipop gralloc/HWC contract only after the actual vendor ABI is known.
6. Ensure one well-defined owner controls framebuffer presentation. Test buffer allocation, mapping, synchronization and page flips independently before launching SurfaceFlinger.
7. Keep a software/CPU-rendered fallback only if the kernel's allocator and display presentation interfaces support it. Software rendering does not remove the need for buffers and scanout.

### Current assessment

- Proven precedent exists for an older Android userspace using newer device firmware and graphics libraries through compatibility layers.
- A reusable engineering pattern exists: in-process ABI loader for same-bitness vendor libraries, plus a separate newer userspace environment and IPC bridges for newer 64-bit daemons.
- No evidence yet shows that the exact Mi 10 Adreno 650/QTI graphics binaries can be loaded by Lollipop or that their required ABI can be shimmed with reasonable scope.
- The next concrete task is to inspect the Mi 10 vendor ELF files and compare their imports/exports against AOSP 5.0 Bionic, EGL, gralloc and HWC interfaces. Until those binaries are available for inspection, no compatibility claim should be made.

## Sources

- Taimen KitKat README and architecture: https://github.com/DoomGuy41/Taimen-KitKat
- Retro Android Ports KitKat field notes: https://github.com/pukikiko/retro-android-ports/blob/main/docs/advanced/porting-notes/kitkat.md
- Fairphone 1 Lollipop developer report: https://forum.fairphone.com/t/android-lollipop-5-0-for-the-fairphone-1/23644
