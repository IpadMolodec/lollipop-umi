# Legacy AOSP 5.0 build host

The initial container baseline is Ubuntu Trusty (14.04), OpenJDK 7 and
multilib support. This follows the historical AOSP 5.x host guidance and the
AOSP Docker tooling era. The exact android-5.0.0_r1 build has **not** yet been
run in this container.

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

The Android 5.0 source selects bundled x86_64 host GCC with `-m64`, and also
builds 32-bit host tools with `-m32`. A 64-bit container therefore still
needs the 32-bit development/runtime libraries.

## Limitations

- Trusty and OpenJDK 7 are end-of-life; package retrieval may fail or require
  mirror maintenance.
- The Dockerfile is a reproducible *attempt*, not a verified successful build
  environment. Do not increase build-readiness percentages until the image
  builds and the pinned AOSP source passes the host/toolchain checks.
- Full AOSP source and output require substantial disk space. Check free space
  before syncing; do not start a multi-gigabyte checkout automatically.
- The user's ARM64 Android/Termux environment is not a native host for the
  unmodified x86_64/32-bit AOSP host tools.
