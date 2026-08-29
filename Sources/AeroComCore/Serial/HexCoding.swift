import Foundation

public enum HexCoding {
    public static func dataToHex(_ data: Data, spacing: Bool = true) -> String {
        let separator = spacing ? " " : ""
        return data.map { String(format: "%02X", $0) }.joined(separator: separator)
    }

    public static func hexToData(_ hex: String) -> Data? {
        var cleaned = hex
        for ch in [" ", "\n", "\r", "\t", ":", ",", "-", "_"] {
            cleaned = cleaned.replacingOccurrences(of: ch, with: "")
        }
        guard !cleaned.isEmpty, cleaned.count % 2 == 0 else { return nil }

        var data = Data()
        data.reserveCapacity(cleaned.count / 2)
        var index = cleaned.startIndex
        while index < cleaned.endIndex {
            let next = cleaned.index(index, offsetBy: 2)
            let byteString = cleaned[index..<next]
            guard let byte = UInt8(byteString, radix: 16) else { return nil }
            data.append(byte)
            index = next
        }
        return data
    }

    public static func asciiPreview(_ data: Data) -> String {
        var scalars = String.UnicodeScalarView()
        scalars.reserveCapacity(data.count)
        for byte in data {
            switch byte {
            case 0x0A, 0x0D, 0x09:
                scalars.append(UnicodeScalar(byte))
            case 0x20..<0x7F:
                scalars.append(UnicodeScalar(byte))
            default:
                scalars.append(".")
            }
        }
        return String(scalars)
    }

    public enum EncodeError: Error, Equatable {
        case invalidHex
    }

    public static func encodePayload(_ text: String, mode: PayloadMode, lineEnding: LineEnding) -> Result<Data, EncodeError> {
        let body: Data
        switch mode {
        case .ascii:
            body = Data(text.utf8)
        case .hex:
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let parsed = hexToData(trimmed) else {
                return .failure(.invalidHex)
            }
            body = parsed
        }
        var out = body
        out.append(lineEnding.bytes)
        return .success(out)
    }
}
