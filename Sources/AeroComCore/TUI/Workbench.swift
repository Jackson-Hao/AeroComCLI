import Foundation

public enum PaneFocus {
    case rx
    case tx
}

public enum Overlay {
    case none
    case help
    case settings
}

private enum SettingsField: Int, CaseIterable {
    case baud
    case dataBits
    case parity
    case stopBits
    case flow
    case dtr
    case rts
    case payload
    case eol
    case loopback
    case pace
    case device
}

public enum WorkbenchEvent {
    case none
    case quit
    case send(Data)
    case applyConfig
}

public struct Workbench {
    public var config: SerialConfig
    public var running = true
    public var focus: PaneFocus = .tx
    public var overlay: Overlay = .none
    public var status: String = ""
    public var rxBytes = 0
    public var txBytes = 0
    public var path: String
    public var mode: WorkbenchMode
    public var asciiUI: Bool
    public var linkPath: String?

    private var rxLog: [LogEntry] = []
    private var txLog: [LogEntry] = []
    private var input: String = ""
    private var inputCursor: Int = 0
    private var settingsDraft: SerialConfig = .default
    private var settingsField: SettingsField = .baud
    private var baudDraft: String = ""
    private var rxScroll: Int = 0
    private var txScroll: Int = 0
    private let l10n: L10n
    private let clock: DateFormatter
    private let maxEntries = 2000

    public init(
        config: SerialConfig,
        path: String,
        mode: WorkbenchMode,
        asciiUI: Bool,
        linkPath: String?,
        l10n: L10n
    ) {
        self.config = config
        self.path = path
        self.mode = mode
        self.asciiUI = asciiUI
        self.linkPath = linkPath
        self.l10n = l10n
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH:mm:ss.SSS"
        self.clock = formatter
        self.status = l10n.t("Ready", "就绪")
    }

    public mutating func appendRX(_ data: Data) {
        guard !data.isEmpty else { return }
        rxBytes += data.count
        rxLog.append(LogEntry(direction: .rx, payload: data))
        trim(&rxLog)
        if rxScroll > 0 {
            rxScroll += 1
        }
    }

    public mutating func appendTX(_ data: Data) {
        guard !data.isEmpty else { return }
        txBytes += data.count
        txLog.append(LogEntry(direction: .tx, payload: data))
        trim(&txLog)
        if txScroll > 0 {
            txScroll += 1
        }
    }

    public mutating func appendSystem(_ text: String) {
        rxLog.append(LogEntry(direction: .system, text: text))
        trim(&rxLog)
    }

    public mutating func appendError(_ text: String) {
        rxLog.append(LogEntry(direction: .error, text: text))
        status = text
        trim(&rxLog)
    }

    public mutating func handle(_ key: Key) -> WorkbenchEvent {
        if overlay == .help {
            if key == .escape || key == .enter || key == .function(1) {
                overlay = .none
            }
            if case .ctrlFunction(2) = key {
                openSettings()
                return .none
            }
            if case .ctrl(0x11) = key { return .quit }
            if case .ctrl(0x03) = key { return .quit }
            return .none
        }
        if overlay == .settings {
            return handleSettings(key)
        }

        switch key {
        case .ctrl(0x11), .ctrl(0x03):
            return .quit
        case .function(1):
            overlay = .help
            return .none
        case .function(2), .ctrlFunction(2):
            // Ctrl+F2 is the settings chord; plain F2 is the same panel
            // because macOS maps Ctrl+F2 to "move focus to menu bar".
            openSettings()
            return .none
        case .tab:
            focus = focus == .tx ? .rx : .tx
            return .none
        case .ctrl(0x0C):
            return .none
        case .ctrl(0x0B):
            if focus == .rx {
                rxLog.removeAll(keepingCapacity: true)
                rxScroll = 0
            } else {
                txLog.removeAll(keepingCapacity: true)
                txScroll = 0
                input = ""
                inputCursor = 0
            }
            return .none
        case .ctrl(0x15):
            input = ""
            inputCursor = 0
            return .none
        case .pageUp:
            if focus == .rx { rxScroll += 5 } else { txScroll += 5 }
            return .none
        case .pageDown:
            if focus == .rx { rxScroll = max(0, rxScroll - 5) } else { txScroll = max(0, txScroll - 5) }
            return .none
        default:
            break
        }

        if focus == .tx {
            return handleTX(key)
        }
        return handleRXNav(key)
    }

