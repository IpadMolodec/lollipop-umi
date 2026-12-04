# CyanogenMod 12.1 donor archive (Nexus 5)

## Source

- Device: Nexus 5 (`hammerhead`)
- Build: CyanogenMod 12.1 Snapshot, 2015-09-01
- Archive: [cm-12.1-20150901-SNAPSHOT-YOG4PAO237-hammerhead.zip](https://archive.org/download/cyanogenmod-archive/12.1/snapshot/cm-12.1-20150901-SNAPSHOT-YOG4PAO237-hammerhead.zip)
- Archive.org collection: [cyanogenmod-archive](https://archive.org/download/cyanogenmod-archive/12.1/snapshot/)

## Intended use

This is a **reference/donor artifact only** for studying Android 5.1-era framework and system components. It is not a flashable build for Xiaomi Mi 10 (`umi`).

The Nexus 5 and Mi 10 use different SoCs, architectures, kernels, device trees, and vendor interfaces. Do not reuse the Nexus 5 boot image, kernel, device tree, or hardware-specific vendor binaries as Mi 10 components.

## Limitations

- This ZIP is a prebuilt ROM package, not the complete CyanogenMod source tree.
- It may contain compiled framework and system APK/JAR files useful for inspection, but source code must be obtained separately.
- Any extracted files must be inspected and checked for licensing and compatibility before being incorporated into this project.
- Never flash this archive to the Mi 10.

## Status

- [x] Archive URL recorded in project documentation.
- [ ] Archive downloaded and checksum verified.
- [ ] ZIP contents inspected.
- [ ] Relevant Android 5.1 components compared with the current Lollipop port.

The archive's integrity and contents have not yet been independently verified by this project.
