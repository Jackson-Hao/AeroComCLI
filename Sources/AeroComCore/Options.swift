import Foundation

public enum Command: Equatable {
    case help
    case list
    case virtual
    case open(path: String)
}

public struct CLIOptions: Equatable {
    public var command: Command = .virtual
    public var config: SerialConfig = .default
    public var linkPath: String?
    public var asciiUI: Bool = false
    public var localeOverride: String?

    public static func parse(_ args: [String]) throws -> CLIOptions {
        var options = CLIOptions()
        var i = 0
        var positional: [String] = []

        while i < args.count {
            let arg = args[i]
            if arg == "--" {
                positional.append(contentsOf: args[(i + 1)...])
                break
            }
            if arg == "-h" || arg == "--help" {
                options.command = .help
                return options
            }
            if arg.hasPrefix("-") {
                i += 1
                switch arg {
                case "--baud", "-b":
                    options.config.baud = try intValue(arg, args, &i)
                case "--bits":
                    let value = try intValue(arg, args, &i)
                    guard let bits = SerialDataBits(rawValue: value) else {
                        throw SerialError.message("invalid --bits \(value) (use 5, 6, 7, 8)")
                    }
                    options.config.dataBits = bits
                case "--parity":
                    let raw = try stringValue(arg, args, &i).lowercased()
                    guard let parity = SerialParity(rawValue: raw) else {
                        throw SerialError.message("invalid --parity \(raw) (none|even|odd|mark|space)")
                    }
                    options.config.parity = parity
                case "--stop":
                    let raw = try stringValue(arg, args, &i)
                    switch raw {
                    case "1": options.config.stopBits = .one
                    case "1.5": options.config.stopBits = .onePointFive
                    case "2": options.config.stopBits = .two
                    default:
                        throw SerialError.message("invalid --stop \(raw) (1|1.5|2)")
                    }
                case "--flow":
                    let raw = try stringValue(arg, args, &i).lowercased()
                    switch raw {
                    case "none": options.config.flowControl = .none
                    case "rtscts", "hw", "rts/cts": options.config.flowControl = .rtscts
                    case "xonxoff", "sw", "xon/xoff": options.config.flowControl = .xonxoff
                    default:
                        throw SerialError.message("invalid --flow \(raw) (none|rtscts|xonxoff)")
                    }
                case "--eol":
                    let raw = try stringValue(arg, args, &i).lowercased()
                    guard let eol = LineEnding(rawValue: raw) else {
                        throw SerialError.message("invalid --eol \(raw) (none|cr|lf|crlf)")
                    }
                    options.config.lineEnding = eol
                case "--hex":
                    options.config.payloadMode = .hex
                    i -= 1
                case "--ascii":
                    options.config.payloadMode = .ascii
                    i -= 1
                case "--loopback":
                    options.config.loopback = true
                    i -= 1
                case "--no-pace":
                    options.config.paceBaud = false
                    i -= 1
                case "--no-dtr":
                    options.config.dtr = false
                    i -= 1
                case "--no-rts":
                    options.config.rts = false
                    i -= 1
                case "--link":
                    options.linkPath = try stringValue(arg, args, &i)
                case "--ascii-ui":
                    options.asciiUI = true
                    i -= 1
                case "--lang":
                    options.localeOverride = try stringValue(arg, args, &i)
                default:
                    throw SerialError.message("unknown option \(arg)")
                }
                i += 1
                continue
            }
            positional.append(arg)
            i += 1
        }

        if options.command == .help {
            return options
        }

        if positional.isEmpty {
            options.command = .virtual
            return options
        }

        switch positional[0] {
        case "help":
            options.command = .help
        case "list":
            options.command = .list
        case "virtual":
            options.command = .virtual
        case "open":
            guard positional.count >= 2 else {
                throw SerialError.message("open requires a device path")
            }
            options.command = .open(path: positional[1])
        default:
            if positional[0].hasPrefix("/") || positional[0].hasPrefix(".") {
                options.command = .open(path: positional[0])
            } else {
                throw SerialError.message("unknown command \(positional[0])")
            }
        }
        return options
    }

    private static func stringValue(_ flag: String, _ args: [String], _ i: inout Int) throws -> String {
        guard i < args.count else {
            throw SerialError.message("\(flag) requires a value")
        }
        return args[i]
    }

    private static func intValue(_ flag: String, _ args: [String], _ i: inout Int) throws -> Int {
        let raw = try stringValue(flag, args, &i)
        guard let value = Int(raw) else {
            throw SerialError.message("\(flag) expects an integer, got \(raw)")
        }
        return value
    }
}
