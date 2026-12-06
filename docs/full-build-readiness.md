# Full AOSP build readiness gate

Date: 2026-12-06
Target source: AOSP `android-5.0.0_r1`
Target device product: Xiaomi Mi 10 (`umi`)

## Verified state

- HAL/graphics CI #309 passed all 67 workflow steps.
- The run compiled and linked selected Android 5.0 platform libraries for ARMv7 and ARM64, including `libbacktrace`, `libutils`, and `libui`.
- The legacy Ubuntu Trusty/OpenJDK 7 container has previously built and passed its host preflight.
- The host preflight is being strengthened to verify that `JAVA_HOME` points to a complete JDK, that the selected Java/Javac are both version 7, that `tools.jar` exists, and that both 32-bit C and C++ programs can link and execute.
- No complete AOSP source checkout or full `m` build has been performed. No `system.img`, `boot.img`, or first boot exists.

## Resource gate before source sync

Do not start a source sync on a machine until free disk and memory have been measured and recorded.

Historical AOSP build requirements published by the project specify 250 GB to check out the source and an additional 150 GB to build; they also specify at least 16 GB RAM/swap for a Linux virtual machine. These are conservative historical planning figures, not a measured requirement for this exact r1 manifest. Do not substitute smaller guesses: measure actual runner/host capacity and preserve enough headroom before any sync. The current Android 9+ requirements are even higher and are not directly transferable to this 2014 source tree.

Before proceeding, record:
- filesystem and free bytes for both source and output locations;
- physical RAM and available swap;
- host architecture and OS release;
- Java/Javac versions and `JAVA_HOME`;
- GNU make, Python, Git, and Repo versions;
- exact manifest tag and resolved manifest commit;
- exact repo-tool revision/checksum.

The current GitHub Actions runner has not been demonstrated to have enough persistent capacity for a full checkout plus output. Do not start the sync merely because a short CI job has enough space for scoped clones.

## Reproducibility pins still required

- The manifest branch/tag is `android-5.0.0_r1`; record the resolved manifest repository commit SHA from the actual clone.
- The target GCC projects are taken from the exact AOSP r1 manifest and have already passed their compiler checks in the legacy container.
- The Repo launcher/tool revision is not yet pinned. Select and record a specific revision and checksum before any full `repo init`/sync.
- Record Docker base-image digest and installed package versions, not only the mutable `ubuntu:14.04` tag, before calling the environment fully reproducible.
- Preserve the exact local patch list and commit SHA used for the build.

## Build order

1. Complete and pass the strengthened legacy host preflight.
2. Record capacity and all tool versions; stop if capacity is inadequate.
3. Pin Repo and the manifest commit.
4. Sync the exact manifest into a disposable build workspace.
5. Build an unmodified generic AOSP ARM64 target first. Keep device overlays and proprietary components out of this baseline.
6. Only after a clean generic build succeeds, apply the UMI tree and attempt the UMI product build.
7. Treat image assembly, boot-image format review, and temporary device boot as separate gates.

## Current acceptance status

- Selected platform-library cross-compilation/linkage: **passed** (CI #309).
- Legacy host container and basic preflight: **passed previously**; strengthened preflight: **pending current CI**.
- Full source sync: **not started**.
- Generic AOSP build: **not started**.
- UMI product build: **not started**.
- System/boot image: **not built**.
- Mi 10 first boot: **0%**.

No device partitions have been modified.
