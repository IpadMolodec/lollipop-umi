# Mi 10 display bring-up: Android 5.0 on the 4.19 Qualcomm MDSS stack

Date: 2026-12-04

## Result of this investigation

The target kernel tree contains two Qualcomm display implementations:

- Legacy framebuffer/MDSS: `drivers/video/fbdev/msm/mdss_dsi_panel.c`
- Newer DRM/SDE/DSI: `techpack/display/msm/dsi/dsi_panel.c`

The Kona display config fragment `techpack/display/config/konadisp.conf` explicitly enables `CONFIG_DRM_MSM`, `CONFIG_DRM_MSM_SDE` and `CONFIG_DRM_MSM_DSI`. The old framebuffer MDSS source exists, but its presence alone does not prove that it is enabled or suitable for SM8250. Current evidence points first to the **DRM/SDE/DSI path**, subject to confirmation in the final merged `.config`. Android 5.0 still needs a compatible userspace presentation path, likely via a verified fbdev interface or a separately implemented adapter.

Kernel source inspected:
https://github.com/xiaomi-sm8250-devs/android_kernel_xiaomi_sm8250/tree/f3d39dae3253e7f8bb623eb83a146088f3174148/drivers/video/fbdev/msm

## What the 4.19 kernel already implements

### DSI command parser

In `mdss_dsi_cmd.h`, `struct dsi_ctrl_hdr` is packed and contains:

- dtype
- last
- virtual channel
- ACK flag
- wait in milliseconds
- 16-bit payload length

The legacy parser in `mdss_dsi_panel.c` reads `qcom,mdss-dsi-on-command`, advances by the packed header size and payload length, and rejects a malformed trailing fragment. It does not use `last` as the end-of-list marker.

The newer `techpack/display/msm/dsi/dsi_panel.c` also parses Qualcomm `qcom,mdss-dsi-*` command properties through `dsi_panel_parse_cmd_sets_sub()` and reserves a PPS command set for dynamic generation. It parses DSC settings from `qcom,compression-mode = "dsc"` and the `qcom,mdss-dsc-*` properties. This is the more relevant parser if the Kona DRM config is the selected build path.

This command-stream format is also documented by the same-device Mi 10 mainline bring-up reference. That reference reports a 652-byte, 59-packet CSOT panel init sequence. The sequence contains ordinary DCS writes; it does not contain a DSC PPS packet.

### DSC

The downstream panel code contains:

- `mdss_dsi_parse_dsc_version()`
- `mdss_dsi_parse_dsc_params()`
- `mdss_dsi_panel_dsc_pps_send()`

The parser reads the Qualcomm properties for DSC version, slice geometry, slices per packet, bits per component and bits per pixel. The PPS helper builds the PPS from the parsed DSC structure and sends it as `DTYPE_PPS`.

For the CSOT J2 MP panel documented by the mainline reference, the recorded values are:

| Parameter | Value |
|---|---:|
| Resolution | 1080 × 2340 |
| DSI mode | Command mode |
| DSI lanes | 4 |
| Refresh mode | 60 Hz baseline; 90 Hz also documented |
| DSC version | 1.1 |
| Slice width | 540 px |
| Slice height | 12 px |
| Slices per packet | 2 |
| Bits per component | 8 |
| Bits per pixel | 8 |
| DSI clock reported by reference | 682 MHz |
| Backlight | DCS command, range 1–2047 |

These are reference values for one CSOT panel variant, **not yet confirmed as the panel fitted to every Mi 10**.

## Qualcomm Device Tree properties expected by the 4.19 parser

The source-level scan of `mdss_dsi_panel.c` found these parser-facing properties. This list is a mapping checklist, not a finished DTS node:

