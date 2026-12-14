# TASK.md — next Lollipop build milestone

## Objective

Move the Xiaomi Mi 10 (umi) Android 5.0.0_r1 port toward a reproducible full AOSP build. Do not treat product resolution, cross-compiled object files, or individual shared-ELF artifacts as a complete Android build.

## Verified baseline

- The exact AOSP r1 product resolver has passed lunch aosp_umi-eng in CI with Temurin JDK 8 and the ARM target cross-compilers.
- Separate CI work has produced selected ARMv7/ARM64 platform-library artifacts.
- The full AOSP source tree has not been synced and built in the legacy container.
- The legacy container is only a proposed environment. Its Ubuntu Trusty/OpenJDK 7 image and 32-bit host-tool support have not yet passed a real container build.
- No system image, boot image, or first device boot exists.

The earlier missing-GCC/JDK issue is not the current blocker. Do not spend another cycle repeating those already-resolved resolver checks.

## Work order

1. Strengthen the read-only legacy host preflight so it verifies the declared baseline: x86_64 Linux, OpenJDK 7 JDK (not merely a Java runtime), javac, JAVA_HOME/lib/tools.jar, Python 2, GNU make, and working 32-bit host compilation.
2. Review the container recipe and document unverified assumptions. Do not claim the container works until it has actually built and passed the host preflight.
3. Before any full source sync, record available disk/RAM and estimate required capacity. Do not start a large checkout on a runner or device that cannot hold both source and output.
4. Pin the exact android-5.0.0_r1 manifest revision and record repo/tool versions and patch provenance.
5. Build an unmodified generic AOSP target first. Only after that succeeds should the UMI product overlay and device-specific work be treated as a full product build.

## Allowed changes

- build/legacy/, docs/, scripts/, tools/, device/xiaomi/umi/, and task/status documentation.
- CI workflow changes only when they run a genuinely new check and the runner has adequate resources; do not add redundant resolver jobs.

## Prohibited actions

- Never access, print, copy, or modify secrets, tokens, or keys.
- Never download unpinned external inputs without recording source, revision/version, and checksum where available.
- Never run fastboot flash, fastboot update, installers, or partition-writing operations.
- Never describe a source audit, object file, or link-shape smoke artifact as a complete library/runtime or ROM.
- Never remove existing sources or user data to make a build appear simpler.

## Validation and reporting

- Run only checks that add new evidence.
- If the same failure repeats twice with unchanged inputs, stop and record the exact error and next action.
- After each meaningful change, update STATUS.md with commit/run identifiers and explicit limitations.
- Keep all work on the current work branch and leave the pull request in draft until its changes and claims are verified.
- First future device-side test remains temporary boot only, after boot-image layout and compatibility review. No partition writes.
