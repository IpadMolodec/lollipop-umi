#!/bin/sh
# Reproducible, device-independent build probe for Xiaomi's published Mi 10 kernel.
# This builds only the kernel Image in a disposable CI workspace. It never
# interacts with a phone and does not assemble or flash an Android boot image.
set -eu

KERNEL_REPO=https://github.com/MiCode/Xiaomi_Kernel_OpenSource.git
KERNEL_COMMIT=db67ca6001320efc1f945c270635434fc403a9d4
TOOLCHAIN_REPO=https://android.googlesource.com/platform/prebuilts/gcc/linux-x86/aarch64/aarch64-linux-android-4.9
TOOLCHAIN_TAG=android-5.0.0_r1
PROFILE=${1:-baseline}
case "$PROFILE" in
    baseline|debugfs|debug-info) ;;
    *) echo "Unknown kernel profile: $PROFILE"; exit 2 ;;
esac
BUILD_JOBS=${BUILD_JOBS:-2}
case "$BUILD_JOBS" in
    ''|*[!0-9]*) echo "BUILD_JOBS must be a positive integer"; exit 2 ;;
esac
[ "$BUILD_JOBS" -gt 0 ] || { echo "BUILD_JOBS must be greater than zero"; exit 2; }
KERNEL_LOCALVERSION="-ci-$PROFILE"
ROOT="/tmp/lollipop-umi-kernel-probe-$PROFILE"
KERNEL="$ROOT/kernel"
TOOLCHAIN="$ROOT/aarch64-gcc"

rm -rf "$ROOT"
mkdir -p "$ROOT"

git init "$KERNEL"
git -C "$KERNEL" remote add origin "$KERNEL_REPO"
git -C "$KERNEL" fetch --depth 1 origin "$KERNEL_COMMIT"
git -C "$KERNEL" checkout --detach FETCH_HEAD
ACTUAL=$(git -C "$KERNEL" rev-parse HEAD)
[ "$ACTUAL" = "$KERNEL_COMMIT" ] || {
    echo "Unexpected kernel revision: $ACTUAL"
    exit 1
}
printf 'Kernel revision: %s\n' "$ACTUAL"

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO_ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/../.." && pwd)
FBDEV_PATCH="$REPO_ROOT/patches/kernel/0002-enable-fbdev-emulation-umi-defconfig.patch"
test -s "$FBDEV_PATCH"
git -C "$KERNEL" apply --check "$FBDEV_PATCH"
git -C "$KERNEL" apply "$FBDEV_PATCH"
git -C "$KERNEL" diff --check
grep -Fq 'CONFIG_DRM_FBDEV_EMULATION=y' "$KERNEL/arch/arm64/configs/umi_user_defconfig"
grep -Fq 'CONFIG_DRM_FBDEV_EMULATION=y' "$KERNEL/arch/arm64/configs/vendor/umi_user_defconfig"
grep -Fq 'priv->fbdev = msm_fbdev_init(ddev);' "$KERNEL/techpack/display/msm/msm_drv.c"
grep -Fq 'export CONFIG_DRM_MSM=y' "$KERNEL/techpack/display/config/konadisp.conf"

# Apply narrow, deterministic GCC format/prototype fixes. Keep warning checks enabled.
python - "$KERNEL" <<'PY'
import os
import sys

