#if defined(__linux__)

#include <asm/termbits.h>
#include <errno.h>
#include <sys/ioctl.h>

int aerocom_set_baud_custom_linux(int fd, int baud) {
    struct termios2 t2;
    if (ioctl(fd, TCGETS2, &t2) != 0) {
        return -1;
    }
    t2.c_cflag &= ~CBAUD;
    t2.c_cflag |= BOTHER;
    t2.c_ispeed = (speed_t)baud;
    t2.c_ospeed = (speed_t)baud;
    return ioctl(fd, TCSETS2, &t2);
}

#else

int aerocom_set_baud_custom_linux(int fd, int baud) {
    (void)fd;
    (void)baud;
    return -1;
}

#endif
