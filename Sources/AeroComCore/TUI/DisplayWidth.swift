import Foundation

public enum DisplayWidth {
    public static func of(_ string: String) -> Int {
        var total = 0
        for scalar in string.unicodeScalars {
            total += width(of: scalar)
        }
        return total
    }

    public static func prefix(_ string: String, maxWidth: Int) -> String {
        if maxWidth <= 0 { return "" }
        var result = String.UnicodeScalarView()
        var used = 0
        for scalar in string.unicodeScalars {
            let w = width(of: scalar)
            if used + w > maxWidth { break }
            result.append(scalar)
            used += w
        }
        return String(result)
    }

    public static func pad(_ string: String, width: Int, fill: Character = " ") -> String {
        let current = of(string)
        if current >= width { return prefix(string, maxWidth: width) }
        return string + String(repeating: fill, count: width - current)
    }

    public static func wrap(_ string: String, width maxWidth: Int) -> [String] {
        if maxWidth <= 0 { return [""] }
        if string.isEmpty { return [""] }
        var lines: [String] = []
        var current = String.UnicodeScalarView()
        var used = 0
        for scalar in string.unicodeScalars {
            if scalar == "\n" {
                lines.append(String(current))
                current = String.UnicodeScalarView()
                used = 0
                continue
            }
            let w = width(of: scalar)
            if used + w > maxWidth, used > 0 {
                lines.append(String(current))
                current = String.UnicodeScalarView()
                used = 0
            }
            current.append(scalar)
            used += w
        }
        lines.append(String(current))
        return lines
    }

    public static func width(of scalar: UnicodeScalar) -> Int {
        let value = scalar.value
        switch value {
        case 0x00..<0x20, 0x7F:
            return 0
        case 0x20..<0x7F:
            return 1
        case 0x300...0x36F, 0x1AB0...0x1AFF, 0x1DC0...0x1DFF, 0x20D0...0x20FF, 0xFE20...0xFE2F:
            return 0
        default:
            return isWide(value) ? 2 : 1
        }
    }

    private static func isWide(_ value: UInt32) -> Bool {
        (value >= 0x1100 && value <= 0x115F)
            || value == 0x2329 || value == 0x232A
            || (value >= 0x2E80 && value <= 0xA4CF)
            || (value >= 0xAC00 && value <= 0xD7A3)
            || (value >= 0xF900 && value <= 0xFAFF)
            || (value >= 0xFE10 && value <= 0xFE19)
            || (value >= 0xFE30 && value <= 0xFE6F)
            || (value >= 0xFF00 && value <= 0xFF60)
            || (value >= 0xFFE0 && value <= 0xFFE6)
            || (value >= 0x1F300 && value <= 0x1F64F)
            || (value >= 0x1F900 && value <= 0x1F9FF)
            || (value >= 0x20000 && value <= 0x3FFFD)
    }
}