| Purpose | 4.19 Qualcomm property |
|---|---|
| Panel mode / pixel depth | `qcom,mdss-dsi-panel-type`, `qcom,mdss-dsi-bpp` |
| Resolution and timings | `qcom,mdss-dsi-panel-width`, `qcom,mdss-dsi-panel-height`, `qcom,mdss-dsi-h-front-porch`, `qcom,mdss-dsi-h-back-porch`, `qcom,mdss-dsi-h-pulse-width`, `qcom,mdss-dsi-v-front-porch`, `qcom,mdss-dsi-v-back-porch`, `qcom,mdss-dsi-v-pulse-width` |
| Pixel clock / refresh | `qcom,mdss-dsi-panel-framerate`, `qcom,mdss-dsi-panel-clockrate` |
| DSI lanes / traffic | `qcom,mdss-dsi-lane-0-state` through `qcom,mdss-dsi-lane-3-state`, `qcom,mdss-dsi-traffic-mode` |
| Panel init / shutdown | `qcom,mdss-dsi-on-command`, `qcom,mdss-dsi-on-command-state`, `qcom,mdss-dsi-off-command`, `qcom,mdss-dsi-off-command-state` |
| DSC | `qcom,mdss-dsc-version`, `qcom,mdss-dsc-slice-height`, `qcom,mdss-dsc-slice-width`, `qcom,mdss-dsc-slice-per-pkt`, `qcom,mdss-dsc-bit-per-component`, `qcom,mdss-dsc-bit-per-pixel`, `qcom,mdss-dsc-block-prediction-enable` |
| DCS brightness | `qcom,mdss-dsi-bl-pmic-control-type`, `qcom,mdss-dsi-bl-min-level`, `qcom,mdss-dsi-bl-max-level` |
| Physical size | `qcom,mdss-pan-physical-width-dimension`, `qcom,mdss-pan-physical-height-dimension` |
| TE / memory-write commands | `qcom,mdss-dsi-te-check-enable`, `qcom,mdss-dsi-te-dcs-command`, `qcom,mdss-dsi-wr-mem-start`, `qcom,mdss-dsi-wr-mem-continue` |

The parser also reads panel reset sequencing, PHY timing bytes, clock pre/post values, and other host settings. Their exact values and whether they are mandatory must be taken from the target phone's matching stock DTB and checked against the selected 4.19 code path. Do not populate them from the CSOT reference alone.

The 4.19 parser has explicit DSC constraints: the panel width must divide evenly by the slice width; for a single DSC encoder it allows at most two slices across the interface; `slice-per-pkt` must be either one or the total number of slices. For the documented CSOT reference, 1080 / 540 = 2 and `slice-per-pkt = 2` satisfy those arithmetic checks. This is not a runtime proof that the full panel configuration works.

## Panel-variant uncertainty

The same-device reference documents at least two panel families:

- CSOT vendor code 42, including `j2_mp_42_02_0b`
- Samsung vendor code 38, including `j2_38_0c_0a`

The reference test handset used the CSOT `j2_mp_42_02_0b` panel. The panel fitted to the target handset for this project has not yet been identified from its own live DTB / boot arguments. Do not select the CSOT timings or command sequence until that identity is confirmed.

Reference:
https://github.com/colorgarden/umi-mainline
https://github.com/colorgarden/umi-mainline/blob/0037f5f22e49146472a8032d56d679219d58b2de/docs/DISPLAY.md

## Which display implementation should be selected

The Kona config fragment explicitly enables the DRM/SDE/DSI stack. The `kona-perf_defconfig` inspected by itself does not contain explicit `FB_MSM` or `DRM_MSM` selections, so the final merged configuration must be checked rather than inferred from the defconfig alone.

The old `drivers/video/fbdev/msm/` path is not automatically the right choice merely because it exposes a framebuffer API. Its Kconfig and platform support must be validated for SM8250 before enabling it. The newer `techpack/display/msm/dsi/` path is the leading kernel candidate because it is selected by the Kona display fragment and contains a DSI panel parser plus DSC support.

The userspace boundary is separate: Android 5.0 expects legacy gralloc/framebuffer/HWC interfaces, not the modern Composer HIDL service. We must verify whether the selected DRM path exposes a usable `/dev/graphics/fb0`/fbdev emulation device. If not, a small DRM-to-legacy userspace adapter or another explicit presentation path is required. Do not assume it exists.

## Concrete next implementation steps