    public func render(rows: Int, cols: Int) -> (frame: String, cursorRow: Int, cursorCol: Int) {
        let rows = max(rows, 12)
        let cols = max(cols, 60)
        let box = BoxGlyph.chars(ascii: asciiUI)
        let leftOuter = cols / 2
        let rightOuter = cols - leftOuter
        let leftInner = max(4, leftOuter - 2)
        let rightInner = max(4, rightOuter - 2)
        let contentTop = 2
        let contentBottom = rows - 3
        let contentHeight = max(3, contentBottom - contentTop + 1)

        var lines = Array(repeating: "", count: rows)
        let title = headerTitle(width: cols - 2, box: box)
        lines[0] = color(ANSI.cyan + ANSI.bold, "\(box.tl)\(title)\(box.tr)")

        let rxTitle = paneTitle(
            side: .rx,
            width: leftInner,
            label: l10n.t("RX  receive", "RX  接收"),
            bytes: rxBytes
        )
        let txTitle = paneTitle(
            side: .tx,
            width: rightInner,
            label: l10n.t("TX  send", "TX  发送"),
            bytes: txBytes
        )
        lines[1] = "\(box.v)\(rxTitle)\(box.v)\(txTitle)\(box.v)"

        let rxLines = visualLines(rxLog, width: leftInner)
        let txHistory = visualLines(txLog, width: rightInner)
        let prompt = composeLine(width: rightInner)
        var txBody = txHistory
        if txBody.count > contentHeight - 1 {
            let extra = txScroll
            let end = max(contentHeight - 1, txBody.count - extra)
            let start = max(0, end - (contentHeight - 1))
            txBody = Array(txBody[start..<end])
        }
        while txBody.count < contentHeight - 1 {
            txBody.append("")
        }
        txBody.append(prompt)

        var rxBody = rxLines
        if rxBody.count > contentHeight {
            let extra = rxScroll
            let end = max(contentHeight, rxBody.count - extra)
            let start = max(0, end - contentHeight)
            rxBody = Array(rxBody[start..<end])
        }
        while rxBody.count < contentHeight {
            rxBody.append("")
        }

        for i in 0..<contentHeight {
            let row = contentTop + i
            let left = DisplayWidth.pad(rxBody[i], width: leftInner)
            let right = DisplayWidth.pad(txBody[i], width: rightInner)
            let leftPaint = i < rxBody.count ? colorizeLog(rxBody[i], side: .rx, width: leftInner) : left
            let rightPaint: String
            if i == contentHeight - 1 {
                rightPaint = color(ANSI.yellow + ANSI.bold, right)
            } else {
                rightPaint = colorizeLog(txBody[i], side: .tx, width: rightInner)
            }
            lines[row] = "\(box.v)\(leftPaint)\(box.v)\(rightPaint)\(box.v)"
        }

        let bottomFill = String(repeating: box.h, count: cols - 2)
        var bottom = Array(bottomFill)
        if leftOuter - 1 < bottom.count {
            bottom[leftOuter - 1] = box.bj
        }
        lines[rows - 2] = "\(box.bl)\(String(bottom))\(box.br)"
        lines[rows - 1] = color(ANSI.dim, footer(width: cols))

        var cursorRow = contentTop + contentHeight
        var cursorCol = leftOuter + 4 + DisplayWidth.of(String(input.prefix(inputCursor)))
        if overlay != .none {
            drawOverlay(over: &lines, rows: rows, cols: cols)
            cursorRow = rows / 2
            cursorCol = cols / 2
        }

        var frame = ANSI.hideCursor() + ANSI.move(1, 1)
        for (idx, line) in lines.enumerated() {
            frame += ANSI.move(idx + 1, 1) + line + ANSI.clearLine()
        }
        return (frame, cursorRow, cursorCol)
    }

    private mutating func openSettings() {
        settingsDraft = config
        settingsField = .baud
        baudDraft = "\(config.baud)"
        overlay = .settings
    }

    private mutating func commitBaudDraft() {
        if let value = Int(baudDraft), value > 0 {
            settingsDraft.baud = value
            baudDraft = "\(value)"
        } else {
            baudDraft = "\(settingsDraft.baud)"
        }
    }

