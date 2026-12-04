/*
 * Compile-time Binder UAPI compatibility checks for AOSP 5.0 vs Mi 10 kernel.
 * Build this file once against each header; no Binder device access is needed.
 */
#include <sys/types.h>
#include <linux/types.h>

#if defined(UMI_USE_KERNEL_BINDER)
#include <linux/android/binder.h>
#else
#include <linux/binder.h>
#endif

#include <stddef.h>

#if !defined(__aarch64__) && !defined(__arm__)
#error "Binder ABI probe must use an Android ARM target compiler"
#endif

static_assert(BINDER_CURRENT_PROTOCOL_VERSION == 8,
              "Mi 10 ARM64 Binder must use protocol v8");
static_assert(sizeof(binder_size_t) == 8,
              "Lollipop mixed-width Binder size must be 64-bit");
static_assert(sizeof(binder_uintptr_t) == 8,
              "Lollipop mixed-width Binder pointer must be 64-bit");

static_assert(sizeof(struct binder_version) == 4,
              "binder_version ABI mismatch");
static_assert(sizeof(struct flat_binder_object) == 24,
              "flat_binder_object ABI mismatch");
static_assert(offsetof(struct flat_binder_object, flags) == 4,
              "flat_binder_object.flags offset mismatch");
static_assert(offsetof(struct flat_binder_object, cookie) == 16,
              "flat_binder_object.cookie offset mismatch");

static_assert(sizeof(struct binder_write_read) == 48,
              "binder_write_read ABI mismatch");
static_assert(offsetof(struct binder_write_read, write_buffer) == 16,
              "binder_write_read.write_buffer offset mismatch");
static_assert(offsetof(struct binder_write_read, read_buffer) == 40,
              "binder_write_read.read_buffer offset mismatch");

static_assert(sizeof(struct binder_transaction_data) == 64,
              "binder_transaction_data ABI mismatch");
static_assert(offsetof(struct binder_transaction_data, sender_pid) == 24,
              "binder_transaction_data.sender_pid offset mismatch");
static_assert(offsetof(struct binder_transaction_data, data_size) == 32,
              "binder_transaction_data.data_size offset mismatch");
static_assert(offsetof(struct binder_transaction_data, data) == 48,
              "binder_transaction_data.data offset mismatch");

static_assert(sizeof(struct binder_ptr_cookie) == 16,
              "binder_ptr_cookie ABI mismatch");
static_assert(sizeof(struct binder_handle_cookie) == 12,
              "binder_handle_cookie ABI mismatch");

static_assert(_IOC_SIZE(BINDER_WRITE_READ) == 48,
              "BINDER_WRITE_READ ioctl size mismatch");
static_assert(_IOC_SIZE(BINDER_VERSION) == 4,
              "BINDER_VERSION ioctl size mismatch");
static_assert(_IOC_SIZE(BC_TRANSACTION) == 64,
              "BC_TRANSACTION ioctl size mismatch");
static_assert(_IOC_SIZE(BC_FREE_BUFFER) == 8,
              "BC_FREE_BUFFER ioctl size mismatch");
static_assert(_IOC_SIZE(BC_REQUEST_DEATH_NOTIFICATION) == 12,
              "BC_REQUEST_DEATH_NOTIFICATION ioctl size mismatch");