1. **Identify the target panel variant** from the target phone's own stock DTB / boot arguments. Keep CSOT and Samsung variants separate.
2. Trace the selected kernel defconfig and Makefiles to determine which MDSS implementation is enabled for the actual 4.19 target.
3. Trace the exact panel node consumed by that implementation and map its required Qualcomm DT properties. Do not copy the mainline reference's custom `xiaomi,*` properties directly: the 4.19 parser expects Qualcomm `qcom,mdss-*` properties.
4. Build a minimal panel DTS include using the matching stock panel data: mode, timings, lane configuration, PHY timing bytes, reset/TE wiring, DCS on/off commands, backlight and DSC parameters.
5. Check the downstream parser's error paths and the DSC calculations against the panel data. In particular, verify that 1080 is divisible by the configured 540-pixel slice width and that the selected encoder/slice-per-packet values satisfy the parser's constraints.
6. Keep the first display test isolated: no Android graphics blobs, no HWC, no GPU acceleration claim. First prove kernel panel/MDSS registration and a stable framebuffer.
7. Only after a stable framebuffer exists, connect the CPU framebuffer/gralloc prototype to the Lollipop SurfaceFlinger path.

## Safety and validation constraints

- Do not set PMIC/regulator voltages from guessed panel values.
- Do not copy a panel init sequence from another handset until its panel ID matches.
- Do not assume the bootloader's inherited panel state proves the Linux driver can cold-initialize the panel.
- Do not add a panel node to the active product until its DT dependencies and reset/power handling are audited.
- No partition writes are part of this work.

## Verified vs. not verified

**Verified by source inspection:**
- The 4.19 kernel source contains the legacy MDSS DSI command parser.
- Its packed command header is seven bytes.
- The parser consumes commands by payload length.
- The source contains DSC parameter parsing and PPS generation/sending.
- A separate same-device mainline project documents a working Mi 10 display path and a CSOT panel variant.

**Not verified:**
- Which panel variant is fitted to the target handset.
- Which of the two kernel display stacks is enabled in the final merged config.
- Whether the panel DTS node is complete for this exact device tree.
- Whether the MDSS path compiles with the project's selected config.
- Whether the kernel can initialize the panel or expose a framebuffer.
- Whether Android 5.0 can use the resulting framebuffer through the current gralloc prototype.

No kernel or ROM image has been built or booted as part of this investigation.

## Updated stack-selection finding

The inspected `techpack/display/config/konadisp.conf` sets `CONFIG_DRM_MSM=y`, `CONFIG_DRM_MSM_SDE=y`, `CONFIG_DRM_MSM_DSI=y` and `CONFIG_SYNC_FILE=y`. The Kona defconfig alone does not state either `FB_MSM` or `DRM_MSM`; the build's fragment merge determines the final result. The next kernel-side check is to reproduce the exact fragment merge and inspect the resulting `.config`, including `CONFIG_DRM_FBDEV_EMULATION` and any `FB_MSM_MDSS` selections. Until then, DRM/SDE is the leading candidate, not a confirmed active driver.

The newer DSI parser is not interchangeable with the older fbdev MDSS parser, even though many Qualcomm DT property names overlap. Keep their kernel configuration, panel parsing and userspace presentation assumptions separate.


## fbdev compatibility: concrete missing Kconfig option

The Kona path is selected by `CONFIG_ARCH_KONA=y` in `kona-perf_defconfig`. Under that condition, `techpack/display/Makefile` includes both `konadisp.conf` and `konadispconf.h`. These force-enable the Qualcomm DRM/SDE/DSI implementation for this vendor kernel build.

The source also contains `techpack/display/msm/msm_fbdev.c`. Its Makefile entry is conditional:

```make
obj-$(CONFIG_DRM_FBDEV_EMULATION) += msm_fbdev.o
```

The generic Kconfig definition in `drivers/gpu/drm/Kconfig` says `DRM_FBDEV_EMULATION` depends on DRM and defaults to `n`. When enabled through Kconfig, it selects `DRM_KMS_HELPER` and `DRM_KMS_FB_HELPER`; the latter selects the framebuffer core and required fb helper operations. Neither `konadisp.conf` nor `konadispconf.h` currently enables `DRM_FBDEV_EMULATION`.

The kernel patch at `patches/kernel/0001-enable-drm-fbdev-emulation.patch` now adds `CONFIG_DRM_FBDEV_EMULATION=y` immediately after `CONFIG_DRM=y` in both `arch/arm64/configs/vendor/kona-perf_defconfig` and `arch/arm64/configs/vendor/kona_defconfig`. This is the cleaner route because Kconfig can resolve the helper dependencies, rather than manually defining only the top-level preprocessor macro.