root = sys.argv[1]
patches = [
    ("arch/arm64/kernel/hwconf_manager.c",
     "static char *hw_item_dump()",
     "static char *hw_item_dump(void)"),
    ("kernel/sched/walt.h",
     "static int in_sched_bug;",
     "static int in_sched_bug __maybe_unused;"),
    ("kernel/sched/walt.c",
     "\t\t\tp->ravg.curr_window_cpu[task_cpu]);",
     "\t\t\t(unsigned long long)p->ravg.curr_window_cpu[task_cpu]);"),
    ("kernel/sched/walt.c",
     "\t\t\tp->ravg.prev_window_cpu[task_cpu]);",
     "\t\t\t(unsigned long long)p->ravg.prev_window_cpu[task_cpu]);"),
    ("kernel/sched/walt.c",
     "\t\t\t\tp->ravg.curr_window_cpu[cpu]);",
     "\t\t\t\t(unsigned long long)p->ravg.curr_window_cpu[cpu]);"),
    ("kernel/sched/walt.c",
     "\t\t\t\tp->ravg.prev_window_cpu[cpu]);",
     "\t\t\t\t(unsigned long long)p->ravg.prev_window_cpu[cpu]);"),
    ("kernel/sched/walt.c",
     "\t\t\t\tp->ravg.curr_window);",
     "\t\t\t\t(unsigned long long)p->ravg.curr_window);"),
    ("kernel/sched/walt.c",
     "\t\t\t\tp->ravg.prev_window);",
     "\t\t\t\t(unsigned long long)p->ravg.prev_window);"),
    ("kernel/sched/walt.h",
     'printk_deferred("Time last window changed=%lu\\n",\n\t\t\tsched_ravg_window_change_time);',
     'printk_deferred("Time last window changed=%llu\\n",\n\t\t\t(unsigned long long)sched_ravg_window_change_time);'),
    ("kernel/sched/walt.h",
     '#define SCHED_PRINT(arg)        printk_deferred("%s=%llu", #arg, arg)',
     '#define SCHED_PRINT(arg)        printk_deferred("%s=%llu", #arg, (unsigned long long)(arg))'),
    ("kernel/sched/walt.c",
     '"ALERT: changing window size from %u to %u at %lu\\n",\n\t\t\t\t\tsched_ravg_window,\n\t\t\t\t\tnew_sched_ravg_window,\n\t\t\t\t\tsched_ravg_window_change_time);',
     '"ALERT: changing window size from %u to %u at %llu\\n",\n\t\t\t\t\tsched_ravg_window,\n\t\t\t\t\tnew_sched_ravg_window,\n\t\t\t\t\t(unsigned long long)sched_ravg_window_change_time);'),
    ("kernel/taskstats.c",
     "}\n#elif\nstatic void sysstats_fill_zoneinfo",
     "}\n#else\nstatic void sysstats_fill_zoneinfo"),
    ("drivers/block/vs_block_client.c",
     "\tint id;\n\tint ret;",
     "\tint ret;"),
    ("drivers/block/vs_block_client.c",
     "ida_alloc_range(&vs_block_ida, 0, id, GFP_KERNEL);",
     "ida_alloc_range(&vs_block_ida, 0, INT_MAX, GFP_KERNEL);"),
    ("drivers/block/vs_block_client.c",
     "\treturn id;",
     "\treturn ret;"),
    ("include/trace/events/psi.h",
     '"State: %d Threshold: %#llu ns"',
     '"State: %d Threshold: %llu ns"'),
    ("drivers/char/diag/diag_memorydevice.c",
     "\tunsigned long flags, flags_sec;",
     "\tunsigned long flags, flags_sec = 0;"),
    ("drivers/char/diag/diag_masks.c",
     "\tstruct diag_event_mask_config_sub_t *req_sub;",
     "\tstruct diag_event_mask_config_sub_t *req_sub = NULL;"),
    ("drivers/bus/mhi/core/mhi_internal.h",
     "#define MHI_BW_SCALE_SETUP(er_index) ((MHI_BW_SCALE_CHAN_DB << \\\n\tBW_SCALE_CFG_CHAN_DB_ID_SHIFT) & BW_SCALE_CFG_CHAN_DB_ID_MASK | \\\n\t(1 << BW_SCALE_CFG_ENABLED_SHIFT) & BW_SCALE_CFG_ENABLED_MASK | \\\n\t((er_index) << BW_SCALE_CFG_ER_ID_SHIFT) & BW_SCALE_CFG_ER_ID_MASK)",
     "#define MHI_BW_SCALE_SETUP(er_index) (((MHI_BW_SCALE_CHAN_DB << \\\n\tBW_SCALE_CFG_CHAN_DB_ID_SHIFT) & BW_SCALE_CFG_CHAN_DB_ID_MASK) | \\\n\t((1 << BW_SCALE_CFG_ENABLED_SHIFT) & BW_SCALE_CFG_ENABLED_MASK) | \\\n\t(((er_index) << BW_SCALE_CFG_ER_ID_SHIFT) & BW_SCALE_CFG_ER_ID_MASK))"),
    ("drivers/bus/mhi/controllers/mhi_arch_qcom.c",
     '"%6u.%06lu 0x%llx",\n\t\t\t       REMOTE_TICKS_TO_SEC(remote_time),\n\t\t\t       REMOTE_TIME_REMAINDER_US(remote_time),\n\t\t\t       remote_time);',
     '"%6llu.%06llu 0x%llx",\n\t\t\t       (unsigned long long)REMOTE_TICKS_TO_SEC(remote_time),\n\t\t\t       (unsigned long long)REMOTE_TIME_REMAINDER_US(remote_time),\n\t\t\t       (unsigned long long)remote_time);'),
    ("include/trace/events/sched.h",
     '	TP_printk("pid=%d comm=%s util=%lu prev_cpu=%d prev_energy=%llu eval_cpu=%d eval_energy=%llu best_energy_cpu=%d best_energy=%llu",',
     '	TP_printk("pid=%d comm=%s util=%lu prev_cpu=%d prev_energy=%lu eval_cpu=%d eval_energy=%lu best_energy_cpu=%d best_energy=%lu",'),
    ("mm/cma_debug.c",
     'DEFINE_SIMPLE_ATTRIBUTE(cma_debugfs_fops, cma_debugfs_get, NULL, "0x%lx\\n");',
     'DEFINE_SIMPLE_ATTRIBUTE(cma_debugfs_fops, cma_debugfs_get, NULL, "0x%llx\\n");'),
    ("drivers/char/adsprpc.c",
     '"sent pkt %pK (sz %d): ctx 0x%llx, handle 0x%x, sc 0x%x (rpmsg err %d)",',
     '"sent pkt %pK (sz %lu): ctx 0x%llx, handle 0x%x, sc 0x%x (rpmsg err %d)",'),
    ("drivers/char/adsprpc.c",
     "\t\t(void *)msg, sizeof(*msg),",
     "\t\t(void *)msg, (unsigned long)sizeof(*msg),"),
    ("drivers/char/diag/diagfwd_mhi.c",
     '"diag: Cannot write to MHI channel %s, len %d, err: %d\\n",',
     '"%s: diag: Cannot write to MHI channel %s, len %d, err: %d\\n",'),
    ("techpack/camera/drivers/cam_icp/icp_hw/icp_hw_mgr/cam_icp_hw_mgr.c",
     '"Invalid offset, i: %d offset: %u len: %zu size: %zu",',
     '"Invalid offset, i: %d offset: %u len: %zu size: %u",'),
    ("drivers/clk/qcom/debugcc-kona.c",
     '"Unable to register %s, err:(%d)\\n",',
     '"Unable to register %s, err:(%ld)\\n",'),
    ("techpack/display/msm/dp/dp_usbpd.c",
     'DP_DEBUG("peer_usb_comm: %d\\n");',
     'DP_DEBUG("peer_usb_comm: %d\\n", peer_usb_comm);'),
    ("techpack/camera/drivers/cam_cpas/cam_cpas_hw.c",
     '"index Invalid: %d", path_data_type',
     '"index Invalid: %d", *path_data_type'),
    ("techpack/camera/drivers/cam_cpas/cam_cpas_soc.c",
     '"index Invalid: %d", path_data_type',
     '"index Invalid: %d", *path_data_type'),
    ("techpack/camera/drivers/cam_cust/cam_custom_hw_mgr/cam_custom_hw_mgr.c",
     '"Custom csid acquire failed rc %d");',
     '"Custom csid acquire failed rc %d", rc);'),
    ("drivers/char/adsprpc.c",
     '"adsprpc: %s: SSR notifier register failed for %s with err %d\\n",',
     '"adsprpc: %s: SSR notifier register failed for %s with err %ld\\n",'),
    ("drivers/char/adsprpc.c",
     '"adsprpc: Error: %s: wakeup_source_register failed with err %d\\n",',
     '"adsprpc: Error: %s: wakeup_source_register failed with err %ld\\n",'),
    ("drivers/misc/Kconfig",
     "config MOTOR_DRV8846\n",
     "config MOTOR_DRV8846\n\tbool\n"),
    ("drivers/misc/Kconfig",
     "config HALL_AKM09970\n",
     "config HALL_AKM09970\n\tbool\n"),
    ("drivers/irqchip/qcom-pdc.c",
     'ipc_log_string(pdc_ipc_log, "PIN=%d enable=%d", d->hwirq, on);',
     'ipc_log_string(pdc_ipc_log, "PIN=%lu enable=%d", d->hwirq, on);'),
    ("drivers/irqchip/qcom-pdc.c",
     'ipc_log_string(pdc_ipc_log, "PIN=%d mask", d->hwirq);',
     'ipc_log_string(pdc_ipc_log, "PIN=%lu mask", d->hwirq);'),
    ("drivers/irqchip/qcom-pdc.c",
     'ipc_log_string(pdc_ipc_log, "PIN=%d unmask", d->hwirq);',
     'ipc_log_string(pdc_ipc_log, "PIN=%lu unmask", d->hwirq);'),
    ("drivers/irqchip/qcom-pdc.c",
     '"SPI config: GIC-SPI=%d (reg=%d,bit=%d) val=%d",',
     '"SPI config: GIC-SPI=%d (reg=%u,bit=%d) val=%u",'),
    ("drivers/irqchip/qcom-pdc.c",
     '"Set type: PIN=%d pdc_type=%d gic_type=%d",',
     '"Set type: PIN=%d pdc_type=%d gic_type=%u",'),
    ("drivers/irqchip/qcom-pdc.c",
     '"Alloc: PIN=%d GIC-SPI=%d",',
     '"Alloc: PIN=%lu GIC-SPI=%lu",'),
    ("drivers/irqchip/qcom-pdc.c",
     '"GPIO alloc: PIN=%d GIC-SPI=%d",',
     '"GPIO alloc: PIN=%lu GIC-SPI=%lu",'),
    ("drivers/devfreq/arm-memlat-mon.c",
     '"Mon CPUs must be a subset of cpu_grp CPUs. mon=%*pbl cpu_grp=%*pbl\\n",\n\t\t\t\tmon->cpus, cpu_grp->cpus);',
     '"Mon CPUs must be a subset of cpu_grp CPUs. mon=%*pbl cpu_grp=%*pbl\\n",\n\t\t\t\tcpumask_pr_args(&mon->cpus), cpumask_pr_args(&cpu_grp->cpus));'),
    ("drivers/cpufreq/cpu-boost.c",
     'show_one(sched_boost_on_powerkey_input);\nstore_one(sched_boost_on_powerkey_input);',
     '''static ssize_t store_sched_boost_on_powerkey_input(
\tstruct kobject *kobj, struct kobj_attribute *attr,
\tconst char *buf, size_t count)
{
\tbool value;
\tint ret = kstrtobool(buf, &value);

\tif (ret)
\t\treturn ret;
\tsched_boost_on_powerkey_input = value;
\treturn count;
}
show_one(sched_boost_on_powerkey_input);'''),
    ("techpack/display/pll/pll_trace.h",
     "#define TRACE_INCLUDE_PATH .",
     "#define TRACE_INCLUDE_PATH ../../techpack/display/pll"),
    ("drivers/hid/hid-trace.h",
     "#define TRACE_INCLUDE_PATH .",
     "#define TRACE_INCLUDE_PATH ../../drivers/hid"),
    ("drivers/hid/hid-qvr.c",
     'pr_err("%s: alloc_chrdev_region failed\\n");',
     'pr_err("%s: alloc_chrdev_region failed\\n", __func__);'),
    ("drivers/hid/hid-qvr.c",
     'pr_err("%s: cdev_add failed\\n");',
     'pr_err("%s: cdev_add failed\\n", __func__);'),
    ("drivers/hwtracing/coresight/coresight-byte-cntr.c",
     '"Drop data, offset = %d, len = %d\\n",',
     '"Drop data, offset = %ld, len = %zu\\n",'),
    ("drivers/hwtracing/coresight/coresight-byte-cntr.c",
     '"Drop data, offset = %d, seq = %d, irq = %d\\n",',
     '"Drop data, offset = %ld, seq = %d, irq = %d\\n",'),
    ("drivers/input/fingerprint/fpc_fod/fpc1020_platform_tee.c",
     'dev_info(dev, "regulator p_2v9_vreg is %d\\n", p_2v9_vreg);',
     'dev_info(dev, "regulator p_2v9_vreg is %p\\n", p_2v9_vreg);'),
    ("drivers/i3c/master/i3c-master-qcom-geni.c",
     '"Error creating a generic IBI pool %d\\n",' ,
     '"Error creating a generic IBI pool %ld\\n",' ),
    ("drivers/i3c/master/i3c-master-qcom-geni.c",
     '"ibi.num_slots ran out %d: %d\\n", i, gi3c->ibi.num_slots);' ,
     '"ibi.num_slots ran out %lu: %u\\n", i, gi3c->ibi.num_slots);' ),
    ("drivers/hwtracing/coresight/coresight-csr.c",
     '"%#lx\\n", drvdata->flushperiod' ,
     '"%#x\\n", drvdata->flushperiod' ),
    ("techpack/display/msm/dp/dp_display.c",
     '"MSTM_CTRL is not cleared, wait %dus\\n",',
     '"MSTM_CTRL is not cleared, wait %luus\\n",'),
    ("techpack/display/msm/sde/sde_crtc.c",
     '"fps: %d.%d duration:%d frame_count:%lld\\n", fps_int, fps_decimal,',
     '"fps: %llu.%llu duration:%u frame_count:%llu\\n", (unsigned long long)fps_int, (unsigned long long)fps_decimal,'),
    ("techpack/camera/drivers/cam_isp/isp_hw_mgr/isp_hw/vfe_hw/vfe_top/cam_vfe_top_ver3.c",
     'soc_info->dev_name, max_clk_rate,',
     'soc_info->dev_name, (unsigned long long)max_clk_rate,'),
    ("drivers/iommu/arm-smmu-debug.c",
     '"testbus_sel: 0x%lx Index: %d val: 0x%llx\\n",',
     '"testbus_sel: 0x%x Index: %d val: 0x%llx\\n",'),
    ("drivers/iommu/arm-smmu.c",
     '"0x%0x\\n", val);',
     '"0x%0lx\\n", val);'),
]
# The same log response pointer declaration exists in both get/set handlers.
# Initialize only the set handler implicated by GCC's maybe-uninitialized warning.
diag_path = os.path.join(root, "drivers/char/diag/diag_masks.c")
diag_source = open(diag_path, "r").read()
handler = "static int diag_cmd_set_log_mask("
start = diag_source.find(handler)
if start < 0:
    raise SystemExit("diag_cmd_set_log_mask handler not found")
