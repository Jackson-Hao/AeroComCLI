import Foundation

public enum SerialDataBits: Int, CaseIterable, Sendable {
    case five = 5
    case six = 6
    case seven = 7
    case eight = 8
}

public enum SerialParity: String, CaseIterable, Sendable {
    case none
    case even
    case odd
    case mark
    case space

    public var code: String {
        switch self {
        case .none: return "N"
        case .even: return "E"
        case .odd: return "O"
        case .mark: return "M"
        case .space: return "S"
        }
    }

    public var cValue: Int32 {
        switch self {
        case .none: return 0
        case .even: return 1
        case .odd: return 2
        case .mark: return 3
        case .space: return 4
        }
    }
}

public enum SerialStopBits: String, CaseIterable, Sendable {
    case one
    case onePointFive
    case two

    public var title: String {
        switch self {
        case .one: return "1"
        case .onePointFive: return "1.5"
        case .two: return "2"
        }
    }

    /// POSIX only has 1 or 2 stop bits; 1.5 is stored as 2 in termios.
    public var cValue: Int32 {
        switch self {
        case .one: return 10
        case .onePointFive: return 15
        case .two: return 20
        }
    }

    public var bitCount: Double {
        switch self {
        case .one: return 1
        case .onePointFive: return 1.5
        case .two: return 2
        }
    }
}

public enum SerialFlowControl: String, CaseIterable, Sendable {
    case none
    case rtscts
    case xonxoff

    public var title: String {
        switch self {
        case .none: return "none"
        case .rtscts: return "RTS/CTS"
        case .xonxoff: return "XON/XOFF"
        }
    }

    public var cValue: Int32 {
        switch self {
        case .none: return 0
        case .rtscts: return 1
        case .xonxoff: return 2
        }
    }
}

public enum LineEnding: String, CaseIterable, Sendable {
    case none
    case cr
    case lf
    case crlf

    public var title: String {
        switch self {
        case .none: return "NONE"
        case .cr: return "CR"
        case .lf: return "LF"
        case .crlf: return "CRLF"
        }
    }

    public var bytes: Data {
        switch self {
        case .none: return Data()
        case .cr: return Data([0x0D])
        case .lf: return Data([0x0A])
        case .crlf: return Data([0x0D, 0x0A])
        }
    }
}

public enum PayloadMode: String, CaseIterable, Sendable {
    case ascii
    case hex
}

public enum WorkbenchMode: String, Sendable {
    case virtual
    case hardware
}

public struct SerialConfig: Equatable, Sendable {
    public var baud: Int
    public var dataBits: SerialDataBits
    public var parity: SerialParity
    public var stopBits: SerialStopBits
    public var flowControl: SerialFlowControl
    public var dtr: Bool
    public var rts: Bool
    public var lineEnding: LineEnding
    public var payloadMode: PayloadMode
    public var loopback: Bool
    /// When true, TX is paced to the selected baud. Virtual ports are otherwise instant.
    public var paceBaud: Bool

    public static let `default` = SerialConfig()

    public static let commonBauds: [Int] = [
        300, 1200, 2400, 4800, 9600, 19200, 38400, 57600,
        115200, 230400, 460800, 921600
    ]

    public init(
        baud: Int = 115200,
        dataBits: SerialDataBits = .eight,
        parity: SerialParity = .none,
        stopBits: SerialStopBits = .one,
        flowControl: SerialFlowControl = .none,
        dtr: Bool = true,
        rts: Bool = true,
        lineEnding: LineEnding = .crlf,
        payloadMode: PayloadMode = .ascii,
        loopback: Bool = false,
        paceBaud: Bool = true
    ) {
        self.baud = max(baud, 1)
        self.dataBits = dataBits
        self.parity = parity
        self.stopBits = stopBits
        self.flowControl = flowControl
        self.dtr = dtr
        self.rts = rts
        self.lineEnding = lineEnding
        self.payloadMode = payloadMode
        self.loopback = loopback
        self.paceBaud = paceBaud
    }

    public var lineSpec: String {
        "\(dataBits.rawValue)\(parity.code)\(stopBits.title)"
    }

    public var bitsPerByte: Double {
        let start = 1.0
        let data = Double(dataBits.rawValue)
        let parityBits = parity == .none ? 0.0 : 1.0
        return start + data + parityBits + stopBits.bitCount
    }

    public func cyclingBaud(offset: Int) -> Int {
        let list = Self.commonBauds
        if let idx = list.firstIndex(of: baud) {
            let next = (idx + offset + list.count) % list.count
            return list[next]
        }
        if offset >= 0 {
            return list.first(where: { $0 > baud }) ?? list[0]
        }
        return list.last(where: { $0 < baud }) ?? list[list.count - 1]
    }
}