**Validation status:** CI #82 applied the patch to the exact `kona-perf_defconfig`; CI #83 applied it successfully to both `kona-perf_defconfig` and `kona_defconfig` and verified the conditional MSM fbdev build/init path. The full CI #83 run later failed in the separate libagl compile check because its source list included a non-existent `copybit.cpp`; that entry has been removed in commit `19ae6e4`, and CI #84 is checking the corrected source list. `olddefconfig` has not been run, and the final merged `.config` has not been inspected. The next kernel-side verification is that the resolved config contains `CONFIG_DRM_FBDEV_EMULATION=y`, `CONFIG_DRM_KMS_HELPER=y`, `CONFIG_DRM_KMS_FB_HELPER=y`, and the required `CONFIG_FB*` helper symbols, followed by a kernel build and registration check.

Even if this succeeds, it only provides a kernel fbdev compatibility layer. It does not by itself provide the Android 5.0 gralloc/HWC userspace interface or prove that the display panel can be initialized.


## fbdev initialization path: call-site audit

The follow-up trace confirms that the selected Kona build path has an actual kernel-side fbdev implementation, not merely a source file that happens to exist:

1. The top-level kernel Makefile includes `techpack/`; `techpack/display/Makefile` includes the Kona fragment when `CONFIG_ARCH_KONA=y`, then descends into `techpack/display/msm/`.
2. `techpack/display/msm/Makefile` compiles `msm_fbdev.o` only when `CONFIG_DRM_FBDEV_EMULATION=y`.
3. `techpack/display/msm/msm_drv.c` defines the `fbdev` module parameter as true by default under that config symbol. After `drm_dev_register()` and `drm_mode_config_reset()`, it calls `msm_fbdev_init()` when fbdev emulation is compiled in and the parameter remains enabled.
4. `msm_fbdev_init()` prepares the DRM fb helper, initializes it, adds all connectors and calls `drm_fb_helper_initial_config()`.
5. The `msm_fbdev_create()` callback allocates an MSM framebuffer, maps its GEM object, and fills the fbdev `fb_info` fields including `screen_base`, `smem_start` and `smem_len`.

The exact `drivers/gpu/drm/Kconfig` in the inspected kernel defines `DRM_FBDEV_EMULATION` with `default n`. The Kona fragment does not set it, and the target `kona-perf_defconfig` does not already contain it. Therefore the proposed explicit defconfig line is justified: without it, the conditional object and the call site are compiled out.

**Remaining distinction:** this proves the kernel has a code path intended to register fbdev when the option is enabled. It does not prove that the target panel binds successfully, that `drm_fb_helper_initial_config()` succeeds on this hardware, or that Android init exposes the resulting node at the path expected by Lollipop. The exact final `.config`, build, boot log and device node are still unverified.


## Xiaomi Mi 10 panel-selection audit

The Kona display DTS includes both Xiaomi J2 panel families:

- CSOT/Huaxing: `dsi_j2_mp_42_02_0b_dsc_cmd` and related `42_02_0b` variants.
- Samsung: `dsi_j2_38_0c_0a_dsc_cmd` and related `38_0c_0a` variants.

The panel definitions are real and include 1080x2340 command-mode DSC timings. The CSOT MP definition includes 60/90 Hz timing entries and DSC 1.1 parameters (540x12 slices, two slices per packet, 8bpc, 8bpp). The Samsung J2 definition is a separate profile; its DSC slice height and DSI command sequence differ, so the two profiles must not be interchanged.

Important selection behavior from `techpack/display/msm/dsi/dsi_display.c`:

- If the boot display parameter `msm_drm.dsi_display0` is set, the driver parses the panel node name before the colon and finds that node below the MDP node. The source comment explicitly says the name must match the UEFI name index.
- If that boot parameter is absent, the driver falls back to the device-tree `qcom,dsi-default-panel` phandle.
- In the generic `kona-sde-display.dtsi`, the primary display default points to `dsi_sw43404_amoled_cmd`, not either of the Xiaomi J2 panels.
- Both J2 families appear in the `msm_notifier` panel list, but that list is not the primary display default and does not by itself select a panel.

Therefore the source tree contains candidate panel descriptions, but the exact target panel and the UEFI-provided panel selection are not established from source alone. Before building a target DTB, we must inspect the stock Mi 10 DTB/DTBO and boot command line (or equivalent vendor boot configuration) and identify the actual panel node. Do not force the CSOT profile just because a mainline reference device used it.

