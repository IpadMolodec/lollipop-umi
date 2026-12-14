# Full AOSP build readiness gate

Date: 2026-12-06
Target source: AOSP `android-5.0.0_r1`
Target device product: Xiaomi Mi 10 (`umi`)

## Verified state

- HAL/graphics CI #309 passed all 67 workflow steps; the later run [#395](https://github.com/IpadMolodec/lollipop-umi/actions/runs/49264695193) also passed all 67 steps, including the current Binder UAPI source check.
- The run compiled and linked selected Android 5.0 platform libraries for ARMv7 and ARM64, including `libbacktrace`, `libutils`, and `libui`.
- The legacy Ubuntu Trusty/OpenJDK 7 container has previously built and passed its host preflight.
- The strengthened host preflight has passed: `JAVA_HOME` points to a complete JDK 7, `tools.jar` exists, Java/Javac resolve to version 7, and both 32-bit C and C++ programs link and execute.
- The exact AOSP r1 `lunch aosp_umi-eng` product resolver has now passed: Android 5.0 / LRX21L, ARM64 primary + ARMv7 secondary, 338 product packages, and Launcher2 present. This is product/configuration resolution only, not a module compile or full `m` build.
- No complete AOSP source checkout or full `m` build has been performed. No `system.img`, `boot.img`, or first boot exists.

## Resource gate before source sync

Do not start a source sync on a machine until free disk and memory have been measured and recorded.

The version-specific AOSP guidance for Android 5.x lists Ubuntu 12.04, OpenJDK 7, and (in the historical requirements page) 100 GB to check out the source plus another 150 GB to build; it asks for at least 16 GB RAM/swap in a Linux VM. The current AOSP setup page gives larger requirements for current Android branches (250 GB checkout + 150 GB build and 64 GB RAM), which must not be silently treated as the exact Lollipop minimum. Use the older-version figures as conservative planning guidance for this project, then measure actual capacity and preserve headroom before any sync. Sources: [AOSP older-version setup](https://source.android.com/docs/setup/start/older-versions) and [historical AOSP requirements](https://android.googlesource.com/platform/docs/source.android.com/+/a40574370ebea61f81394e8e83b85b3e80a8c20f/en/source/requirements.html).

Before proceeding, record:
- filesystem and free bytes for both source and output locations;
- physical RAM and available swap;
- host architecture and OS release;
- Java/Javac versions and `JAVA_HOME`;
- GNU make, Python, Git, and Repo versions;
- exact manifest tag and resolved manifest commit;
- exact repo-tool revision/checksum.

The measured GitHub Actions runner is definitively undersized for a full build: the Trusty host-preflight job saw a 73 GB filesystem with only 11 GB free, 7.8 GB RAM, and 3 GB swap. The legacy container and both target toolchains passed, but this runner cannot hold the full source plus build output. Do not start a full manifest sync here. Use a host with substantially more disk and memory, or continue with bounded source-level validation only.

## Reproducibility pins still required

- The manifest branch/tag is `android-5.0.0_r1`. The latest host workflow now prints the resolved manifest commit SHA; capture and record it from the completed run before any full sync.
- The target GCC projects are taken from the exact AOSP r1 manifest and have already passed their compiler checks in the legacy container.
- The Repo launcher/tool revision is not yet pinned. Select and record a specific revision and checksum before any full `repo init`/sync.
- Record Docker base-image digest and installed package versions, not only the mutable `ubuntu:14.04` tag, before calling the environment fully reproducible.
- Preserve the exact local patch list and commit SHA used for the build.

## Build order

1. Complete and pass the strengthened legacy host preflight.
2. Record capacity and all tool versions; the current hosted runner fails this gate by a wide margin.
3. Pin Repo and the resolved manifest commit.
4. Move to a host with enough disk/RAM; only then sync the exact manifest into a disposable build workspace.
5. Build an unmodified generic ARM64 AOSP target first. Keep device overlays and proprietary components out of this baseline.
6. Only after a clean generic build succeeds, apply the UMI tree and attempt the UMI product build.
7. Treat image assembly, boot-image format review, and temporary device boot as separate gates.

## Current acceptance status

- Selected platform-library cross-compilation/linkage: **passed** (CI #309).
- Legacy Ubuntu 14.04/JDK 7 container, strengthened host preflight, and pinned AOSP r1 ARM64/ARMv7 C/C++ toolchains: **passed** (host CI run `47630402765`, 9/9 steps).
- Exact AOSP r1 product resolver and `lunch aosp_umi-eng`: **passed** (product CI run `47630528246`, 10/10 steps). Resolver harness uses JDK 8 only for make/configuration; it does not compile Java. JDK 7 is separately verified by the legacy-host job.
- Full source sync: **not started**.
- Generic AOSP build: **not started**.
- UMI product build: **not started**.
- System/boot image: **not built**.
- Mi 10 first boot: **0%**.

No device partitions have been modified.
