/*
 * Runtime Binder device probe for the first Mi 10 diagnostic ramdisk.
 * This intentionally performs only BINDER_VERSION; it does not transact,
 * register services, or modify kernel/device state.
 */
#include <errno.h>
#include <fcntl.h>
#include <linux/binder.h>
#include <stdio.h>
#include <sys/ioctl.h>
#include <unistd.h>

int main() {
    const int fd = open("/dev/binder", O_RDONLY | O_CLOEXEC);
    if (fd < 0) {
        fprintf(stderr, "cannot open /dev/binder: errno=%d\n", errno);
        return 2;
    }

    struct binder_version version;
    version.protocol_version = 0;
    if (ioctl(fd, BINDER_VERSION, &version) != 0) {
        const int error = errno;
        close(fd);
        fprintf(stderr, "BINDER_VERSION ioctl failed: errno=%d\n", error);
        return 3;
    }

    close(fd);
    printf("Binder protocol: kernel=%d userspace=%d\n",
           version.protocol_version, BINDER_CURRENT_PROTOCOL_VERSION);
    if (version.protocol_version != BINDER_CURRENT_PROTOCOL_VERSION) {
        fprintf(stderr, "Binder protocol mismatch\n");
        return 4;
    }

    puts("Binder device and protocol check passed");
    return 0;
}