This audit is source inspection only. No DTB was built and no panel was tested on the phone.


## Cross-check of both Xiaomi J2 panel profiles (2026-12-04)

The actual Kona DTS sources were fetched at kernel ref `f3d39dae3253e7f8bb623eb83a146088f3174148` and compared, rather than relying only on the mainline reference.

- `kona-sde-display.dtsi` includes both `dsi-panel-j2-38-0c-0a-dsc-cmd.dtsi` (Samsung family) and `dsi-panel-j2-mp-42-02-0b-dsc-cmd.dtsi` (CSOT family).
- The primary `&sde_dsi` node in that generic DTS still defaults to `&dsi_sw43404_amoled_cmd`.
- The J2 nodes are also listed under `msm_notifier.panel`, but that list is not the `qcom,dsi-default-panel` selection.
- `xiaomi-sm8250-common.dtsi` includes `kona-sde-display.dtsi` and contains Xiaomi-specific overrides for the CSOT MP node, including a VCI supply reference. It does not establish that this CSOT node is the active panel on every device using the common DTS.
- Both fetched J2 panel nodes report 1080x2340 command-mode panels, 60 Hz base timing and a 682 MHz panel clock in the initial timing entry. Their reset sequences and DCS initialization streams differ. They must remain separate profiles.
- The Samsung profile's initial timing has reset sequence `<0 1>, <1 6>`; the CSOT MP profile has `<1 1>, <0 1>, <1 10>`. This alone is enough to reject copying one node wholesale over the other.

The source tree therefore confirms that both candidate profiles exist and are wired into the common Kona DTS, but it does **not** identify the panel in the target handset. The generic default still points elsewhere, and the Xiaomi J2 profile list is not proof of selection. The target's own stock DTB/DTBO or bootloader display argument remains required before creating an active panel override.

### Next concrete gate

1. Obtain the target handset's stock DTB/DTBO (from its matching stock boot/vendor_boot/dtbo package).
2. Inspect the active display node, panel phandle, and any boot argument beginning `msm_drm.dsi_display0=`.
3. Match the panel name to one exact DTS node.
4. Only then derive a minimal target overlay and validate it with the same kernel's dtc/build rules.

No target DTB has been extracted, no overlay has been written, and no panel selection is confirmed. No voltage or panel-init values should be guessed.


## External same-device panel research (2026-12-04)

Two independent Mi 10 (umi) projects provide useful panel evidence, but neither identifies the panel in this target handset:

- colorgarden/umi-mainline reports a tested Mi 10 with CSOT j2_mp_42_02_0b. Its documented boot command line selects that exact node using msm_drm.dsi_display0=qcom,mdss_dsi_j2_mp_42_02_0b_dsc_cmd. The project also documents Samsung J2 variants and a larger set of vendor panel variants. This is a confirmed reference-device result, not proof about our handset.
- misaka-link/umi-linux independently states its image is for CSOT-panel Mi 10 units and requires a different sms DTS for Samsung-panel units. This reinforces that panel variants are a real hardware split, not merely alternative names in the kernel source.
- The mainline project extracts timing, DSC and DCS command data from its own downstream DTB and generates a panel DTS from that data. Its documented CSOT profile uses 1080x2340 command mode, DSC 1.1, 540x12 slices, 8bpc/8bpp and four DSI lanes. These values are reference data only; do not transplant them into the 4.19 target without matching the target's active panel node.

Useful external references:
- https://github.com/colorgarden/umi-mainline
- https://github.com/colorgarden/umi-mainline/blob/main/docs/DISPLAY.md
- https://github.com/misaka-link/umi-linux

### Implication for this port

The exact stock/live FDT is now the sole blocker for choosing the active panel profile. A generic Kona DTS, another Mi 10's command line, or a CSOT/Samsung prevalence assumption is insufficient. Once the target FDT is available, record the selected panel name and source blob hash, then generate only that one panel node. Keep the 4.19 vendor DSI command format and 4.19 DSC implementation as the compatibility baseline; do not copy the mainline 6.x panel driver into this kernel.

No target FDT has been acquired, no panel node has been generated, and no display code has been built.
