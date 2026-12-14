# Hardware HAL compatibility audit: Xiaomi Mi 10 (`umi`) and Android 5.0

Date: 2026-12-04

## Scope and evidence quality

This audit compares Android 5.0-era framework interfaces with the component names listed in a public Mi 10 vendor makefile:
https://github.com/markakash/vendor_xiaomi_umi/blob/rippa-vendor/umi-vendor.mk

The makefile is a proprietary-file copy manifest from a later Android vendor tree. It proves that the listed paths are expected by that tree, but it does not prove the binaries are from the original Android 10 stock package, nor that they are ABI-compatible with Lollipop. A later graphics audit inspected ELF metadata and dependency edges for selected vendor libraries; that still does not prove Lollipop ABI compatibility or runtime loading.

## Summary

The current Mi 10 vendor stack is not one monolithic HAL that can be copied into Lollipop. It consists of a mixture of legacy module-shaped libraries, Qualcomm extensions, and HIDL service implementations. Android 5.0 predates Treble/HIDL. Anything depending on HIDL service registration or later framework interfaces needs replacement, a compatibility service, or a separately designed adapter.

| Subsystem | Public vendor-manifest evidence | Lollipop-side requirement | Current assessment |
|---|---|---|---|
| Display | QTI composer service, composer@3.0, Xiaomi display-feature service | Legacy HWC/gralloc contract | High risk; separate graphics audit |
| Camera | `camera.qcom.so`, `com.qti.chi.override.so`, extensive CamX tuning/config files | Camera HAL 1.0 and/or HAL3.2-era interface | High risk; binary dependencies unknown |
| Audio | `audio.primary.kona.so`, QTI audio HAL extension HIDL implementation, Bluetooth audio extension | Lollipop audio HAL module API and matching audio policy | High risk; modern extensions cannot be assumed usable |
| Sensors | `sensors.qti`, sensor config JSON, Xiaomi sensor service @1.1 | Lollipop sensors HAL 1.0 or 1.3 | High risk; service model and dependencies differ |
| Radio / telephony | `qcrild`, QMI RIL libraries, many QTI radio HIDL interfaces | Legacy Android RIL interface and matching vendor modem protocol | Very high risk |
| GNSS | QTI GNSS @2.1 service and @4.0 implementation | Legacy GPS HAL interface expected by Lollipop | High risk |
| Bluetooth | QTI Bluetooth @1.0 service and vendor implementation | Lollipop Bluetooth HAL / stack contract | High risk |
| Wi-Fi | CNSS daemon, Wi-Fi display service, firmware/config files | Lollipop supplicant/HAL integration and matching kernel driver | Unknown; kernel and firmware path must be checked |
| Fingerprint | HIDL fingerprint @2.1 service | No standard Lollipop fingerprint service model equivalent | Not a first-boot priority |
| Biometrics/security | Gatekeeper @1.0, Keymaster @4.0, QSEE services | Lollipop-era gatekeeper/keymaster interfaces | Not directly reusable; defer |
| Lights / power / performance | QTI services and Xiaomi feature services | Legacy lights/power HAL interfaces | Likely requires replacement/adaptation |

## 1. Camera

The vendor manifest lists:
- `vendor/lib64/hw/camera.qcom.so`
- `vendor/lib64/hw/com.qti.chi.override.so`
- camera tuning/configuration files under `vendor/etc/camera/`
- optical stabilization firmware/config files.

Android 5.0 introduced Camera API2 and Camera HAL3.2, while retaining Camera API1 and Camera HAL1.0 compatibility. Camera API2 does not mean every device must expose the full modern feature set; a legacy hardware level can map API2 calls onto the older camera path.

That does not establish that the current Mi 10 camera binaries can run on Lollipop. Their ELF dependencies, camera metadata ABI, buffer-handle expectations, Qualcomm camera stack dependencies, and required vendor services are unknown. The camera subsystem should be postponed until Binder, gralloc, and basic display are working.

A first minimal bring-up should aim for no camera support rather than blocking the whole system on multi-camera, OIS, EIS, and vendor tuning.

## 2. Audio

The manifest lists `audio.primary.kona.so`, `sound_trigger.primary.kona.so`, QTI audio HAL extension implementations, audio configuration libraries, ACDB calibration data, and Bluetooth audio offload components.

The presence of a conventional `audio.primary.*.so` filename does not prove ABI compatibility. The implementation may call newer audio HAL methods, depend on HIDL services, or expect newer audio policy and Qualcomm extensions.

The correct first milestone is a basic Lollipop audio HAL path using a matching interface and kernel ALSA/codec routing. Advanced offload, sound-trigger, Bluetooth audio extensions, and vendor effects should be deferred.

## 3. Sensors

The manifest includes `sensors.qti`, per-sensor JSON configuration, and a Xiaomi sensor service. A Lollipop port needs the sensor HAL interface version supported by the Android 5.0 framework and matching kernel/input or sensor-hub interfaces.

The sensor config files are useful evidence of the sensor inventory, but not a usable HAL implementation by themselves. A minimal sensor HAL can be added after basic boot; batching, wake-up behavior, calibration and sensor-hub integration need separate validation.

## 4. Radio and connectivity

The manifest includes `qcrild`, QMI libraries, IMS daemons and many `vendor.qti.hardware.radio.*` interfaces. These are a later service-oriented vendor stack. Lollipop uses the older Radio Interface Layer model. The modem firmware may be independent, but the userspace control path is not a drop-in replacement.

Wi-Fi and Bluetooth also need independent checks:
- Wi-Fi: kernel driver, firmware, cfg80211/nl80211 integration, supplicant and vendor configuration.
- Bluetooth: controller transport, firmware, HCI stack and legacy HAL interface.
- GNSS: legacy GPS HAL integration and matching QMI/location services.

Do not promise calls, SMS, mobile data, Wi-Fi, Bluetooth or GPS until each path is brought up and tested separately. The initial prototype can be a no-radio diagnostic build.

## 5. Practical bring-up order

1. Kernel starts and provides logs.
2. Init and minimal userspace reach a shell.
3. Binder and servicemanager work.
4. Framebuffer/display and software-rendered UI.
5. Gralloc/EGL/GLES and hardware composition.
6. Basic audio.
7. Sensors and lights.
8. Camera.
9. Wi-Fi and Bluetooth.
10. Modem, IMS, GNSS, fingerprint and advanced vendor services.

This ordering keeps complex vendor stacks from blocking proof of the earlier boot stages.

## Sources

- Mi 10 vendor manifest: https://github.com/markakash/vendor_xiaomi_umi/blob/rippa-vendor/umi-vendor.mk
- AOSP Camera version support: https://source.android.com/docs/core/camera/versioning
- AOSP Hardware Composer: https://source.android.com/docs/core/graphics/implement-hwc
- AOSP HAL overview: https://source.android.com/docs/core/architecture/hal
- AOSP sensors stack: https://source.android.com/docs/core/interaction/sensors/sensor-stack
- AOSP sensor HAL versioning: https://source.android.com/docs/core/interaction/sensors/versioning

## Conclusion

The vendor manifest gives us a useful inventory of the Mi 10's proprietary components, but most high-level services are from a much newer Android architecture. Reusing the exact modern blobs on Android 5.0 is unproven and likely to require substantial adaptation. The realistic plan is to build the Lollipop framework with minimal or placeholder HALs first, then bring up hardware functions one subsystem at a time.

No image has been built and no device partition has been modified.
