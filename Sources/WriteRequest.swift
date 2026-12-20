import Foundation

/// A confirmation always refers to the same USB connection and the same 12 values.
struct WriteRequest {
    enum Phase: Equatable {
        case confirm, writing
        case verifying(until: Date)
        case saved
        case failed(String)
        var running: Bool {
            switch self {
            case .writing, .verifying: true
            default: false
            }
        }
    }

    let key: String
    let label: String
    let portID: UInt64
    let expected: Calibration
    let calibrated: Bool
    private(set) var phase: Phase = .confirm

    mutating func begin(key: String, portID: UInt64?, values: Calibration?, ready: Bool) -> Bool {
        guard phase == .confirm else { return false }
        guard self.key == key, self.portID == portID, expected == values, ready, expected.valid else {
            phase = .failed(L.connectionChanged)
            return false
        }
        phase = .writing
        return true
    }

    mutating func fail(_ message: String) {
        if phase.running { phase = .failed(message) }
    }
    mutating func written(now: Date = Date()) {
        guard phase == .writing else { return }
        phase = .verifying(until: now.addingTimeInterval(18))
    }
    mutating func expire(now: Date = Date()) {
        if case .verifying(let deadline) = phase, now >= deadline { phase = .failed(L.timeout) }
    }
    mutating func verify(key: String, portID: UInt64, values: Calibration?, now: Date = Date()) {
        expire(now: now)
        guard case .verifying = phase, key == self.key, portID != self.portID else { return }
        phase = values == expected ? .saved : .failed(L.mismatch)
    }
}
