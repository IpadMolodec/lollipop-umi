# Legacy AOSP 5.0 build host

The validated container baseline is Ubuntu Trusty (14.04), OpenJDK 7 and
multilib support. AOSP's current legacy setup page lists Ubuntu 12.04 for
Android 5.x, while AOSP's Docker tooling describes Trusty as a compatible
container for older branches including Lollipop. The container has passed the
read-only host preflight, including JDK 7, `tools.jar`, Python 2, GNU make,
and 32-bit C/C++ link-and-run checks. The exact AOSP r1 target toolchains have
also executed and emitted ARM64/ARMv7 objects.

The product resolver and a bounded `source build/envsetup.sh; lunch
aosp_umi-eng` harness have passed. A complete AOSP source sync, generic
platform build, and full UMI product build have **not** been run.

## Build the container

From the repository root:

```sh
docker build -f build/legacy/Dockerfile -t lollipop-umi-build:trusty .
```

Open it with the repository mounted:

```sh
docker run --rm -it -v "$PWD:/work" lollipop-umi-build:trusty
```

## Validation order

Inside the container:

```sh
sh build/legacy/check-host.sh
```

Then, only after the check passes:

1. Fetch the exact `android-5.0.0_r1` source manifest.
2. Confirm `repo`, Git, Java, Python and make versions.
3. Confirm the bundled x86_64 host compiler runs and the build can produce
   32-bit x86 host tools.
4. Build a generic ARM64 AOSP target before attempting the Mi 10 product.

## Product source integration

After the exact AOSP tag has been synced, prepare the UMI product and apply its source patches with:

```sh
bash build/legacy/prepare-source.sh /path/to/aosp-5.0
```

The script copies `device/xiaomi/umi` and `hardware/xiaomi/umi`, then applies the four `frameworks/native` patches, two `frameworks/base` patches, and the Launcher2 patch. It refuses to overwrite existing device or hardware directories and recognizes patches that are already applied. It does not download the multi-gigabyte AOSP tree or start a build.

Then, inside the AOSP tree:

```sh
source build/envsetup.sh
lunch aosp_umi-eng
```

A successful `lunch` is only product-configuration validation. The complete AOSP build, kernel integration, stock boot-image inspection, and safe temporary-boot review remain separate gates.

The Android 5.0 source selects bundled x86_64 host GCC with `-m64`, and also
builds 32-bit host tools with `-m32`. A 64-bit container therefore still
needs the 32-bit development/runtime libraries.

## Limitations

- Trusty and OpenJDK 7 are end-of-life; package retrieval may fail or require
  mirror maintenance.
- The Ubuntu 14.04 / OpenJDK 7 container now builds and passes the read-only
  host preflight in GitHub Actions #9. This validates the host prerequisites,
  not the pinned AOSP source build. The full android-5.0.0_r1 build remains
  unverified.
- Full AOSP source and output require substantial disk space. Check free space
  before syncing; do not start a multi-gigabyte checkout automatically.
- The user's ARM64 Android/Termux environment is not a native host for the
  unmodified x86_64/32-bit AOSP host tools.