    private mutating func handleSettings(_ key: Key) -> WorkbenchEvent {
        switch key {
        case .escape, .ctrlFunction(2):
            overlay = .none
            return .none
        case .enter:
            commitBaudDraft()
            config = settingsDraft
            overlay = .none
            status = l10n.t("Serial settings applied", "串口参数已应用")
            return .applyConfig
        case .up:
            commitBaudDraft()
            settingsField = cycle(SettingsField.allCases.reversed(), from: settingsField)
            return .none
        case .down, .tab:
            commitBaudDraft()
            settingsField = cycle(SettingsField.allCases, from: settingsField)
            return .none
        case .left:
            nudgeSettings(-1)
            return .none
        case .right:
            nudgeSettings(1)
            return .none
        case .backspace:
            if settingsField == .baud, !baudDraft.isEmpty {
                baudDraft.removeLast()
            }
            return .none
        case .text(let text):
            if settingsField == .baud {
                baudDraft.append(contentsOf: text.filter(\.isNumber))
            }
            return .none
        case .ctrl(0x11), .ctrl(0x03):
            return .quit
        default:
            return .none
        }
    }

    private mutating func nudgeSettings(_ offset: Int) {
        switch settingsField {
        case .baud:
            settingsDraft.baud = settingsDraft.cyclingBaud(offset: offset)
            baudDraft = "\(settingsDraft.baud)"
        case .dataBits:
            settingsDraft.dataBits = cycle(SerialDataBits.allCases, from: settingsDraft.dataBits, offset: offset)
        case .parity:
            settingsDraft.parity = cycle(SerialParity.allCases, from: settingsDraft.parity, offset: offset)
        case .stopBits:
            settingsDraft.stopBits = cycle(SerialStopBits.allCases, from: settingsDraft.stopBits, offset: offset)
        case .flow:
            settingsDraft.flowControl = cycle(SerialFlowControl.allCases, from: settingsDraft.flowControl, offset: offset)
        case .dtr:
            settingsDraft.dtr.toggle()
        case .rts:
            settingsDraft.rts.toggle()
        case .payload:
            settingsDraft.payloadMode = cycle(PayloadMode.allCases, from: settingsDraft.payloadMode, offset: offset)
        case .eol:
            settingsDraft.lineEnding = cycle(LineEnding.allCases, from: settingsDraft.lineEnding, offset: offset)
        case .loopback:
            settingsDraft.loopback.toggle()
        case .pace:
            settingsDraft.paceBaud.toggle()
        case .device:
            break
        }
    }

    private mutating func handleTX(_ key: Key) -> WorkbenchEvent {
        switch key {
        case .enter:
            let raw = input
            input = ""
            inputCursor = 0
            switch HexCoding.encodePayload(raw, mode: config.payloadMode, lineEnding: config.lineEnding) {
            case .success(let data):
                return .send(data)
            case .failure:
                appendError("invalid hex")
                return .none
            }
        case .backspace:
            deleteBackward()
            return .none
        case .delete:
            deleteForward()
            return .none
        case .left:
            if inputCursor > 0 { inputCursor -= 1 }
            return .none
        case .right:
            if inputCursor < input.count { inputCursor += 1 }
            return .none
        case .home, .ctrl(0x01):
            inputCursor = 0
            return .none
        case .end, .ctrl(0x05):
            inputCursor = input.count
            return .none
        case .up:
            if let last = txLog.last, let text = String(data: last.payload, encoding: .utf8) {
                input = text.trimmingCharacters(in: CharacterSet(charactersIn: "\r\n"))
                inputCursor = input.count
            }
            return .none
        case .text(let text):
            insert(text)
            return .none
        default:
            return .none
        }
    }

    private mutating func handleRXNav(_ key: Key) -> WorkbenchEvent {
        switch key {
        case .up:
            rxScroll += 1
        case .down:
            rxScroll = max(0, rxScroll - 1)
        case .home:
            rxScroll = 10_000
        case .end:
            rxScroll = 0
        default:
            break
        }
        return .none
    }

    private mutating func insert(_ text: String) {
        let idx = input.index(input.startIndex, offsetBy: inputCursor)
        input.insert(contentsOf: text, at: idx)
        inputCursor += text.count
    }

    private mutating func deleteBackward() {
        guard inputCursor > 0 else { return }
        let idx = input.index(input.startIndex, offsetBy: inputCursor - 1)
        input.remove(at: idx)
        inputCursor -= 1
    }

    private mutating func deleteForward() {
        guard inputCursor < input.count else { return }
        let idx = input.index(input.startIndex, offsetBy: inputCursor)
        input.remove(at: idx)
    }