end = diag_source.find("\n}", start)
if end < 0:
    raise SystemExit("diag_cmd_set_log_mask handler end not found")
chunk = diag_source[start:end]
before = "\tstruct diag_log_config_rsp_sub_t *req_sub;"
after = "\tstruct diag_log_config_rsp_sub_t *req_sub = NULL;"
if chunk.count(before) != 1:
    raise SystemExit("Expected one req_sub declaration inside diag_cmd_set_log_mask, found %d" % chunk.count(before))
chunk = chunk.replace(before, after)
diag_source = diag_source[:start] + chunk + diag_source[end:]
open(diag_path, "w").write(diag_source)

# The disable handler assigns req in its cmd_ver branch before reading it.
# Initialize the local pointer explicitly for GCC 4.9's flow analysis.
handler = "static int diag_cmd_disable_log_mask("
start = diag_source.find(handler)
if start < 0:
    raise SystemExit("diag_cmd_disable_log_mask handler not found")
end = diag_source.find("\n}", start)
if end < 0:
    raise SystemExit("diag_cmd_disable_log_mask handler end not found")
chunk = diag_source[start:end]
before = "\tstruct diag_log_config_rsp_sub_t *req;"
after = "\tstruct diag_log_config_rsp_sub_t *req = NULL;"
if chunk.count(before) != 1:
    raise SystemExit("Expected one req declaration inside diag_cmd_disable_log_mask, found %d" % chunk.count(before))
