import Foundation

public protocol SerialEndpoint: AnyObject {
    var displayPath: String { get }
    var kind: WorkbenchMode { get }
    var fd: Int32 { get }
    func apply(_ config: SerialConfig) throws
    func write(_ data: Data) -> Int
    func readAvailable() -> Data
    func close()
}

public final class VirtualSerialPort: SerialEndpoint {
    public let kind: WorkbenchMode = .virtual
    public let displayPath: String
    public let slavePath: String
    public let fd: Int32
    private let slaveFD: Int32
    private let mockLink: String
    private var closed = false

    public init(config: SerialConfig, linkPath: String? = nil) throws {
        let pty = try POSIXBridge.openPTY()
        self.fd = pty.master
        self.slavePath = pty.slavePath
        let slave: Int32
        do {
            // macOS PTY masters reject termios; apply framing on the slave instead.
            slave = try POSIXBridge.openPath(pty.slavePath)
        } catch {
            POSIXBridge.closeFD(pty.master)
            throw error
        }
        do {
            try POSIXBridge.apply(fd: slave, config: config)
            let link = try MockTTY.install(to: pty.slavePath, explicit: linkPath)
            self.slaveFD = slave
            self.mockLink = link
            self.displayPath = link
        } catch {
            POSIXBridge.closeFD(slave)
            POSIXBridge.closeFD(pty.master)
            throw error
        }
    }

    public func apply(_ config: SerialConfig) throws {
        try POSIXBridge.apply(fd: slaveFD, config: config)
    }

    public func write(_ data: Data) -> Int {
        POSIXBridge.writeAll(fd: fd, data)
    }

    public func readAvailable() -> Data {
        POSIXBridge.readNonBlocking(fd: fd)
    }

    public func close() {
        guard !closed else { return }
        closed = true
        MockTTY.remove(mockLink)
        POSIXBridge.closeFD(slaveFD)
        POSIXBridge.closeFD(fd)
    }

    deinit {
        close()
    }
}

public final class HardwareSerialPort: SerialEndpoint {
    public let kind: WorkbenchMode = .hardware
    public let displayPath: String
    public let fd: Int32
    private var closed = false

    public init(path: String, config: SerialConfig) throws {
        self.displayPath = path
        self.fd = try POSIXBridge.openPath(path)
        do {
            try POSIXBridge.apply(fd: fd, config: config)
        } catch {
            POSIXBridge.closeFD(fd)
            throw error
        }
    }

    public func apply(_ config: SerialConfig) throws {
        try POSIXBridge.apply(fd: fd, config: config)
    }

    public func write(_ data: Data) -> Int {
        POSIXBridge.writeAll(fd: fd, data)
    }

    public func readAvailable() -> Data {
        POSIXBridge.readNonBlocking(fd: fd)
    }

    public func close() {
        guard !closed else { return }
        closed = true
        POSIXBridge.closeFD(fd)
    }

    deinit {
        close()
    }
}

public enum PortScan {
    public static func list() -> [(path: String, name: String)] {
        let fm = FileManager.default
        guard let names = try? fm.contentsOfDirectory(atPath: "/dev") else {
            return MockTTY.list()
        }
        var ports: [(path: String, name: String)] = []
        for name in names {
            #if os(macOS)
            let ok = name.hasPrefix("cu.") || name.hasPrefix(MockTTY.namePrefix)
            #else
            let ok = name.hasPrefix("ttyUSB")
                || name.hasPrefix("ttyACM")
                || name.hasPrefix("ttyS")
                || name.hasPrefix("ttyAMA")
                || name.hasPrefix(MockTTY.namePrefix)
            #endif
            if ok {
                ports.append((path: "/dev/\(name)", name: name))
            }
        }
        for mock in MockTTY.list() where !ports.contains(where: { $0.path == mock.path }) {
            ports.append(mock)
        }
        return ports.sorted { $0.1 < $1.1 }
    }
}