    private func cycle<T: Collection>(_ items: T, from current: T.Element, offset: Int = 1) -> T.Element where T.Element: Equatable {
        let list = Array(items)
        guard let idx = list.firstIndex(of: current), !list.isEmpty else { return current }
        let count = list.count
        let next = ((idx + offset) % count + count) % count
        return list[next]
    }

    private func trim(_ log: inout [LogEntry]) {
        if log.count > maxEntries {
            log.removeFirst(log.count - maxEntries)
        }
    }

    private func headerTitle(
        width: Int,
        box: (tl: Character, tr: Character, bl: Character, br: Character, h: Character, v: Character, tj: Character, bj: Character, cross: Character)
    ) -> String {
        let kind = mode == .virtual
            ? l10n.t("virtual", "虚拟")
            : l10n.t("hardware", "硬件")
        var parts = [
            " AeroComCLI ",
            kind,
            path,
            "\(config.baud)",
            config.lineSpec,
            config.flowControl == .none ? "" : config.flowControl.title,
            config.dtr ? "DTR" : "dtr",
            config.rts ? "RTS" : "rts",
            config.payloadMode.rawValue.uppercased(),
            config.lineEnding.title
        ]
        if config.loopback {
            parts.append(l10n.t("LOOP", "回环"))
        }
        if mode == .virtual, let linkPath, linkPath != path {
            parts.append(linkPath)
        }
        let label = parts.filter { !$0.isEmpty }.joined(separator: "  ")
        let body = " " + DisplayWidth.prefix(label, maxWidth: max(0, width - 2)) + " "
        return DisplayWidth.pad(body, width: width, fill: box.h)
    }

    private func paneTitle(side: PaneFocus, width: Int, label: String, bytes: Int) -> String {
        let focused = focus == side
        let mark = focused ? "*" : " "
        let text = " \(mark)\(label)  \(formatBytes(bytes)) "
        let padded = DisplayWidth.pad(text, width: width)
        return focused ? color(ANSI.bold + ANSI.cyan, padded) : color(ANSI.dim, padded)
    }

    private func composeLine(width: Int) -> String {
        let prefix = "> "
        let available = max(1, width - DisplayWidth.of(prefix))
        let shown = DisplayWidth.prefix(input, maxWidth: available)
        return DisplayWidth.pad(prefix + shown, width: width)
    }

    private func footer(width: Int) -> String {
        let keys = l10n.t(
            "Tab focus  Enter send  Ctrl+F2 settings  F1 help  ^K clear  ^Q quit  \(status)",
            "Tab 焦点  Enter 发送  Ctrl+F2 串口参数  F1 帮助  ^K 清空  ^Q 退出  \(status)"
        )
        return DisplayWidth.pad(" " + keys, width: width)
    }

    private func visualLines(_ entries: [LogEntry], width: Int) -> [String] {
        var lines: [String] = []
        for entry in entries {
            let time = clock.string(from: entry.timestamp)
            let payload: String
            switch entry.direction {
            case .system, .error:
                payload = String(data: entry.payload, encoding: .utf8) ?? HexCoding.dataToHex(entry.payload)
            case .rx, .tx:
                if config.payloadMode == .hex {
                    payload = HexCoding.dataToHex(entry.payload)
                } else {
                    payload = HexCoding.asciiPreview(entry.payload).replacingOccurrences(of: "\r", with: "")
                }
            }
            let prefix = "\(time)  "
            let wrapWidth = max(8, width - DisplayWidth.of(prefix))
            let wrapped = DisplayWidth.wrap(payload, width: wrapWidth)
            for (idx, piece) in wrapped.enumerated() {
                if idx == 0 {
                    lines.append(DisplayWidth.prefix(prefix + piece, maxWidth: width))
                } else {
                    let indent = String(repeating: " ", count: DisplayWidth.of(prefix))
                    lines.append(DisplayWidth.prefix(indent + piece, maxWidth: width))
                }
            }
        }
        return lines
    }

    private func colorizeLog(_ line: String, side: PaneFocus, width: Int) -> String {
        let padded = DisplayWidth.pad(line, width: width)
        if line.contains("invalid") || line.hasPrefix("E ") {
            return color(ANSI.red, padded)
        }
        switch side {
        case .rx: return color(ANSI.green, padded)
        case .tx: return color(ANSI.yellow, padded)
        }
    }