chunk = chunk.replace(before, after)
diag_source = diag_source[:start] + chunk + diag_source[end:]
open(diag_path, "w").write(diag_source)

# Patch the DP disconnect callback in its own function scope.
dp_path = os.path.join(root, "techpack/display/msm/dp/dp_display.c")
dp_source = open(dp_path, "r").read()
handler = "static int dp_display_usbpd_disconnect_cb(struct device *dev)"
start = dp_source.find(handler)
end = dp_source.find("\n}", start)
if start < 0 or end < 0:
    raise SystemExit("DP USB-PD disconnect callback not found")
chunk = dp_source[start:end]
before = "\tstruct dp_display_private *dp;"
if chunk.count(before) != 1:
    raise SystemExit("Expected one DP pointer declaration in disconnect callback")
chunk = chunk.replace(before, "\tstruct dp_display_private *dp = NULL;")
exit_log = "\tSDE_EVT32_EXTERNAL(SDE_EVTLOG_FUNC_EXIT, dp->state);"
safe_exit_log = "\tSDE_EVT32_EXTERNAL(SDE_EVTLOG_FUNC_EXIT, dp ? dp->state : 0);"
if chunk.count(exit_log) != 1:
    raise SystemExit("Expected one DP disconnect exit event")
chunk = chunk.replace(exit_log, safe_exit_log)
dp_source = dp_source[:start] + chunk + dp_source[end:]
open(dp_path, "w").write(dp_source)

# Initialize the MST callback result before the conditional paths that log it.
mst_path = os.path.join(root, "techpack/display/msm/dp/dp_mst_drm.c")
mst_source = open(mst_path, "r").read()
handler = "static void dp_mst_display_hpd(void *dp_display, bool hpd_status,"
start = mst_source.find(handler)
end = mst_source.find("\n}", start)
if start < 0 or end < 0:
    raise SystemExit("DP MST HPD callback not found")
chunk = mst_source[start:end]
if chunk.count("\tint rc;") != 1:
    raise SystemExit("Expected one rc declaration in DP MST HPD callback")
chunk = chunk.replace("\tint rc;", "\tint rc = 0;", 1)
mst_source = mst_source[:start] + chunk + mst_source[end:]
open(mst_path, "w").write(mst_source)


# Initialize the FPC regulator helper result for its GPIO-release path.
fpc_path = os.path.join(root, "drivers/input/fingerprint/fpc_fod/fpc1020_platform_tee.c")
fpc_source = open(fpc_path, "r").read()
handler = "static int request_vreg_gpio(struct fpc1020_data *fpc1020, bool enable)\n{"
start = fpc_source.find(handler)
end = fpc_source.find("\n}", start)
if start < 0 or end < 0:
    raise SystemExit("FPC request_vreg_gpio handler not found")
chunk = fpc_source[start:end]
if chunk.count("int rc;") != 1:
    raise SystemExit("Expected one rc declaration in FPC request_vreg_gpio")
chunk = chunk.replace("int rc;", "int rc = 0;", 1)
fpc_source = fpc_source[:start] + chunk + fpc_source[end:]
open(fpc_path, "w").write(fpc_source)

# Add the missing hardware index to the CSID sync-mode diagnostic.
csid_path = os.path.join(root, "techpack/camera/drivers/cam_isp/isp_hw_mgr/isp_hw/ife_csid_hw/cam_ife_csid_core.c")
csid_source = open(csid_path, "r").read()
old = 'CAM_ERR(CAM_ISP, "CSID: %d Sync Mode: %d",\n\t\t\treserve->sync_mode);'
new = 'CAM_ERR(CAM_ISP, "CSID: %d Sync Mode: %d",\n\t\t\tcsid_hw->hw_intf->hw_idx, reserve->sync_mode);'
if csid_source.count(old) != 1:
    raise SystemExit("Expected one CSID sync-mode diagnostic")
csid_source = csid_source.replace(old, new)

old_fmt = 'CAM_ERR(CAM_ISP, "CSID:%d Invalid vc:%d dt %d",'
new_fmt = 'CAM_ERR(CAM_ISP, "CSID:%d Invalid vc:%u dt %u",'
if csid_source.count(old_fmt) != 1:
    raise SystemExit("Expected one CSID invalid-vc format string")
csid_source = csid_source.replace(old_fmt, new_fmt, 1)
old_values = 'reserve->in_port->vc, reserve->in_port->dt);'
new_values = 'reserve->in_port->vc[i], reserve->in_port->dt[i]);'
if csid_source.count(old_values) != 1:
    raise SystemExit("Expected one CSID invalid-vc pointer argument pair")
csid_source = csid_source.replace(old_values, new_values, 1)
open(csid_path, "w").write(csid_source)

# Fix the remaining 64-bit clock-rate diagnostic found by GCC 4.9.
csid_clk_old = 'CAM_ERR(CAM_ISP, "Failed to get clk level for rate %d",\n\t\t\tcsid_hw->clk_rate);'
csid_clk_new = 'CAM_ERR(CAM_ISP, "Failed to get clk level for rate %llu",\n\t\t\t(unsigned long long)csid_hw->clk_rate);'
if csid_source.count(csid_clk_old) != 1:
    raise SystemExit("Expected one CSID uint64 clock-rate format warning site")
