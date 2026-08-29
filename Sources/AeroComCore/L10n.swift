import Foundation

public struct L10n: Sendable {
    public let chinese: Bool

    public init(locale: String? = nil) {
        let tag = (locale ?? Locale.current.identifier).lowercased()
        self.chinese = tag.contains("zh")
    }

    public func t(_ en: String, _ zh: String) -> String {
        chinese ? zh : en
    }

    public var helpText: String {
        if chinese {
            return """
            AeroComCLI — 模拟串口工作台 (macOS / Linux)

            用法:
              aero-com [选项] [virtual]
              aero-com [选项] open <设备路径>
              aero-com list

            模式:
              virtual          创建一对伪终端，作为虚拟串口 (默认)
              open <path>      打开真实串口
              list             列出本机串口

            选项:
              --baud, -b <n>   波特率 (默认 115200)
              --bits <5-8>     数据位 (默认 8)
              --parity <mode>  none|even|odd|mark|space
              --stop <n>       1|1.5|2
              --flow <mode>    none|rtscts|xonxoff
              --eol <mode>     none|cr|lf|crlf (默认 crlf)
              --hex            以 HEX 发送/显示
              --loopback       本端回环 (TX 同时写入 RX 窗)
              --no-pace        关闭波特率节流
              --no-dtr/--no-rts
              --link <path>    自定义符号链接（默认 ttyMock0, ttyMock1, ...）
              --ascii-ui       使用 ASCII 边框
              --lang <en|zh>
              -h, --help

            分屏:
              左窗 RX 接收，右窗 TX 发送。
              Tab 切换焦点  Enter 发送  Ctrl+Q 退出
              Ctrl+F2 统一管理全部串口参数
            """
        }
        return """
        AeroComCLI — virtual serial workbench (macOS / Linux)

        Usage:
          aero-com [options] [virtual]
          aero-com [options] open <device>
          aero-com list

        Modes:
          virtual          create a PTY pair as a virtual serial port (default)
          open <path>      open a real serial device
          list             list serial devices

        Options:
          --baud, -b <n>   baud rate (default 115200)
          --bits <5-8>     data bits (default 8)
          --parity <mode>  none|even|odd|mark|space
          --stop <n>       1|1.5|2
          --flow <mode>    none|rtscts|xonxoff
          --eol <mode>     none|cr|lf|crlf (default crlf)
          --hex            send/display as HEX
          --loopback       echo TX into the RX pane
          --no-pace        disable baud pacing
          --no-dtr/--no-rts
          --link <path>    custom symlink (default ttyMock0, ttyMock1, ...)
          --ascii-ui       ASCII box drawing
          --lang <en|zh>
          -h, --help

        Split view:
          Left pane receives, right pane sends.
          Tab focus  Enter send  Ctrl+Q quit
          Ctrl+F2 manage all serial settings
        """
    }

    public var tuiHelp: String {
        if chinese {
            return """
            左 RX 接收，右 TX 发送。
            Tab 切换焦点    Enter 发送
            Ctrl+F2 串口参数（波特率/数据位/校验/停止位/
                    流控/DTR/RTS/ASCII·HEX/换行/回环/节流）
            ↑↓ 选择参数  ←→ 修改  数字键改波特率
            Enter 应用    Esc 取消
            PgUp/PgDn 滚动    Ctrl+K 清空当前窗
            Ctrl+Q 退出
            虚拟设备名: ttyMock0, ttyMock1, ...
            """
        }
        return """
        Left RX receive, right TX send.
        Tab focus     Enter send
        Ctrl+F2 serial settings (baud/bits/parity/stop/
                flow/DTR/RTS/ASCII·HEX/EOL/loopback/pace)
        ↑↓ select  ←→ change  type digits for baud
        Enter apply   Esc cancel
        PgUp/PgDn scroll    Ctrl+K clear pane
        Ctrl+Q quit
        Virtual name: ttyMock0, ttyMock1, ...
        """
    }
}
