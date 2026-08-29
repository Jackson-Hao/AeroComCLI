import Foundation

#if canImport(Darwin)
import Darwin
#else
import Glibc
#endif

private var gInterrupt = false

public enum AeroComApp {
    public static func main(arguments: [String] = Array(CommandLine.arguments.dropFirst())) -> Int32 {
        let l10n: L10n
        do {
            let options = try CLIOptions.parse(arguments)
            l10n = L10n(locale: options.localeOverride)
            switch options.command {
            case .help:
                fputs(l10n.helpText + "\n", stdout)
                return 0
            case .list:
                return listPorts(l10n: l10n)
            case .virtual:
                return run(options: options, l10n: l10n)
            case .open(let path):
                return run(options: options, l10n: l10n, hardwarePath: path)
            }
        } catch {
            let locale = L10n()
            fputs("\(error)\n\n\(locale.helpText)\n", stderr)
            return 2
        }
    }

    private static func listPorts(l10n: L10n) -> Int32 {
        let ports = PortScan.list()
        if ports.isEmpty {
            fputs(l10n.t("No serial ports found.\n", "未找到串口设备。\n"), stdout)
            return 0
        }
        for port in ports {
            fputs("\(port.path)\t\(port.name)\n", stdout)
        }
        return 0
    }

    private static func run(options: CLIOptions, l10n: L10n, hardwarePath: String? = nil) -> Int32 {
        let port: SerialEndpoint
        do {
            if let hardwarePath {
                port = try HardwareSerialPort(path: hardwarePath, config: options.config)
            } else {
                port = try VirtualSerialPort(config: options.config, linkPath: options.linkPath)
            }
        } catch {
            fputs("\(error)\n", stderr)
            return 1
        }
        defer { port.close() }

        let terminal = TerminalIO(asciiUI: options.asciiUI)
        do {
            try terminal.enterRaw()
        } catch {
            fputs("\(error)\n", stderr)
            return 1
        }
        defer { terminal.leave() }

        signal(SIGINT) { _ in
            gInterrupt = true
        }

        var workbench = Workbench(
            config: options.config,
            path: port.displayPath,
            mode: port.kind,
            asciiUI: options.asciiUI,
            linkPath: port.kind == .virtual ? port.displayPath : nil,
            l10n: l10n
        )
        if port.kind == .virtual {
            let slaveHint: String
            if let virtual = port as? VirtualSerialPort, virtual.slavePath != virtual.displayPath {
                slaveHint = " (\(virtual.slavePath))"
            } else {
                slaveHint = ""
            }
            workbench.appendSystem(
                l10n.t(
                    "Virtual serial: \(port.displayPath)\(slaveHint)",
                    "虚拟串口: \(port.displayPath)\(slaveHint)"
                )
            )
            workbench.appendSystem(
                l10n.t(
                    "Open this path from another terminal or from AeroTerm. Ctrl+F2 edits all serial settings.",
                    "可在其他终端或 AeroTerm 中打开该路径。Ctrl+F2 统一修改全部串口参数。"
                )
            )
        } else {
            workbench.appendSystem(
                l10n.t("Opened \(port.displayPath)", "已打开 \(port.displayPath)")
            )
        }

        var parser = InputParser()
        var pacer = BytePacer()
        var lastRender = Date().timeIntervalSince1970
        var dirty = true
        var idleEscape = false

        while workbench.running && !gInterrupt {
            let ready = FDPoll.wait(fds: [STDIN_FILENO, port.fd], timeoutMs: 20)
            let now = Date().timeIntervalSince1970

            if ready.contains(STDIN_FILENO) {
                let incoming = terminal.readStdin()
                if !incoming.isEmpty {
                    parser.push(incoming)
                    idleEscape = false
                    while let key = parser.next() {
                        let event = workbench.handle(key)
                        if apply(event, port: port, workbench: &workbench, pacer: &pacer, now: now) {
                            workbench.running = false
                        }
                        dirty = true
                    }
                }
            } else if parser.hasPending {
                if idleEscape, let key = parser.flushEscapeIfIdle() {
                    let event = workbench.handle(key)
                    if apply(event, port: port, workbench: &workbench, pacer: &pacer, now: now) {
                        workbench.running = false
                    }
                    dirty = true
                }
                idleEscape = true
            } else {
                idleEscape = false
            }

            let inbound = port.readAvailable()
            if !inbound.isEmpty {
                workbench.appendRX(inbound)
                dirty = true
            }

            let paced = pacer.popReady(
                now: now,
                baud: workbench.config.baud,
                bitsPerByte: workbench.config.bitsPerByte,
                enabled: workbench.config.paceBaud
            )
            if !paced.isEmpty {
                let written = port.write(paced)
                if written < paced.count {
                    workbench.appendError(l10n.t("short write", "写入不完整"))
                    dirty = true
                }
            }

            if dirty || now - lastRender > 0.2 {
                let size = terminal.size
                let frame = workbench.render(rows: size.rows, cols: size.cols)
                terminal.writeRaw(
                    frame.frame
                        + ANSI.move(frame.cursorRow, frame.cursorCol)
                        + ANSI.showCursor()
                )
                lastRender = now
                dirty = false
            }
        }

        return 0
    }

    @discardableResult
    private static func apply(
        _ event: WorkbenchEvent,
        port: SerialEndpoint,
        workbench: inout Workbench,
        pacer: inout BytePacer,
        now: TimeInterval
    ) -> Bool {
        switch event {
        case .none:
            return false
        case .quit:
            return true
        case .send(let data):
            workbench.appendTX(data)
            if workbench.config.loopback {
                workbench.appendRX(data)
            }
            pacer.enqueue(data)
            if pacer.queuedCount == data.count {
                pacer.resetClock(now: now)
            }
            return false
        case .applyConfig:
            do {
                try port.apply(workbench.config)
            } catch {
                workbench.appendError(String(describing: error))
            }
            return false
        }
    }
}