csid_source = csid_source.replace(csid_clk_old, csid_clk_new, 1)
open(csid_path, "w").write(csid_source)

# Preserve the full long value in the SMMU hexadecimal debug output.
smmu_path = os.path.join(root, "drivers/iommu/arm-smmu.c")
smmu_source = open(smmu_path, "r").read()
smmu_old = 'snprintf(buf, buf_len, "0x%0x\\n", val);'
smmu_new = 'snprintf(buf, buf_len, "0x%0lx\\n", (unsigned long)val);'
if smmu_source.count(smmu_old) != 1:
    raise SystemExit("Expected one SMMU long-value format warning site")
smmu_source = smmu_source.replace(smmu_old, smmu_new, 1)
open(smmu_path, "w").write(smmu_source)

# Bounds-check the PDC config register before forming an MMIO pointer.
pdc_path = os.path.join(root, "drivers/irqchip/qcom-pdc.c")
pdc_source = open(pdc_path, "r").read()
pdc_start = pdc_source.find("static int spi_configure_type(")
pdc_end = pdc_source.find("\n}", pdc_start)
if pdc_start < 0 or pdc_end < 0:
    raise SystemExit("PDC spi_configure_type handler not found")
pdc_chunk = pdc_source[pdc_start:pdc_end]
pdc_old = "void __iomem *cfg_reg = pdc_cfg_base + pin * 4;"
pdc_new = "void __iomem *cfg_reg;"
if pdc_chunk.count(pdc_old) != 1:
    raise SystemExit("Expected one PDC config-register pointer declaration")
pdc_chunk = pdc_chunk.replace(pdc_old, pdc_new, 1)
pdc_decl_old = "\tunsigned long flags;\n"
pdc_decl_new = "\tunsigned long flags;\n\tresource_size_t cfg_offset = (resource_size_t)pin * sizeof(u32);\n"
if pdc_chunk.count(pdc_decl_old) != 1:
    raise SystemExit("Expected one PDC config flags declaration")
pdc_chunk = pdc_chunk.replace(pdc_decl_old, pdc_decl_new, 1)
pdc_bound_old = "\tif (pin * 4 > pdc_cfg_size)\n\t\treturn -EFAULT;"
pdc_bound_new = "\tif (pdc_cfg_size < sizeof(u32) ||\n\t\tcfg_offset > pdc_cfg_size - sizeof(u32))\n\t\treturn -EFAULT;\n\tcfg_reg = pdc_cfg_base + cfg_offset;"
if pdc_chunk.count(pdc_bound_old) != 1:
    raise SystemExit("Expected one PDC config-register bounds check")
pdc_chunk = pdc_chunk.replace(pdc_bound_old, pdc_bound_new, 1)
pdc_source = pdc_source[:pdc_start] + pdc_chunk + pdc_source[pdc_end:]
open(pdc_path, "w").write(pdc_source)

for path, before, after in patches:
    full = os.path.join(root, path)
    data = open(full, "r").read()
    count = data.count(before)
    expected = 2 if (path == "kernel/sched/walt.c" and "p->ravg." in before) or path == "drivers/clk/qcom/debugcc-kona.c" else 1
    if count != expected:
        raise SystemExit("Expected %d patch targets in %s, found %d" % (expected, path, count))
    data = data.replace(before, after)
    open(full, "w").write(data)

# Correct two ARM64 format warnings found by the first real kernel compile.
aw_path = os.path.join(root, "drivers/input/misc/aw8697_haptic/aw8697.c")
aw_source = open(aw_path, "r").read()
aw_old = "effect->pattern_length=%d  effect->pattern=%d"
aw_new = "effect->pattern_length=%d  effect->pattern=%p"
if aw_source.count(aw_old) != 1 or aw_source.count("(int)effect->pattern") != 1:
    raise SystemExit("Expected one AW8697 pointer-format warning site")
aw_source = aw_source.replace(aw_old, aw_new, 1)
aw_source = aw_source.replace("(int)effect->pattern", "effect->pattern", 1)
open(aw_path, "w").write(aw_source)

iommu_path = os.path.join(root, "include/trace/events/iommu.h")
iommu_source = open(iommu_path, "r").read()
iommu_free_old = '"IOMMU: Freeing %s io-pgtable at 0x%lx pud=0x%lx *pud=0x%lx iova=0x%lx blk=%d"'
iommu_free_new = '"IOMMU: Freeing %s io-pgtable at %p pud=%p *pud=0x%llx iova=0x%llx blk=%d"'
if iommu_source.count(iommu_free_old) != 1:
    raise SystemExit("Expected one IOMMU io_pgtable_free format string")
iommu_source = iommu_source.replace(iommu_free_old, iommu_free_new, 1)
iommu_free_args_old = '__entry->pud, __entry->iova, __entry->block'
iommu_free_args_new = '(unsigned long long)__entry->pud, (unsigned long long)__entry->iova, __entry->block'
if iommu_source.count(iommu_free_args_old) != 1:
    raise SystemExit("Expected one IOMMU io_pgtable_free argument list")
iommu_source = iommu_source.replace(iommu_free_args_old, iommu_free_args_new, 1)

iommu_install_old = '"IOMMU: Installed %s io-pgtable at 0x%lx pud=0x%lx *pud=0x%lx blk=%d"'
iommu_install_new = '"IOMMU: Installed %s io-pgtable at %p pud=%p *pud=0x%llx blk=%d"'
if iommu_source.count(iommu_install_old) != 1:
    raise SystemExit("Expected one IOMMU io_pgtable_install format string")
iommu_source = iommu_source.replace(iommu_install_old, iommu_install_new, 1)
iommu_install_args_old = '__entry->pud, __entry->block'
iommu_install_args_new = '(unsigned long long)__entry->pud, __entry->block'
if iommu_source.count(iommu_install_args_old) != 1:
    raise SystemExit("Expected one IOMMU io_pgtable_install argument list")
iommu_source = iommu_source.replace(iommu_install_args_old, iommu_install_args_new, 1)
open(iommu_path, "w").write(iommu_source)

# Verify the two format fixes after all deterministic patches have been applied.
i3c_source = open(os.path.join(root, "drivers/i3c/master/i3c-master-qcom-geni.c")).read()
if i3c_source.count('"ibi.num_slots ran out %lu: %u\\n", i, gi3c->ibi.num_slots);') != 1:
    raise SystemExit("I3C unsigned-long slot index format fix missing or duplicated")
