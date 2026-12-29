#ifndef SHEEN_CAST_SOCKET_COMPAT_H
#define SHEEN_CAST_SOCKET_COMPAT_H

#include <fcntl.h>
#include <netinet/in.h>
#include <sys/socket.h>
#include <unistd.h>

/* Keep the test listeners private to the host, even on a machine with LAN access. */
#ifdef SHEEN_CAST_TEST_LOOPBACK
#define SHEEN_CAST_BIND_ADDRESS 0x7f000001u /* 127.0.0.1, host order */
#else
#define SHEEN_CAST_BIND_ADDRESS INADDR_ANY
#endif

static inline int sheen_cast_socket(int type) {
#ifdef SOCK_CLOEXEC
    return socket(AF_INET, type | SOCK_CLOEXEC, 0);
#else
    int fd = socket(AF_INET, type, 0);
    if (fd >= 0 && fcntl(fd, F_SETFD, FD_CLOEXEC) < 0) {
        close(fd);
        return -1;
    }
    return fd;
#endif
}

#endif
