import Foundation

public enum LogDirection: String, Sendable {
    case rx
    case tx
    case system
    case error
}

public struct LogEntry: Sendable {
    public let timestamp: Date
    public let direction: LogDirection
    public let payload: Data

    public init(timestamp: Date = Date(), direction: LogDirection, payload: Data) {
        self.timestamp = timestamp
        self.direction = direction
        self.payload = payload
    }

    public init(direction: LogDirection, text: String) {
        self.init(direction: direction, payload: Data(text.utf8))
    }
}
