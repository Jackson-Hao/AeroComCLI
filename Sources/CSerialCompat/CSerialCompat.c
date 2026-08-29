#if defined(__APPLE__)
#define _DARWIN_C_SOURCE
#elif defined(__linux__)
#define _GNU_SOURCE
#else
#define _POSIX_C_SOURCE 200809L
#define _XOPEN_SOURCE 700
#endif

#include "CSerialCompat.h"

#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <termios.h>
#include <unistd.h>

#ifndef CRTSCTS
#ifdef __APPLE__
#define CRTSCTS 0x00030000
#else
#define CRTSCTS 020000000000
#endif
#endif

#ifdef __APPLE__
/* IOSSIOSPEED = _IOW('T', 2, speed_t) */
#define AEROCOM_IOSSIOSPEED 0x80085402
#endif

static speed_t map_standard_baud(int baud) {
    switch (baud) {
    case 50: return B50;
    case 75: return B75;
    case 110: return B110;
    case 134: return B134;
    case 150: return B150;
    case 200: return B200;
    case 300: return B300;
    case 600: return B600;
    case 1200: return B1200;
    case 1800: return B1800;
    case 2400: return B2400;
    case 4800: return B4800;
    case 9600: return B9600;
    case 19200: return B19200;
    case 38400: return B38400;
    case 57600: return B57600;
    case 115200: return B115200;
#ifdef B230400
    case 230400: return B230400;
#endif
#ifdef B460800
    case 460800: return B460800;
#endif
#ifdef B500000
    case 500000: return B500000;
#endif
#ifdef B576000
    case 576000: return B576000;
#endif
#ifdef B921600
    case 921600: return B921600;
#endif
#ifdef B1000000
    case 1000000: return B1000000;
#endif
#ifdef B1152000
    case 1152000: return B1152000;
#endif
#ifdef B1500000
    case 1500000: return B1500000;
#endif
#ifdef B2000000
    case 2000000: return B2000000;
#endif
#ifdef B2500000
    case 2500000: return B2500000;
#endif
#ifdef B3000000
    case 3000000: return B3000000;
#endif
#ifdef B3500000
    case 3500000: return B3500000;
#endif
#ifdef B4000000
    case 4000000: return B4000000;
#endif
    default:
        return (speed_t)0;
    }
}

int aerocom_set_baud_custom_linux(int fd, int baud);

static int set_baud(int fd, int baud) {
    if (baud < 1) {
        errno = EINVAL;
        return -1;
    }

    speed_t mapped = map_standard_baud(baud);
    if (mapped != (speed_t)0) {
        struct termios t;
        if (tcgetattr(fd, &t) != 0) {
            return -1;
        }
        if (cfsetispeed(&t, mapped) != 0 || cfsetospeed(&t, mapped) != 0) {
            return -1;
        }
        if (tcsetattr(fd, TCSANOW, &t) != 0) {
            return -1;
        }
        return 0;
    }

#ifdef __APPLE__
    {
        speed_t speed = (speed_t)baud;
        if (ioctl(fd, AEROCOM_IOSSIOSPEED, &speed) != 0) {
            return -1;
        }
        return 0;
    }
#elif defined(__linux__)
    return aerocom_set_baud_custom_linux(fd, baud);
#else
    errno = EINVAL;
    return -1;
#endif
}

int aerocom_pty_open(int *master_fd, char *slave_path, int path_len) {
    if (master_fd == NULL || slave_path == NULL || path_len < 8) {
        errno = EINVAL;
        return -1;
    }

    int fd = posix_openpt(O_RDWR | O_NOCTTY | O_NONBLOCK);
    if (fd < 0) {
        return -1;
    }

    int flags = fcntl(fd, F_GETFD);
    if (flags >= 0) {
        fcntl(fd, F_SETFD, flags | FD_CLOEXEC);
    }

    if (grantpt(fd) != 0 || unlockpt(fd) != 0) {
        int saved = errno;
        close(fd);
        errno = saved;
        return -1;
    }

#if defined(_GNU_SOURCE) && defined(__linux__)
    if (ptsname_r(fd, slave_path, (size_t)path_len) != 0) {
        int saved = errno;
        close(fd);
        errno = saved;
        return -1;
    }
#else
    {
        char *name = ptsname(fd);
        if (name == NULL) {
            int saved = errno;
            close(fd);
            errno = saved;
            return -1;
        }
        snprintf(slave_path, (size_t)path_len, "%s", name);
    }
#endif

    *master_fd = fd;
    return 0;
}

