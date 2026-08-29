import Foundation

/// Token-bucket byte pacer that approximates UART bit timing.
public struct BytePacer: Sendable {
    private var pending: [UInt8] = []
    private var lastTick: TimeInterval
    private var carryBits: Double = 0

    public init(now: TimeInterval = Date().timeIntervalSince1970) {
        self.lastTick = now
    }

    public var queuedCount: Int { pending.count }

    public mutating func enqueue(_ data: Data) {
        pending.append(contentsOf: data)
    }

    public mutating func resetClock(now: TimeInterval) {
        lastTick = now
        carryBits = 0
    }

    public mutating func popReady(now: TimeInterval, baud: Int, bitsPerByte: Double, enabled: Bool) -> Data {
        guard !pending.isEmpty else {
            lastTick = now
            carryBits = 0
            return Data()
        }
        if !enabled {
            let all = Data(pending)
            pending.removeAll(keepingCapacity: true)
            lastTick = now
            carryBits = 0
            return all
        }

        let elapsed = max(0, now - lastTick)
        lastTick = now
        let availableBits = elapsed * Double(max(baud, 1)) + carryBits
        let perByte = max(bitsPerByte, 1)
        let ready = Int(availableBits / perByte)
        carryBits = availableBits - Double(ready) * perByte
        if ready <= 0 {
            return Data()
        }
        let n = min(ready, pending.count)
        let slice = Data(pending.prefix(n))
        pending.removeFirst(n)
        if pending.isEmpty {
            carryBits = 0
        }
        return slice
    }
}
