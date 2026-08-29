import Foundation

public enum Key: Equatable {
    case text(String)
    case enter
    case tab
    case backspace
    case escape
    case ctrl(UInt8)
    case up
    case down
    case left
    case right
    case home
    case end
    case delete
    case pageUp
    case pageDown
    case function(Int)
    case ctrlFunction(Int)
}

public struct InputParser {
    private var pending = Data()

    public init() {}

    public mutating func push(_ data: Data) {
        pending.append(data)
    }

    public var hasPending: Bool { !pending.isEmpty }

    public mutating func flushEscapeIfIdle() -> Key? {
        guard pending == Data([0x1B]) else { return nil }
        pending.removeAll(keepingCapacity: true)
        return .escape
    }

    public mutating func next() -> Key? {
        while let first = pending.first {
            if first == 0x1B {
                return parseEscape()
            }
            if first == 0x0D || first == 0x0A {
                pending.removeFirst()
                if first == 0x0D, pending.first == 0x0A {
                    pending.removeFirst()
                }
                return .enter
            }
            if first == 0x09 {
                pending.removeFirst()
                return .tab
            }
            if first == 0x08 || first == 0x7F {
                pending.removeFirst()
                return .backspace
            }
            if first < 0x20 {
                pending.removeFirst()
                return .ctrl(first)
            }
            if first < 0x80 {
                pending.removeFirst()
                return .text(String(UnicodeScalar(first)))
            }
            return parseUTF8()
        }
        return nil
    }

    private mutating func parseUTF8() -> Key? {
        guard let lead = pending.first else { return nil }
        let needed: Int
        switch lead {
        case 0xC0...0xDF: needed = 2
        case 0xE0...0xEF: needed = 3
        case 0xF0...0xF7: needed = 4
        default:
            pending.removeFirst()
            return nil
        }
        guard pending.count >= needed else { return nil }
        let slice = pending.prefix(needed)
        pending.removeFirst(needed)
        if let string = String(data: Data(slice), encoding: .utf8), !string.isEmpty {
            return .text(string)
        }
        return nil
    }

    private mutating func parseEscape() -> Key? {
        guard pending.count >= 2 else { return nil }
        let second = pending[pending.startIndex + 1]

        if second == 0x4F { // ESC O
            guard pending.count >= 3 else { return nil }
            let third = pending[pending.startIndex + 2]
            pending.removeFirst(3)
            switch third {
            case 0x50: return .function(1)
            case 0x51: return .function(2)
            case 0x52: return .function(3)
            case 0x53: return .function(4)
            case 0x41: return .up
            case 0x42: return .down
            case 0x43: return .right
            case 0x44: return .left
            case 0x48: return .home
            case 0x46: return .end
            default: return nil
            }
        }

        if second != 0x5B { // not CSI
            pending.removeFirst()
            return .escape
        }

        var idx = 2
        while idx < pending.count {
            let byte = pending[pending.startIndex + idx]
            if (0x40...0x7E).contains(byte) {
                let body = pending.dropFirst(2).prefix(idx - 2)
                pending.removeFirst(idx + 1)
                return decodeCSI(body: Data(body), final: byte)
            }
            idx += 1
        }
        return nil
    }

    private func decodeCSI(body: Data, final: UInt8) -> Key? {
        let text = String(data: body, encoding: .ascii) ?? ""
        let params = text.split(separator: ";").compactMap { Int($0) }
        let modifier = params.count >= 2 ? params[1] : 1
        switch final {
        case 0x41: return .up
        case 0x42: return .down
        case 0x43: return .right
        case 0x44: return .left
        case 0x48: return .home
        case 0x46: return .end
        case 0x5A: return .tab
        case 0x50: return functionKey(1, modifier: modifier)
        case 0x51: return functionKey(2, modifier: modifier)
        case 0x52: return functionKey(3, modifier: modifier)
        case 0x53: return functionKey(4, modifier: modifier)
        case 0x7E:
            switch params.first ?? 0 {
            case 1, 7: return .home
            case 3: return .delete
            case 4, 8: return .end
            case 5: return .pageUp
            case 6: return .pageDown
            case 11: return functionKey(1, modifier: modifier)
            case 12: return functionKey(2, modifier: modifier)
            case 13: return functionKey(3, modifier: modifier)
            case 14: return functionKey(4, modifier: modifier)
            case 15: return functionKey(5, modifier: modifier)
            case 17: return functionKey(6, modifier: modifier)
            case 18: return functionKey(7, modifier: modifier)
            case 19: return functionKey(8, modifier: modifier)
            case 20: return functionKey(9, modifier: modifier)
            case 21: return functionKey(10, modifier: modifier)
            case 23: return functionKey(11, modifier: modifier)
            case 24: return functionKey(12, modifier: modifier)
            default: return nil
            }
        default:
            return nil
        }
    }

    private func functionKey(_ number: Int, modifier: Int) -> Key {
        // xterm: 5 = Ctrl, 6 = Ctrl+Shift, 7 = Ctrl+Alt, 8 = Ctrl+Shift+Alt
        if modifier == 5 || modifier == 6 || modifier == 7 || modifier == 8 {
            return .ctrlFunction(number)
        }
        return .function(number)
    }
}