int aerocom_apply_config(int fd, int baud, int data_bits, int parity, int stop_bits, int flow) {
    struct termios t;
    if (tcgetattr(fd, &t) != 0) {
        return -1;
    }

    cfmakeraw(&t);
    t.c_cflag |= (tcflag_t)(CLOCAL | CREAD);
    t.c_cflag &= ~(tcflag_t)CSIZE;
    switch (data_bits) {
    case 5:
        t.c_cflag |= (tcflag_t)CS5;
        break;
    case 6:
        t.c_cflag |= (tcflag_t)CS6;
        break;
    case 7:
        t.c_cflag |= (tcflag_t)CS7;
        break;
    default:
        t.c_cflag |= (tcflag_t)CS8;
        break;
    }

    t.c_cflag &= ~(tcflag_t)(PARENB | PARODD);
#ifdef CMSPAR
    t.c_cflag &= ~(tcflag_t)CMSPAR;
#endif
    switch (parity) {
    case 1: /* even */
        t.c_cflag |= (tcflag_t)PARENB;
        break;
    case 2: /* odd */
        t.c_cflag |= (tcflag_t)(PARENB | PARODD);
        break;
    case 3: /* mark */
        t.c_cflag |= (tcflag_t)(PARENB | PARODD);
#ifdef CMSPAR
        t.c_cflag |= (tcflag_t)CMSPAR;
#endif
        break;
    case 4: /* space */
        t.c_cflag |= (tcflag_t)PARENB;
#ifdef CMSPAR
        t.c_cflag |= (tcflag_t)CMSPAR;
#endif
        break;
    default:
        break;
    }

    if (stop_bits >= 15) {
        t.c_cflag |= (tcflag_t)CSTOPB;
    } else {
        t.c_cflag &= ~(tcflag_t)CSTOPB;
    }

    t.c_iflag &= ~(tcflag_t)(IXON | IXOFF | IXANY);
    t.c_cflag &= ~(tcflag_t)CRTSCTS;
    if (flow == 1) {
        t.c_cflag |= (tcflag_t)CRTSCTS;
    } else if (flow == 2) {
        t.c_iflag |= (tcflag_t)(IXON | IXOFF);
    }

    t.c_cc[VMIN] = 0;
    t.c_cc[VTIME] = 0;

    if (tcsetattr(fd, TCSANOW, &t) != 0) {
        /* Hardware flow is the usual failure on PTYs; retry without it. */
        t.c_cflag &= ~(tcflag_t)CRTSCTS;
        if (tcsetattr(fd, TCSANOW, &t) != 0) {
            return -1;
        }
    }

    if (set_baud(fd, baud) != 0) {
        /* PTYs often cannot host a UART clock; framing still applied. */
        if (errno != ENOTTY && errno != EINVAL && errno != ENOSYS) {
            return -1;
        }
    }
    return 0;
}

int aerocom_set_modem(int fd, int dtr, int rts) {
    int status = 0;
    if (ioctl(fd, TIOCMGET, &status) != 0) {
        return -1;
    }
    if (dtr) {
        status |= TIOCM_DTR;
    } else {
        status &= ~TIOCM_DTR;
    }
    if (rts) {
        status |= TIOCM_RTS;
    } else {
        status &= ~TIOCM_RTS;
    }
    return ioctl(fd, TIOCMSET, &status);
}

int aerocom_get_modem(int fd, int *dtr, int *rts) {
    int status = 0;
    if (ioctl(fd, TIOCMGET, &status) != 0) {
        return -1;
    }
    if (dtr) {
        *dtr = (status & TIOCM_DTR) ? 1 : 0;
    }
    if (rts) {
        *rts = (status & TIOCM_RTS) ? 1 : 0;
    }
    return 0;
}

int aerocom_winsize(int fd, int *rows, int *cols) {
    struct winsize ws;
    memset(&ws, 0, sizeof(ws));
    if (ioctl(fd, TIOCGWINSZ, &ws) != 0) {
        return -1;
    }
    if (rows) {
        *rows = (int)ws.ws_row;
    }
    if (cols) {
        *cols = (int)ws.ws_col;
    }
    return 0;
}

static struct termios g_saved_tty;
static int g_saved_fd = -1;
static int g_has_saved = 0;

int aerocom_tty_save(int fd) {
    if (tcgetattr(fd, &g_saved_tty) != 0) {
        return -1;
    }
    g_saved_fd = fd;
    g_has_saved = 1;
    return 0;
}

int aerocom_tty_enter_raw(int fd) {
    struct termios t;
    if (tcgetattr(fd, &t) != 0) {
        return -1;
    }
    cfmakeraw(&t);
    t.c_cc[VMIN] = 0;
    t.c_cc[VTIME] = 0;
    return tcsetattr(fd, TCSANOW, &t);
}

int aerocom_tty_restore(void) {
    if (!g_has_saved) {
        errno = EINVAL;
        return -1;
    }
    int rc = tcsetattr(g_saved_fd, TCSANOW, &g_saved_tty);
    g_has_saved = 0;
    g_saved_fd = -1;
    return rc;
}
