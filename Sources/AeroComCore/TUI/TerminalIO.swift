import Foundation

#if canImport(Darwin)
import Darwin
#else
import Glibc
#endif

public final class TerminalIO {
    private var active = false
    public let asciiUI: Bool

    public init(asciiUI: Bool) {
        self.asciiUI = asciiUI
    }

    public var size: (rows: Int, cols: Int) {
        POSIXBridge.windowSize()
    }

    public func enterRaw() throws {
        guard isatty(STDIN_FILENO) != 0, isatty(STDOUT_FILENO) != 0 else {
            throw SerialError.message("stdin/stdout must be a terminal")
        }
        try POSIXBridge.saveTTY(fd: STDIN_FILENO)
        try POSIXBridge.enterRaw(fd: STDIN_FILENO)
        writeRaw("\u{1B}[?1049h\u{1B}[?25l\u{1B}[?7l\u{1B}[2J\u{1B}[H")
        active = true
    }

    public func leave() {
        guard active else { return }
        writeRaw("\u{1B}[?7h\u{1B}[?25h\u{1B}[?1049l")
        POSIXBridge.restoreTTY()
        active = false
    }

    public func writeRaw(_ string: String) {
        let data = Data(string.utf8)
        _ = data.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return 0 }
            return write(STDOUT_FILENO, base, data.count)
        }
    }

    public func readStdin() -> Data {
        POSIXBridge.readNonBlocking(fd: STDIN_FILENO, max: 1024)
    }

    deinit {
        leave()
    }
}

public enum BoxGlyph {
    public static func chars(ascii: Bool) -> (
        tl: Character, tr: Character, bl: Character, br: Character,
        h: Character, v: Character, tj: Character, bj: Character, cross: Character
    ) {
        if ascii {
            return ("+", "+", "+", "+", "-", "|", "+", "+", "+")
        }
        return ("┌", "┐", "└", "┘", "─", "│", "┬", "┴", "┼")
    }
}

public enum ANSI {
    public static let reset = "\u{1B}[0m"
    public static let bold = "\u{1B}[1m"
    public static let dim = "\u{1B}[2m"
    public static let reverse = "\u{1B}[7m"
    public static let cyan = "\u{1B}[36m"
    public static let green = "\u{1B}[32m"
    public static let yellow = "\u{1B}[33m"
    public static let red = "\u{1B}[31m"
    public static let magenta = "\u{1B}[35m"
    public static let blue = "\u{1B}[34m"
    public static let white = "\u{1B}[37m"

    public static func clearLine() -> String { "\u{1B}[K" }
    public static func move(_ row: Int, _ col: Int) -> String { "\u{1B}[\(row);\(col)H" }
    public static func showCursor() -> String { "\u{1B}[?25h" }
    public static func hideCursor() -> String { "\u{1B}[?25l" }
}

public enum FDPoll {
    public static func wait(fds: [Int32], timeoutMs: Int32) -> Set<Int32> {
        guard !fds.isEmpty else { return [] }
        var pfds = fds.map { pollfd(fd: $0, events: Int16(POLLIN), revents: 0) }
        let rc = pfds.withUnsafeMutableBufferPointer { buf -> Int32 in
            poll(buf.baseAddress, nfds_t(buf.count), timeoutMs)
        }
        guard rc > 0 else { return [] }
        var ready: Set<Int32> = []
        for item in pfds where item.revents & Int16(POLLIN | POLLERR | POLLHUP) != 0 {
            ready.insert(item.fd)
        }
        return ready
    }
}
