import Foundation
import CSerialCompat

#if canImport(Darwin)
import Darwin
#else
import Glibc
#endif

public enum POSIXBridge {
    public static func lastError() -> String {
        String(cString: strerror(errno))
    }

    public static func openPTY() throws -> (master: Int32, slavePath: String) {
        var fd: Int32 = -1
        var buffer = [CChar](repeating: 0, count: 256)
        let rc = buffer.withUnsafeMutableBufferPointer { ptr in
            aerocom_pty_open(&fd, ptr.baseAddress, Int32(ptr.count))
        }
        if rc != 0 {
            throw SerialError.posix("pty_open", lastError())
        }
        return (fd, String(cString: buffer))
    }

    public static func apply(fd: Int32, config: SerialConfig) throws {
        let rc = aerocom_apply_config(
            fd,
            Int32(config.baud),
            Int32(config.dataBits.rawValue),
            config.parity.cValue,
            config.stopBits.cValue,
            config.flowControl.cValue
        )
        if rc != 0 {
            throw SerialError.posix("apply_config", lastError())
        }
        _ = aerocom_set_modem(fd, config.dtr ? 1 : 0, config.rts ? 1 : 0)
    }

    public static func setModem(fd: Int32, dtr: Bool, rts: Bool) -> Bool {
        aerocom_set_modem(fd, dtr ? 1 : 0, rts ? 1 : 0) == 0
    }

    public static func windowSize(fd: Int32 = STDOUT_FILENO) -> (rows: Int, cols: Int) {
        var rows: Int32 = 0
        var cols: Int32 = 0
        if aerocom_winsize(fd, &rows, &cols) == 0, rows > 0, cols > 0 {
            return (Int(rows), Int(cols))
        }
        return (24, 80)
    }

    public static func saveTTY(fd: Int32) throws {
        if aerocom_tty_save(fd) != 0 {
            throw SerialError.posix("tty_save", lastError())
        }
    }

    public static func enterRaw(fd: Int32) throws {
        if aerocom_tty_enter_raw(fd) != 0 {
            throw SerialError.posix("tty_raw", lastError())
        }
    }

    public static func restoreTTY() {
        _ = aerocom_tty_restore()
    }

    public static func readNonBlocking(fd: Int32, max: Int = 4096) -> Data {
        var buffer = [UInt8](repeating: 0, count: max)
        let n = buffer.withUnsafeMutableBytes { raw in
            guard let base = raw.baseAddress else { return 0 }
            return read(fd, base, raw.count)
        }
        if n > 0 {
            return Data(buffer.prefix(n))
        }
        return Data()
    }

    @discardableResult
    public static func writeAll(fd: Int32, _ data: Data) -> Int {
        guard !data.isEmpty else { return 0 }
        var written = 0
        data.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return }
            var offset = 0
            while offset < data.count {
                let n = write(fd, base.advanced(by: offset), data.count - offset)
                if n > 0 {
                    offset += n
                    written += n
                    continue
                }
                if n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK || errno == EINTR) {
                    break
                }
                break
            }
        }
        return written
    }

    public static func closeFD(_ fd: Int32) {
        if fd >= 0 {
            close(fd)
        }
    }

    public static func openPath(_ path: String) throws -> Int32 {
        let fd = path.withCString { ptr in
            open(ptr, O_RDWR | O_NOCTTY | O_NONBLOCK)
        }
        if fd < 0 {
            throw SerialError.posix("open \(path)", lastError())
        }
        return fd
    }
}

public enum SerialError: Error, CustomStringConvertible {
    case posix(String, String)
    case message(String)

    public var description: String {
        switch self {
        case .posix(let op, let err):
            return "\(op): \(err)"
        case .message(let text):
            return text
        }
    }
}