if i3c_source.count('"Error creating a generic IBI pool %ld\\n"') != 1:
    raise SystemExit("I3C IBI pool format fix missing or duplicated")
csr_source = open(os.path.join(root, "drivers/hwtracing/coresight/coresight-csr.c")).read()
if csr_source.count('"%#x\\n", drvdata->flushperiod') != 1:
    raise SystemExit("CoreSight flushperiod format fix missing or duplicated")
print("Applied and verified narrow GCC 4.9 source compatibility fixes.")
PY
grep -Fq 'unsigned long flags, flags_sec = 0;' "$KERNEL/drivers/char/diag/diag_memorydevice.c"
grep -Fq 'struct diag_event_mask_config_sub_t *req_sub = NULL;' "$KERNEL/drivers/char/diag/diag_masks.c"
python - "$KERNEL/drivers/char/diag/diag_masks.c" <<'PY'
import sys
s = open(sys.argv[1]).read()
start = s.find("static int diag_cmd_set_log_mask(")
end = s.find("\n}", start)
if start < 0 or end < 0 or "\tstruct diag_log_config_rsp_sub_t *req_sub = NULL;" not in s[start:end]:
    raise SystemExit("diag_cmd_set_log_mask req_sub initialization missing")
print("DIAG log-mask handler initialization verified.")
start = s.find("static int diag_cmd_disable_log_mask(")
end = s.find("\n}", start)
if start < 0 or end < 0 or "\tstruct diag_log_config_rsp_sub_t *req = NULL;" not in s[start:end]:
    raise SystemExit("diag_cmd_disable_log_mask req initialization missing")
print("DIAG disable-log-mask handler initialization verified.")
PY
grep -Fq 'dev_info(dev, "regulator p_2v9_vreg is %p\n", p_2v9_vreg);' "$KERNEL/drivers/input/fingerprint/fpc_fod/fpc1020_platform_tee.c"
python - "$KERNEL/drivers/input/fingerprint/fpc_fod/fpc1020_platform_tee.c" <<'PY'
import sys
s = open(sys.argv[1]).read()
start = s.find("static int request_vreg_gpio(struct fpc1020_data *fpc1020, bool enable)\n{")
end = s.find("\n}", start)
if start < 0 or end < 0 or "\tint rc = 0;" not in s[start:end]:
    raise SystemExit("FPC request_vreg_gpio rc initialization missing")
print("FPC request_vreg_gpio return-code initialization verified.")
PY
grep -Fq 'static char *hw_item_dump(void)' "$KERNEL/arch/arm64/kernel/hwconf_manager.c"
grep -Fq 'static int in_sched_bug __maybe_unused;' "$KERNEL/kernel/sched/walt.h"
grep -Fq '(unsigned long long)p->ravg.curr_window_cpu[task_cpu]' "$KERNEL/kernel/sched/walt.c"
grep -Fq '(unsigned long long)p->ravg.prev_window_cpu[task_cpu]' "$KERNEL/kernel/sched/walt.c"
grep -Fq '(unsigned long long)p->ravg.curr_window_cpu[cpu]' "$KERNEL/kernel/sched/walt.c"
grep -Fq '(unsigned long long)p->ravg.prev_window_cpu[cpu]' "$KERNEL/kernel/sched/walt.c"
grep -Fq '(unsigned long long)p->ravg.curr_window' "$KERNEL/kernel/sched/walt.c"
grep -Fq '(unsigned long long)p->ravg.prev_window' "$KERNEL/kernel/sched/walt.c"
grep -Fq 'Time last window changed=%llu' "$KERNEL/kernel/sched/walt.h"
grep -Fq '(unsigned long long)(arg)' "$KERNEL/kernel/sched/walt.h"
grep -Fq 'ALERT: changing window size from %u to %u at %llu' "$KERNEL/kernel/sched/walt.c"
grep -Fq '(unsigned long long)sched_ravg_window_change_time' "$KERNEL/kernel/sched/walt.c"
grep -Fq 'prev_energy=%lu eval_cpu=%d eval_energy=%lu best_energy_cpu=%d best_energy=%lu' "$KERNEL/include/trace/events/sched.h"
grep -Fq '"State: %d Threshold: %llu ns"' "$KERNEL/include/trace/events/psi.h"
grep -Fq '(unsigned long long)REMOTE_TICKS_TO_SEC(remote_time)' "$KERNEL/drivers/bus/mhi/controllers/mhi_arch_qcom.c"
grep -Fq '"%6llu.%06llu 0x%llx"' "$KERNEL/drivers/bus/mhi/controllers/mhi_arch_qcom.c"
grep -Fq '(unsigned long long)REMOTE_TIME_REMAINDER_US(remote_time)' "$KERNEL/drivers/bus/mhi/controllers/mhi_arch_qcom.c"
grep -Fq '(unsigned long long)remote_time);' "$KERNEL/drivers/bus/mhi/controllers/mhi_arch_qcom.c"
python - "$KERNEL/drivers/bus/mhi/controllers/mhi_arch_qcom.c" <<'PY'
import re, sys
source = open(sys.argv[1]).read()
match = re.search(r'ipc_log_string\(arch_info->tsync_ipc_log,\s*"([^"]+)"\s*,(.*?)\);', source, re.S)
if not match:
    raise SystemExit("MHI timesync log call not found")
fmt, args = match.groups()
specifiers = re.findall(r'%(?!%)(?:[-+ #0]*\d*(?:\.\d+)?)?(?:hh|h|ll|l|z|t|j)?[diuoxXfFeEgGaAcspn]', fmt)
arguments = [x for x in args.split(",") if x.strip()]
if len(specifiers) != len(arguments):
    raise SystemExit("MHI timesync printf mismatch: %d format specifiers, %d arguments" % (len(specifiers), len(arguments)))
