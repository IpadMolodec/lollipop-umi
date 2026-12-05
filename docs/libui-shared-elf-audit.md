# libui shared ELF audit

Date: 2026-12-05  
Source commit: `29fdda3a7948fb1b149088b87f1e44e9c1a71886`  
Workflow: [GitHub Actions #168](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47517723883)  
Artifact: `libui-aosp-r1-shared-elf-armv7-arm64` (artifact ID `15930859859`)

## Verified ELF properties

The downloaded artifact was inspected with `readelf` and `nm -D`.

| Property | ARMv7 | ARM64 |
|---|---|---|
| ELF class | ELF32 | ELF64 |
| Machine | ARM | AArch64 |
| Type | ET_DYN | ET_DYN |
| SONAME | `libui.so` | `libui.so` |
| DT_NEEDED | libcutils, liblog, libhardware, libsync | libcutils, liblog, libhardware, libsync |
| Export | `android::Region::validate` | `android::Region::validate` |

Both variants pass the workflow gate rejecting unresolved internal `android::` C++ symbols. They are genuine shared ELF files, but are not yet a complete loadable Android runtime package.

## Remaining dynamic imports

The two ABI variants have essentially the same provider groups. ARMv7 additionally imports `__aeabi_atexit` and `__aeabi_uidiv`.

| Provider group | Imported symbols |
|---|---|
| Bionic libc | `close`, `dup`, `free`, `getpid`, `getpriority`, `gettid`, `malloc`, `memcpy`, `memmove`, `memset`, `prctl`, `realloc`, `setpriority`, `snprintf`, `strchr`, `strdup`, `strerror`, `strlen`, `strrchr`, `strstr`, `tolower`, `toupper`, `vsnprintf`, `write` |
| Bionic pthread / errno | `__errno`, `__pthread_gettid`, `pthread_attr_*`, `pthread_cond_*`, `pthread_create`, `pthread_mutex_*`, `pthread_self` |
| Bionic C++ runtime | `operator new`, `operator delete`, `__cxa_atexit`, `__cxa_finalize`, `__cxa_pure_virtual`; ARMv7 also `__aeabi_atexit` |
| liblog | `__android_log_assert`, `__android_log_print` |
| libcutils | `android_atomic_acquire_load`, `android_atomic_add`, `android_atomic_dec`, `android_atomic_inc`, `android_atomic_or`, `android_atomic_release_cas` |
| libcutils tracing | `atrace_enabled_tags`, `atrace_is_ready`, `atrace_marker_fd`, `atrace_setup` |
| libhardware | `hw_get_module` |
| libsync | `sync_fence_info`, `sync_fence_info_free`, `sync_merge`, `sync_pt_info`, `sync_wait` |
| libcutils scheduling / native handle | `set_sched_policy`, `native_handle_close`, `native_handle_create`, `native_handle_delete` |

## Provider artifact audit

The same CI run produced target ELFs for `libhardware`, `libsync`, `liblog`, and `libdl`. Their inspection shows:

- `libhardware.so` has the expected SONAME and DT_NEEDED entries for `libcutils.so`, `liblog.so`, and `libdl.so`; it still imports Bionic APIs and `property_get` / `strlcpy` from libcutils.
- `libsync.so` has the expected SONAME but no declared DT_NEEDED entries in this smoke artifact; it imports Bionic `malloc/free/open/ioctl` and libcutils `strlcpy`.
- The current `liblog.so` artifact is built from the selected `logd_write` provider object and exports the needed `__android_log_print` / `__android_log_assert` symbols. It still imports Bionic APIs. It is not the complete AOSP `liblog` target.
- The current `libcutils.so` is a focused subset used in the HAL and library smoke links, not the complete AOSP module.

## Next engineering gate

Do not label the current set as runtime-closed. The next work is to build the actual Android 5.0 module source sets and dependency declarations for the provider libraries, then produce a coherent target library set whose DT_NEEDED graph is complete and whose undefined symbols are supplied by the correct Bionic or platform SONAME. In particular:

1. Build the full required `libcutils` provider set, including property, atomic, native-handle, tracing, scheduling-policy and string helpers.
2. Build the complete `liblog` module, not only the write provider object.
3. Link `libsync` and `libhardware` with their real Android.mk dependency graph.
4. Integrate the exact `libutils` source closure used by `libui`; the current selected Vector/RefBase provider subset is not the complete AOSP `libutils`.
5. Validate both ABIs' dynamic dependency graph and undefined symbols against the Android 5.0 Bionic exports.

No system image, boot image, or device boot is implied by this audit.
