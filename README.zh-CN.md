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
  <p><strong>一个 TUI，一颗能分享的串口。</strong><br />虚拟 PTY 名为 <code>ttyMock*</code>，也可挂真实 UART —— 左 RX，右 TX。</p>
</div>

---

AeroComCLI 是给长期对着 UART 板、固件控制台和协议联调的人用的原生 Swift 命令行。默认创建一对 POSIX 伪终端，让别的程序像打开串口一样打开它；也可以挂到真实设备。波特率、数据位、校验、停止位、流控、DTR/RTS、ASCII/HEX、换行，都在同一张面板里改。

免费、开源。没有 Electron，也没有 GUI 框架 —— 在 **macOS** 和 **Linux** 的真实终端里跑。

**界面语言：** English · 中文（`--lang en|zh`，或跟随 `LANG`）

---

## 为什么选 AeroComCLI

桌面串口助手往往是沉重的窗口程序；`screen` / `minicom` 又没有左右分栏日志。虚拟口多半是随手一条 `socat`，路径记不住。能在 Darwin 和 Linux 上都正经写 termios 的 Swift CLI 很少见。

AeroComCLI 走另一条路：

| | |
| --- | --- |
| **虚拟口，稳定名字** | PTY 对外叫 `ttyMock0`、`ttyMock1`… —— 能写 `/dev` 就用 `/dev/ttyMock*`，否则 `/tmp/ttyMock*`。 |
| **按调试习惯分屏** | 左窗收、右窗发。HEX 或 ASCII，带时间戳和字节计数。 |
| **一个快捷键管完全部参数** | Ctrl+F2（macOS 上 F2 同样打开）同时改波特率、帧格式、流控、DTR/RTS、换行、回环和节流。 |
| **需要时挂真串口** | `aero-com open /dev/cu.*` 或 `/dev/ttyUSB*`，同一套界面。 |
| **波特率有时间意义** | TX 按当前帧节流（`8N1` 每字节 10 bit），9600 不会瞬间倒出一兆数据。 |
| **开源，没有付费墙** | MIT 许可。Swift + POSIX PTY / termios。 |

---

## 对比

| | **AeroComCLI** | `screen` / `minicom` | `socat` PTY | GUI 串口助手 |
| --- | :---: | :---: | :---: | --- |
| **macOS + Linux** | ● | ● | ● | 多为单系统 |
| **稳定 `ttyMock*` 名** | ● | | 自己做链接 | |
| **左右 RX / TX 分栏** | ● | | | ● |
| **现场改波特率 / 8N1 / 流控** | ● | 有限 | | ● |
| **波特率节流** | ● | 仅硬件 | 瞬时 | 仅硬件 |
| **回环自测** | ● | | | 部分有 |
| **打开真实 UART** | ● | ● | | ● |
| **许可** | MIT | GPL / 混合 | GPL | 多为收费 |
| **界面** | 原生 TUI | TTY | 无 | 窗口 |

AeroComCLI 不是逻辑分析仪，也不是 USB-CDC 内核驱动，更不替代 AeroTerm 的整套工作台。它是你需要「能分享的模拟串口」或终端里分栏收发时，随手拉起来的那个 CLI。

---

## 能做什么

<table>
<tr>
<td width="50%" valign="top">

### 虚拟串口

| | |
| --- | --- |
| **PTY 一对** | `posix_openpt` 的 master 留在 TUI 里；对端打开的是 slave。 |
| **ttyMock\*** | 稳定符号链接，AeroTerm、`screen` 或脚本不必去追 `/dev/ttys*` / `/dev/pts/*`。 |
| **回环** | 没有对端时，把 TX 同时画到左窗。 |

</td>
<td width="50%" valign="top">

### 帧格式与时序

| | |
| --- | --- |
| **8N1 等** | 数据位 5–8，校验 none/even/odd/mark/space，停止位 1 / 1.5 / 2，流控 none / RTS-CTS / XON-XOFF。 |
| **DTR / RTS** | 内核接受时通过 `TIOCMSET` 拉线。 |
| **节流** | TX 令牌桶：起始位 + 数据位 + 校验 + 停止位，按所选波特率吐出。 |

</td>
</tr>
<tr>
<td width="50%" valign="top">

### 工作台

| | |
| --- | --- |
| **左 RX / 右 TX** | 跟随尾部、PgUp/PgDn 滚动、Ctrl+K 清空。 |
| **ASCII 或 HEX** | 发送 `AT+GMR` 或 `48 65 6C 6C 6F`；换行 CRLF / CR / LF / 无。 |
| **Ctrl+F2** | 一张面板覆盖全部串口属性。 |

</td>
<td width="50%" valign="top">

### 硬件

| | |
| --- | --- |
| **macOS** | 列出 `/dev/cu.*`。 |
| **Linux** | 列出 `ttyUSB` / `ttyACM` / `ttyS` / `ttyAMA`。 |
| **同一套 TUI** | `aero-com open <path>` —— 没有虚拟名，分栏和参数一样。 |

</td>
</tr>
</table>

---

## 开始使用

需要 **Swift 5.10+**。发布二进制按内核-架构放在 `output/<kernel>-<arch>/`：

| 主机 | 产物 |
| --- | --- |
| macOS Apple Silicon | `output/darwin-arm64/aero-com` |
| macOS Intel | `output/darwin-x86_64/aero-com` |
| Linux ARM64 | `output/linux-aarch64/aero-com` |
| Linux x86_64 | `output/linux-x86_64/aero-com` |

```bash
git clone <this-repo> AeroComCLI
cd AeroComCLI
make output                 # 当前机器，例如 darwin-arm64
make linux-aarch64          # Docker linux/arm64 + swift:6.2
./output/darwin-arm64/aero-com --lang zh
```

1. 启动 `aero-com`（默认就是虚拟口）。
2. 看顶栏路径，一般是 `/tmp/ttyMock0`。
3. 另开终端或在 AeroTerm 里用相同波特率打开该路径。
4. 右边输入、Enter 发送；对端数据出现在左边。

`Ctrl+F2` 参数 · `F1` 帮助 · `Tab` 焦点 · `Ctrl+Q` 退出

```bash
aero-com                              # 虚拟 ttyMock*
aero-com virtual --baud 115200
aero-com open /dev/cu.usbserial-XXX
aero-com list
screen /tmp/ttyMock0 115200
```

常用选项：`--baud` `--bits` `--parity` `--stop` `--flow` `--eol` `--hex` `--loopback` `--no-pace` `--link` `--lang`。

不打包、只编译：`swift build -c release`（产物在 `.build/`）。

---

## 许可

AeroComCLI 以 [MIT License](LICENSE) 发布。

POSIX PTY、`termios` 和 `ioctl` 经过小的 C 兼容层（`CSerialCompat`），Darwin 与 Linux 共用一棵树。感谢 Swift 与宿主 C 库的维护者。