print("MHI timesync printf arguments verified: %d/%d" % (len(specifiers), len(arguments)))
PY
set -x
grep -Fq 'ret = ida_alloc_range(&vs_block_ida, 0, INT_MAX, GFP_KERNEL);' "$KERNEL/drivers/block/vs_block_client.c"
grep -Fq 'return ret;' "$KERNEL/drivers/block/vs_block_client.c"
grep -Fq '"0x%llx\n"' "$KERNEL/mm/cma_debug.c"
grep -Fq '"adsprpc: %s: SSR notifier register failed for %s with err %ld\n"' "$KERNEL/drivers/char/adsprpc.c"
grep -Fq '"Invalid offset, i: %d offset: %u len: %zu size: %u"' "$KERNEL/techpack/camera/drivers/cam_icp/icp_hw/icp_hw_mgr/cam_icp_hw_mgr.c"
grep -Fq 'struct dp_display_private *dp = NULL;' "$KERNEL/techpack/display/msm/dp/dp_display.c"
grep -Fq 'csid_hw->hw_intf->hw_idx, reserve->sync_mode);' "$KERNEL/techpack/camera/drivers/cam_isp/isp_hw_mgr/isp_hw/ife_csid_hw/cam_ife_csid_core.c"
grep -Fq 'CSID:%d Invalid vc:%u dt %u' "$KERNEL/techpack/camera/drivers/cam_isp/isp_hw_mgr/isp_hw/ife_csid_hw/cam_ife_csid_core.c"
grep -Fq 'reserve->in_port->vc[i], reserve->in_port->dt[i]);' "$KERNEL/techpack/camera/drivers/cam_isp/isp_hw_mgr/isp_hw/ife_csid_hw/cam_ife_csid_core.c"
grep -Fq 'ipc_log_string(pdc_ipc_log, "PIN=%lu enable=%d", d->hwirq, on);' "$KERNEL/drivers/irqchip/qcom-pdc.c"
grep -Fq 'ipc_log_string(pdc_ipc_log, "PIN=%lu mask", d->hwirq);' "$KERNEL/drivers/irqchip/qcom-pdc.c"
grep -Fq 'ipc_log_string(pdc_ipc_log, "PIN=%lu unmask", d->hwirq);' "$KERNEL/drivers/irqchip/qcom-pdc.c"
grep -Fq '"SPI config: GIC-SPI=%d (reg=%u,bit=%d) val=%u"' "$KERNEL/drivers/irqchip/qcom-pdc.c"
grep -Fq '"Set type: PIN=%d pdc_type=%d gic_type=%u"' "$KERNEL/drivers/irqchip/qcom-pdc.c"
grep -Fq '"Alloc: PIN=%lu GIC-SPI=%lu"' "$KERNEL/drivers/irqchip/qcom-pdc.c"
grep -Fq '"GPIO alloc: PIN=%lu GIC-SPI=%lu"' "$KERNEL/drivers/irqchip/qcom-pdc.c"
grep -Fq 'cfg_offset > pdc_cfg_size - sizeof(u32)' "$KERNEL/drivers/irqchip/qcom-pdc.c"
python - "$KERNEL/drivers/misc/Kconfig" <<'PY'
import sys
s = open(sys.argv[1]).read()
for symbol in ("MOTOR_DRV8846", "HALL_AKM09970"):
    start = s.find("config " + symbol + "\n")
    if start < 0 or not s[start:].splitlines()[1].strip() == "bool":
        raise SystemExit("Kconfig type missing for " + symbol)
print("Misc Kconfig symbol types verified.")
PY
grep -Fq 'Failed to get clk level for rate %llu' "$KERNEL/techpack/camera/drivers/cam_isp/isp_hw_mgr/isp_hw/ife_csid_hw/cam_ife_csid_core.c"
grep -Fq '(unsigned long long)csid_hw->clk_rate);' "$KERNEL/techpack/camera/drivers/cam_isp/isp_hw_mgr/isp_hw/ife_csid_hw/cam_ife_csid_core.c"
grep -Fq 'snprintf(buf, buf_len, "0x%0lx\n", (unsigned long)val);' "$KERNEL/drivers/iommu/arm-smmu.c"
grep -Fq 'soc_info->dev_name, (unsigned long long)max_clk_rate,' "$KERNEL/techpack/camera/drivers/cam_isp/isp_hw_mgr/isp_hw/vfe_hw/vfe_top/cam_vfe_top_ver3.c"
grep -Fq '"testbus_sel: 0x%x Index: %d val: 0x%llx\\n"' "$KERNEL/drivers/iommu/arm-smmu-debug.c"
grep -Fq '"0x%0lx\\n", val);' "$KERNEL/drivers/iommu/arm-smmu.c"
! grep -Fq 'if (pin * 4 > pdc_cfg_size)' "$KERNEL/drivers/irqchip/qcom-pdc.c"
grep -Fq 'effect->pattern_length=%d  effect->pattern=%p' "$KERNEL/drivers/input/misc/aw8697_haptic/aw8697.c"
! grep -Fq '(int)effect->pattern' "$KERNEL/drivers/input/misc/aw8697_haptic/aw8697.c"
grep -Fq 'IOMMU: Freeing %s io-pgtable at %p pud=%p *pud=0x%llx iova=0x%llx blk=%d' "$KERNEL/include/trace/events/iommu.h"
grep -Fq 'IOMMU: Installed %s io-pgtable at %p pud=%p *pud=0x%llx blk=%d' "$KERNEL/include/trace/events/iommu.h"
grep -Fq '(unsigned long long)__entry->iova, __entry->block' "$KERNEL/include/trace/events/iommu.h"
grep -Fq '(unsigned long long)__entry->pud, __entry->block' "$KERNEL/include/trace/events/iommu.h"
grep -Fq '"Drop data, offset = %ld, len = %zu\n"' "$KERNEL/drivers/hwtracing/coresight/coresight-byte-cntr.c"
grep -Fq '"Drop data, offset = %ld, seq = %d, irq = %d\n"' "$KERNEL/drivers/hwtracing/coresight/coresight-byte-cntr.c"
grep -Fq 'SDE_EVT32_EXTERNAL(SDE_EVTLOG_FUNC_EXIT, dp ? dp->state : 0);' "$KERNEL/techpack/display/msm/dp/dp_display.c"
grep -Fq 'cpumask_pr_args(&mon->cpus), cpumask_pr_args(&cpu_grp->cpus)' "$KERNEL/drivers/devfreq/arm-memlat-mon.c"
grep -Fq 'int ret = kstrtobool(buf, &value);' "$KERNEL/drivers/cpufreq/cpu-boost.c"
! grep -Fq 'store_one(sched_boost_on_powerkey_input);' "$KERNEL/drivers/cpufreq/cpu-boost.c"
grep -Fq '#define TRACE_INCLUDE_PATH ../../techpack/display/pll' "$KERNEL/techpack/display/pll/pll_trace.h"
grep -Fq '#define TRACE_INCLUDE_PATH ../../drivers/hid' "$KERNEL/drivers/hid/hid-trace.h"
grep -Fq '"MSTM_CTRL is not cleared, wait %luus\n"' "$KERNEL/techpack/display/msm/dp/dp_display.c"