    private func color(_ code: String, _ text: String) -> String {
        code + text + ANSI.reset
    }

    private func formatBytes(_ count: Int) -> String {
        if count < 1024 { return "\(count) B" }
        if count < 1024 * 1024 { return String(format: "%.1f KB", Double(count) / 1024) }
        return String(format: "%.1f MB", Double(count) / (1024 * 1024))
    }

    private func drawOverlay(over lines: inout [String], rows: Int, cols: Int) {
        let box = BoxGlyph.chars(ascii: asciiUI)
        let width = min(cols - 4, overlay == .settings ? 62 : 56)
        let body: [String]
        let title: String
        if overlay == .help {
            title = l10n.t(" Help ", " 帮助 ")
            body = l10n.tuiHelp.split(separator: "\n").map(String.init)
        } else {
            title = l10n.t(" Serial settings  Ctrl+F2 ", " 串口参数  Ctrl+F2 ")
            body = settingsLines()
        }
        let height = min(rows - 2, body.count + 3)
        let top = max(1, (rows - height) / 2)
        let left = max(1, (cols - width) / 2)
        let visibleBody = Array(body.prefix(max(0, height - 3)))
        for i in 0..<height {
            let row = top + i
            guard row >= 0, row < lines.count else { continue }
            let content: String
            var highlight = false
            if i == 0 {
                content = "\(box.tl)" + DisplayWidth.pad(title, width: width - 2, fill: box.h) + "\(box.tr)"
            } else if i == height - 1 {
                content = "\(box.bl)" + String(repeating: box.h, count: width - 2) + "\(box.br)"
            } else {
                let text = i - 1 < visibleBody.count ? visibleBody[i - 1] : ""
                highlight = overlay == .settings && text.hasPrefix(">")
                content = "\(box.v)" + DisplayWidth.pad(" " + text, width: width - 2) + "\(box.v)"
            }
            let painted = highlight
                ? color(ANSI.reverse + ANSI.bold, content)
                : color(ANSI.bold + ANSI.cyan, content)
            lines[row] = splice(lines[row], at: left, with: painted, totalWidth: cols)
        }
    }

    private func settingsLines() -> [String] {
        let on = l10n.t("ON", "开")
        let off = l10n.t("OFF", "关")
        func mark(_ field: SettingsField) -> String { field == settingsField ? ">" : " " }
        func row(_ field: SettingsField, _ label: String, _ value: String) -> String {
            let paddedLabel = DisplayWidth.pad(label, width: 12)
            return "\(mark(field)) \(paddedLabel)  \(value)"
        }
        return [
            row(.baud, l10n.t("Baud", "波特率"), baudDraft.isEmpty ? "_" : baudDraft),
            row(.dataBits, l10n.t("Data bits", "数据位"), "\(settingsDraft.dataBits.rawValue)"),
            row(.parity, l10n.t("Parity", "校验"), "\(settingsDraft.parity.rawValue) (\(settingsDraft.parity.code))"),
            row(.stopBits, l10n.t("Stop bits", "停止位"), settingsDraft.stopBits.title),
            row(.flow, l10n.t("Flow", "流控"), settingsDraft.flowControl.title),
            row(.dtr, "DTR", settingsDraft.dtr ? on : off),
            row(.rts, "RTS", settingsDraft.rts ? on : off),
            row(.payload, l10n.t("Format", "格式"), settingsDraft.payloadMode.rawValue.uppercased()),
            row(.eol, l10n.t("EOL", "换行"), settingsDraft.lineEnding.title),
            row(.loopback, l10n.t("Loopback", "回环"), settingsDraft.loopback ? on : off),
            row(.pace, l10n.t("Baud pace", "波特节流"), settingsDraft.paceBaud ? on : off),
            row(.device, l10n.t("Device", "设备"), path),
            "",
            l10n.t("↑↓ select  ←→ change  type digits for baud", "↑↓ 选择  ←→ 改值  数字键改波特率"),
            l10n.t("Enter apply  Esc / Ctrl+F2 cancel", "Enter 应用  Esc / Ctrl+F2 取消")
        ]
    }

    private func splice(_ line: String, at visualLeft: Int, with replacement: String, totalWidth: Int) -> String {
        _ = line
        _ = visualLeft
        let padded = DisplayWidth.pad("", width: min(visualLeft, totalWidth))
        return padded + replacement
    }
}
