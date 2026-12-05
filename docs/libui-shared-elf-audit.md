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


## CI #174 provider audit: libcutils and liblog (2026-12-05)

Workflow: [GitHub Actions #174](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47518762992), commit `6ea198f361fcf217f3c45834662c5248eac0bd9a`.

The run compiled and smoke-linked the expanded Android 5.0.0_r1 target `libcutils` source closure for ARMv7 and ARM64, and built the complete logd-enabled `liblog` source set as separate shared ELF outputs. It verified the expected public exports, including Ashmem, Native Handle, property accessors, Android atomics, log writers, and log reader APIs.

The dynamic import dump from the newly linked `libcutils.so` shows that its remaining non-platform imports are Bionic/system interfaces. It also still has unresolved `__android_log_print` and `__android_log_buf_print`. The current smoke-linked `libcutils.so` does not yet declare `DT_NEEDED: liblog.so`.

This is a known mismatch with the exact AOSP r1 `libcutils/Android.mk`: its shared target uses `LOCAL_WHOLE_STATIC_LIBRARIES := libcutils liblog` and `LOCAL_SHARED_LIBRARIES := liblog`. The makefile comment explicitly says the static `liblog` inclusion is retained for compatibility with prebuilts that expect log symbols to be present in `libcutils`.

**Next link-closure task:** rebuild the shared `libcutils.so` using both the full target libcutils objects and the full static liblog object set, while retaining a real `DT_NEEDED: liblog.so` dependency. Then audit the remaining imports against the Android 5.0 Bionic exports. This exact dependency correction is not yet implemented or validated.


## CI #179: libcutils static/shared liblog dependency closure (2026-12-05)

Workflow: [GitHub Actions #179](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47519534231), commit `ae687c8de3d7e676c365d2e2c88d7ffe7dd1db9b`. The workflow completed successfully.

The uploaded artifact `libcutils-aosp-r1-static-and-shared-liblog-armv7-arm64` (artifact ID `15932108126`) was downloaded and inspected directly with `readelf` and `nm -D`.

| Verified property | ARMv7 | ARM64 |
|---|---|---|
| ELF | ELF32 / ARM / ET_DYN | ELF64 / AArch64 / ET_DYN |
| SONAME | `libcutils.so` | `libcutils.so` |
| DT_NEEDED | `liblog.so` | `liblog.so` |
| Export `__android_log_print` | yes | yes |
| Export `__android_log_buf_print` | yes | yes |
| Export `android_logger_list_read` | yes | yes |
| Exports Ashmem, Native Handle and property APIs | yes | yes |
| Unresolved imports | 113 | 112 |

The two Android log functions are now defined inside `libcutils.so` from the full static logd-enabled liblog object set, and the same ELF also declares the shared `liblog.so` dependency, matching the relevant AOSP 5.0.0_r1 whole-static/shared dependency intent. No unresolved `__android_log_print` or `__android_log_buf_print` imports remain.

The remaining undefined symbols are Bionic/system interfaces (including property, libc, pthread, socket, filesystem and syscall APIs); they have not yet been exhaustively checked against the exact Android 5.0 Bionic dynamic export set. This is a provider-closure milestone, not proof that the entire runtime dependency graph is loadable. No device boot or boot image is implied.


## CI #180: libsync shared liblog dependency (2026-12-05)

Workflow: [GitHub Actions #180](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47519845044), commit `250fe4d45557166981fe1c68c0e163fc66db9654`. All 48 workflow steps completed successfully.

Artifact `libsync-aosp-r1-liblog-dependency-armv7-arm64` (ID `15932243788`) was downloaded and inspected directly.

| Verified property | ARMv7 | ARM64 |
|---|---|---|
| ELF | ELF32 / ARM / ET_DYN | ELF64 / AArch64 / ET_DYN |
| SONAME | `libsync.so` | `libsync.so` |
| DT_NEEDED | `liblog.so` | `liblog.so` |
| Fence API exports | present | present |

Both variants now follow the AOSP 5.0 shared dependency declaration for `libsync`. The remaining observed `strlcpy` import is expected to be provided by Bionic; that provider still belongs in the complete dynamic-symbol audit. This does not yet verify runtime fence operation on the Mi 10.

## Next engineering gate

Do not label the current set as runtime-closed. The next work is to build the actual Android 5.0 module source sets and dependency declarations for the provider libraries, then produce a coherent target library set whose DT_NEEDED graph is complete and whose undefined symbols are supplied by the correct Bionic or platform SONAME. In particular:

1. Audit remaining `libcutils.so`, `libsync.so` and `liblog.so` imports against the exact Android 5.0 Bionic dynamic export set.
2. Verify `libhardware.so` against the corrected `libcutils.so`, `liblog.so` and `libdl.so` providers.
3. Integrate the exact `libutils` source closure used by `libui`; the current selected Vector/RefBase provider subset is not the complete AOSP `libutils`.
4. Validate both ABIs' complete dynamic dependency graph and undefined symbols.

No system image, boot image, or device boot is implied by this audit.

## Exact Android 5.0.0_r1 module makefile findings

The following declarations were checked against the `android-5.0.0_r1` tag in the AOSP `platform/system/core` mirror.

### `liblog`

The target source set is selected by `TARGET_USES_LOGD`:

- With logd enabled: `logd_write.c`, `logprint.c`, `event_tag_map.c`, `log_time.cpp`, and `log_read.c`.
- Without logd: the corresponding `logd_write_kern.c` and `log_read_kern.c` alternatives replace the logd-specific sources.

The current CI artifact compiles only `logd_write.c` as a provider object. It must not be called the complete target `liblog`.

### `libcutils`

The exact target module includes the common source set:

`hashmap.c`, `atomic.c.arm`, `native_handle.c`, `config_utils.c`, `cpu_info.c`, `load_file.c`, `open_memstream.c`, `strdup16to8.c`, `strdup8to16.c`, `record_stream.c`, `process_name.c`, `threads.c`, `sched_policy.c`, `iosched_policy.c`, and `str_parms.c`.

It additionally includes target sources:

`android_reboot.c`, `ashmem-dev.c`, `debugger.c`, `klog.c`, `memory.c`, `partition_utils.c`, `properties.c`, `qtaguid.c`, `trace.c`, `uevent.c`, plus architecture-specific memory assembly. The target shared module whole-archives `libcutils` and `liblog`, and also declares `liblog` as a shared dependency.

This confirms the current CI libcutils subset is intentionally incomplete.

### `libsync`

The exact target module consists of `sync.c` and declares `liblog` as a shared dependency. The next proper link must therefore produce a `DT_NEEDED: liblog.so` entry rather than relying on a dependency-free smoke link.

### `libutils`

The device source set is the common source list plus `Looper.cpp` and `Trace.cpp`. The common list includes:

`BasicHashtable.cpp`, `BlobCache.cpp`, `CallStack.cpp`, `FileMap.cpp`, `JenkinsHash.cpp`, `LinearAllocator.cpp`, `LinearTransform.cpp`, `Log.cpp`, `NativeHandle.cpp`, `Printer.cpp`, `ProcessCallStack.cpp`, `PropertyMap.cpp`, `RefBase.cpp`, `SharedBuffer.cpp`, `Static.cpp`, `StopWatch.cpp`, `String8.cpp`, `String16.cpp`, `SystemClock.cpp`, `Threads.cpp`, `Timers.cpp`, `Tokenizer.cpp`, `Unicode.cpp`, `VectorImpl.cpp`, and `misc.cpp`.

The shared module whole-archives the static `libutils` implementation and declares `libbacktrace`, `libcutils`, `libdl`, and `liblog`; it also includes the platform STLPort configuration. The current CI provider list is only a focused subset of these sources.

### `libbacktrace)

The target makefile selects `BacktraceImpl.cpp`, `BacktraceMap.cpp`, `BacktraceThread.cpp`, `thread_utils.c`, `UnwindCurrent.cpp`, `UnwindMap.cpp`, and `UnwindPtrace.cpp`. Its target dependency declarations include `libcutils`, `libgccdemangle`, `libunwind`, and `libunwind-ptrace`. Therefore completing `libutils` faithfully also requires resolving this backtrace/unwind subtree, or making a deliberate product-level source/configuration decision that is validated against actual Lollipop usage.

These makefile facts define the next implementation scope. They do not mean those modules have been compiled or linked yet.


## CI #183: corrected libhardware provider link (2026-12-05)

GitHub Actions [#183](https://github.com/IpadMolodec/lollipop-umi/actions/runs/47520221793), commit `30a224e6fdeb7b42e47efcbe85e86afd2ab444ad`, completed successfully; all workflow steps passed.

The artifact `libhardware-aosp-r1-corrected-provider-dependencies-armv7-arm64` (ID `15932149429`) was downloaded and inspected directly. Both outputs are ET_DYN shared ELFs with SONAME `libhardware.so` and the AOSP-declared direct dependencies `libcutils.so`, `liblog.so`, and `libdl.so`.

The remaining dynamic imports are identical across ABIs: `__android_log_print`, `access`, `dlclose`, `dlerror`, `dlopen`, `dlsym`, `property_get`, `snprintf`, `strcmp`, and `strlcpy`. These are expected to resolve from the declared Android platform providers, but the complete runtime graph and exact Bionic export compatibility have not yet been proven. This link closes the direct provider-declaration step only; it is not a device-side HAL test.

The next substantive work is to expand the currently partial `libutils` provider into the complete Android 5.0.0_r1 device source set, then link it against its actual `libbacktrace`, `libcutils`, `libdl`, and `liblog` dependencies. Preserve the existing vector-provider objects as a diagnostic baseline, not as a substitute for the full module.