grep -Fq 'pr_err("%s: alloc_chrdev_region failed\n", __func__);' "$KERNEL/drivers/hid/hid-qvr.c"
grep -Fq 'pr_err("%s: cdev_add failed\n", __func__);' "$KERNEL/drivers/hid/hid-qvr.c"
set +x
grep -E '^(VERSION|PATCHLEVEL|SUBLEVEL) =' "$KERNEL/Makefile" | head -3

git clone --depth 1 --branch "$TOOLCHAIN_TAG" "$TOOLCHAIN_REPO" "$TOOLCHAIN"
export PATH="$TOOLCHAIN/bin:$PATH"
CROSS_COMPILE=aarch64-linux-android-
"${CROSS_COMPILE}gcc" --version | head -1

cd "$KERNEL"
make ARCH=arm64 CROSS_COMPILE="$CROSS_COMPILE" LOCALVERSION="$KERNEL_LOCALVERSION" umi_user_defconfig
make ARCH=arm64 CROSS_COMPILE="$CROSS_COMPILE" LOCALVERSION="$KERNEL_LOCALVERSION" olddefconfig
case "$PROFILE" in
    baseline)
        ;;
    debugfs)
        bash scripts/config --enable DEBUG_KERNEL --enable DEBUG_FS
        ;;
    debug-info)
        bash scripts/config --enable DEBUG_KERNEL --enable DEBUG_FS --enable DEBUG_INFO
        ;;
esac
make ARCH=arm64 CROSS_COMPILE="$CROSS_COMPILE" LOCALVERSION="$KERNEL_LOCALVERSION" olddefconfig

require_y() {
    grep -qx "$1=y" .config || {
        echo "Required kernel option missing after olddefconfig: $1"
        exit 1
    }
}
require_y CONFIG_ARM64
require_y CONFIG_ARCH_KONA
require_y CONFIG_DRM
require_y CONFIG_DRM_FBDEV_EMULATION
require_y CONFIG_ANDROID_BINDER_IPC
require_y CONFIG_ASHMEM
require_y CONFIG_ION
require_y CONFIG_QCOM_KGSL
require_y CONFIG_BUILD_ARM64_UNCOMPRESSED_KERNEL
case "$PROFILE" in
    debugfs)
        require_y CONFIG_DEBUG_KERNEL
        require_y CONFIG_DEBUG_FS
        ;;
    debug-info)
        require_y CONFIG_DEBUG_KERNEL
        require_y CONFIG_DEBUG_FS
        require_y CONFIG_DEBUG_INFO
        ;;
esac

echo "Build profile: $PROFILE (parallel jobs: $BUILD_JOBS)"
echo "Resolved UMI kernel configuration:"
grep -E '^(CONFIG_(ANDROID_BINDER_IPC|ANDROID_BINDER_IPC_32BIT|ASHMEM|ION|QCOM_KGSL|SYNC_FILE|SW_SYNC|DEBUG_FS|BUILD_ARM64_UNCOMPRESSED_KERNEL))=' .config || true
grep -E '^# CONFIG_(ANDROID_BINDER_IPC_32BIT|SYNC_FILE|SW_SYNC|DEBUG_FS) is not set$' .config || true

echo "Building ARM64 Image with pinned AOSP r1 GCC 4.9 toolchain (profile=$PROFILE, jobs=$BUILD_JOBS)..."
make -j"$BUILD_JOBS" ARCH=arm64 CROSS_COMPILE="$CROSS_COMPILE" LOCALVERSION="$KERNEL_LOCALVERSION" Image
test -s arch/arm64/boot/Image
OUTPUT_DIR=${OUTPUT_DIR:-/out/$PROFILE}
mkdir -p "$OUTPUT_DIR"
install -m 0644 arch/arm64/boot/Image "$OUTPUT_DIR/umi-Image"

KERNEL_VERSION=$(sed -n 's/^VERSION = //p' Makefile | head -1)
KERNEL_PATCHLEVEL=$(sed -n 's/^PATCHLEVEL = //p' Makefile | head -1)
KERNEL_SUBLEVEL=$(sed -n 's/^SUBLEVEL = //p' Makefile | head -1)
TOOLCHAIN_COMMIT=$(git -C "$TOOLCHAIN" rev-parse HEAD)
COMPILER_VERSION=$("${CROSS_COMPILE}gcc" --version | head -1)
COMPILER_TARGET=$("${CROSS_COMPILE}gcc" -dumpmachine)
CONFIG_SHA256=$(sha256sum .config | awk '{print $1}')
IMAGE_SHA256=$(sha256sum "$OUTPUT_DIR/umi-Image" | awk '{print $1}')
COMPILER_SHA256=$(sha256sum "$TOOLCHAIN/bin/aarch64-linux-android-gcc" | awk '{print $1}')

cat > "$OUTPUT_DIR/BUILD-MANIFEST.txt" <<EOF
device=Xiaomi Mi 10 (umi)
profile=$PROFILE
build_jobs=$BUILD_JOBS
localversion=$KERNEL_LOCALVERSION
kernel_source=$KERNEL_REPO
kernel_commit=$KERNEL_COMMIT
kernel_version=$KERNEL_VERSION.$KERNEL_PATCHLEVEL.$KERNEL_SUBLEVEL
defconfig=umi_user_defconfig
toolchain_source=$TOOLCHAIN_REPO
toolchain_ref=$TOOLCHAIN_TAG
toolchain_commit=$TOOLCHAIN_COMMIT
compiler_target=$COMPILER_TARGET
compiler_version=$COMPILER_VERSION
compiler_sha256=$COMPILER_SHA256
kernel_config_sha256=$CONFIG_SHA256
image_sha256=$IMAGE_SHA256
artifact=umi-Image
scope=kernel Image only; not a boot.img; not validated on hardware
EOF

printf '%s\\n' "Kernel build provenance:"
cat "$OUTPUT_DIR/BUILD-MANIFEST.txt"
ls -lh arch/arm64/boot/Image "$OUTPUT_DIR/umi-Image" "$OUTPUT_DIR/BUILD-MANIFEST.txt"
echo "UMI kernel Image build passed. This is not a boot.img and has not been tested on hardware."
