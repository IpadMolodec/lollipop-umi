# Xiaomi Mi 10 kernel build probe

The `build-umi-kernel.sh` job builds only the Linux kernel `Image` for
Xiaomi Mi 10 (`umi`). It does not assemble an Android boot image and does
not test the result on a device.

The CI artifact contains:

- `umi-Image`: the compiled ARM64 kernel image;
- `BUILD-MANIFEST.txt`: source commit, toolchain revision, compiler identity,
  and SHA-256 digests for the compiler, resolved kernel configuration, and image.

The manifest is generated from the actual checked-out source and output files
inside the build job. It is intended to make separate runs comparable and to
avoid confusing a kernel-only artifact with a bootable ROM.

The build runs in a disposable CI workspace. It does not access a connected
phone or write device partitions.
