<div align="center">
  <img src="Assets/readme-hero.png" alt="AeroComCLI" width="100%" />
  <p>
    <a href="README.md">English</a>
    ·
    <a href="README.zh-CN.md">中文-中国（zh-cn）</a>
  </p>
  <p>
    <img alt="macOS 13+" src="https://img.shields.io/badge/macOS-13%2B-111827?logo=apple&logoColor=white" />
    <img alt="Linux" src="https://img.shields.io/badge/Linux-glibc-111827?logo=linux&logoColor=white" />
    <img alt="Apple Silicon, Intel, and ARM64" src="https://img.shields.io/badge/arch-arm64%20%7C%20aarch64%20%7C%20x86__64-6366f1" />
    <img alt="Swift 5.10+" src="https://img.shields.io/badge/Swift-5.10%2B-F05138?logo=swift&logoColor=white" />
    <img alt="License MIT" src="https://img.shields.io/badge/License-MIT-22c55e" />
  </p>
  <p><strong>One TUI. A serial port you can share.</strong><br />Virtual PTY named <code>ttyMock*</code>, or a real UART — left RX, right TX.</p>
</div>

---

AeroComCLI is a native Swift CLI for people who live on UART boards, firmware consoles, and protocol bring-up. It creates a POSIX pseudo-terminal that other tools can open like a serial device, or it attaches to a real port. Baud, data bits, parity, stop bits, flow control, DTR/RTS, ASCII/HEX, and line ending are edited in one panel.

It is free and open source. No Electron, no GUI toolkit — a raw terminal workbench that runs on **macOS** and **Linux**.

**Languages:** English · 中文 (`--lang en|zh`, or follow `LANG`)

---

## Why AeroComCLI

Serial testers on the desktop are either heavy GUI apps or a naked `screen`/`minicom` with no split log. Virtual ports are usually a one-off `socat` line you have to remember. Cross-platform Swift CLIs that actually speak termios on both Darwin and Linux are rare.

AeroComCLI is the opposite bet:

| | |
| --- | --- |
| **Virtual port, stable name** | A PTY pair exposed as `ttyMock0`, `ttyMock1`, … — prefer `/dev/ttyMock*` when writable, otherwise `/tmp/ttyMock*`. |
| **Split the way you debug** | Left pane receives, right pane sends. HEX or ASCII, timestamps, byte counts. |
| **One chord for every setting** | Ctrl+F2 (F2 on macOS) edits baud, frame, flow, DTR/RTS, EOL, loopback, and baud pacing together. |
| **Real UART when you need it** | `aero-com open /dev/cu.*` or `/dev/ttyUSB*` uses the same TUI. |
| **Baud that means something** | TX is paced to the current frame (`8N1` → 10 bits/byte) so a 9600 port does not dump a megabyte instantly. |
| **Open source, no paywall** | MIT licensed. Native Swift, POSIX PTY + termios. |

---

## How it compares

| | **AeroComCLI** | `screen` / `minicom` | `socat` PTY | GUI 串口助手 |
| --- | :---: | :---: | :---: | --- |
| **macOS + Linux** | ● | ● | ● | Often one OS |
| **Stable `ttyMock*` name** | ● | | Manual symlink | |
| **Split RX / TX panes** | ● | | | ● |
| **Live baud / 8N1 / flow** | ● | Limited | | ● |
| **Baud-rate pacing** | ● | Hardware only | Instant | Hardware only |
| **Loopback self-test** | ● | | | Sometimes |
| **Attach real UART** | ● | ● | | ● |
| **License** | MIT | GPL / mixed | GPL | Often paid |
| **UI** | Native TUI | TTY | None | Windowed |

AeroComCLI is not a logic analyzer, a USB-CDC kernel driver, or a replacement for AeroTerm’s full workbench. It is the small CLI you run when you need a shareable mock serial port or a split tester in the terminal.

---

## What you can do

<table>
<tr>
<td width="50%" valign="top">

### Virtual serial

| | |
| --- | --- |
| **PTY pair** | `posix_openpt` master stays in the TUI; the slave is what the other process opens. |
| **ttyMock\*** | Symlink with a stable name so AeroTerm, `screen`, or your script does not chase `/dev/ttys*` / `/dev/pts/*`. |
| **Loopback** | Echo TX into the RX pane when no peer is attached. |

</td>
<td width="50%" valign="top">

### Frame & timing

| | |
| --- | --- |
| **8N1 and friends** | 5–8 data bits, none/even/odd/mark/space, 1 / 1.5 / 2 stop, none / RTS-CTS / XON-XOFF. |
| **DTR / RTS** | Applied via `TIOCMSET` when the kernel accepts them. |
| **Pacing** | Software token bucket on TX: start + data + parity + stop bits at the selected baud. |

</td>
</tr>
<tr>
<td width="50%" valign="top">

### Workbench

| | |
| --- | --- |
| **RX left / TX right** | Follow-tail logs, PgUp/PgDn scroll, Ctrl+K clear. |
| **ASCII or HEX** | Send `AT+GMR` or `48 65 6C 6C 6F`; CRLF / CR / LF / none. |
| **Ctrl+F2** | One overlay for every serial property. |

</td>
<td width="50%" valign="top">

### Hardware

| | |
| --- | --- |
| **macOS** | Lists `/dev/cu.*`. |
| **Linux** | Lists `ttyUSB` / `ttyACM` / `ttyS` / `ttyAMA`. |
| **Same TUI** | `aero-com open <path>` — no virtual name, same panes and settings. |

</td>
</tr>
</table>

---

## Getting started

Needs **Swift 5.10+**. Release binaries land under `output/<kernel>-<arch>/`:

| Host | Binary |
| --- | --- |
| macOS Apple Silicon | `output/darwin-arm64/aero-com` |
| macOS Intel | `output/darwin-x86_64/aero-com` |
| Linux ARM64 | `output/linux-aarch64/aero-com` |
| Linux x86_64 | `output/linux-x86_64/aero-com` |

```bash
git clone <this-repo> AeroComCLI
cd AeroComCLI
make output                 # this machine, e.g. darwin-arm64
make linux-aarch64          # Docker linux/arm64 + swift:6.2
./output/darwin-arm64/aero-com --lang zh
```

1. Start `aero-com` (virtual mode is the default).
2. Read the path in the header — usually `/tmp/ttyMock0`.
3. In another terminal or in AeroTerm, open that path at the same baud.
4. Type on the right, Enter to send; the peer appears on the left.

`Ctrl+F2` settings · `F1` help · `Tab` focus · `Ctrl+Q` quit

```bash
aero-com                              # virtual ttyMock*
aero-com virtual --baud 115200
aero-com open /dev/cu.usbserial-XXX
aero-com list
screen /tmp/ttyMock0 115200
```

Common flags: `--baud` `--bits` `--parity` `--stop` `--flow` `--eol` `--hex` `--loopback` `--no-pace` `--link` `--lang`.

From source without packaging: `swift build -c release` (binary under `.build/`).

---

## License

AeroComCLI is released under the [MIT License](LICENSE).

POSIX PTY, `termios`, and `ioctl` are used through a small C shim (`CSerialCompat`) so Darwin and Linux stay in one tree. Thank you to the maintainers of Swift and the host C libraries this sits on.
