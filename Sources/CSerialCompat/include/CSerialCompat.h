#ifndef AEROCOM_CSERIAL_COMPAT_H
#define AEROCOM_CSERIAL_COMPAT_H

#ifdef __cplusplus
extern "C" {
#endif

int aerocom_pty_open(int *master_fd, char *slave_path, int path_len);

/*
 * Apply raw 8-bit serial framing.
 * parity: 0 none, 1 even, 2 odd, 3 mark, 4 space
 * stop_bits: 10 = 1, 15 = 1.5, 20 = 2
 * flow: 0 none, 1 rtscts, 2 xonxoff
 */
int aerocom_apply_config(int fd, int baud, int data_bits, int parity, int stop_bits, int flow);

int aerocom_set_modem(int fd, int dtr, int rts);
int aerocom_get_modem(int fd, int *dtr, int *rts);

int aerocom_winsize(int fd, int *rows, int *cols);

int aerocom_tty_save(int fd);
int aerocom_tty_enter_raw(int fd);
int aerocom_tty_restore(void);

#ifdef __cplusplus
}
#endif

#endif
