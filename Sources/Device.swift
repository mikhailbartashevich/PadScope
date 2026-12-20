import CryptoKit
import Foundation

struct Failure: LocalizedError {
    let message: String
    init(_ text: String) { message = text }
    var errorDescription: String? { message }
}

struct Calibration: Codable, Equatable {
    let values: [Int]
    // Minima, maxima and centers, each in LX, LY, RX, RY order.
    var valid: Bool {
        guard values.count == 12 else { return false }
        return (0..<4).allSatisfy {
            let lo = values[$0]
            let hi = values[$0 + 4]
            let mid = values[$0 + 8]
            return (0...4095).contains(lo) && (0...4095).contains(hi) && (1024...3072).contains(mid)
                && mid - lo > 450 && hi - mid > 450
        }
    }
    var center: String { values.suffix(4).map(String.init).joined(separator: "   ·   ") }
}

struct Identity {
    let key: String
    let suffix: String
    let firmware: String
}
protocol Transport {
    func get(_ report: UInt8) throws -> [UInt8]
    func send(_ bytes: [UInt8]) throws
}

/// The main run loop owns the input buffer. The feature queue holds a strong
/// reference during I/O and never touches input state. Detach on the main loop.
final class Port: Transport, @unchecked Sendable {
    let id: UInt64
    let handle: OpaquePointer
    init?(_ id: UInt64) {
        guard let h = attachUSB(id) else { return nil }
        handle = h
        self.id = id
    }
    deinit {
        let address = UInt(bitPattern: handle)
        if Thread.isMainThread {
            detachUSB(handle)
        } else {
            DispatchQueue.main.async { detachUSB(OpaquePointer(bitPattern: address)) }
        }
    }
    func get(_ report: UInt8) throws -> [UInt8] {
        var b = [UInt8](repeating: 0, count: 64)
        guard readFeature(handle, report, &b) == 0 else { throw Failure(L.noResponse) }
        return b
    }
    func send(_ bytes: [UInt8]) throws {
        let size = bytes.first == 0x82 ? 10 : 64
        guard !bytes.isEmpty, bytes.count <= size else { throw Failure(L.commandFailed) }
        let packet = bytes + [UInt8](repeating: 0, count: size - bytes.count)
        guard sendFeature(handle, packet, Int32(size)) == 0 else { throw Failure(L.commandFailed) }
    }
}

struct Device {
    let io: Transport
    var pause: (UInt32) -> Void = { usleep($0) }
    func query(_ a: UInt8, _ b: UInt8) throws -> [UInt8] {
        try io.send([0x80, a, b])
        for _ in 0..<6 {
            pause(20000)
            let r = try io.get(0x81)
            if r.count == 64 && r.starts(with: [0x81, a, b, 2]) { return r }
        }
        throw Failure(L.queryFailed)
    }
    func identity() throws -> Identity {
        let fw = try io.get(0x20)
        let date = String(decoding: fw[1...11], as: UTF8.self)
        let bytes = try io.get(0x09)
        let address = Array(bytes[1...6].reversed())
        guard Set(address).count > 1 else { throw Failure(L.noIdentity) }
        let key = SHA256.hash(data: Data(address)).map { String(format: "%02x", $0) }.joined()
        return Identity(
            key: key, suffix: address.suffix(2).map { String(format: "%02X", $0) }.joined(), firmware: date)
    }
    /// Optional identification only. Keep it out of the calibration preflight.
    func factoryFinish() -> Finish? {
        guard let report = try? query(1, 19) else { return nil }
        return Finish.decode(report: report)
    }
    func locked() throws {
        guard try query(3, 3)[4] == 1 else { throw Failure(L.unlocked) }
    }
    func values() throws -> Calibration {
        let r = try query(12, 2)
        var v = [Int]()
        for i in stride(from: 4, to: 28, by: 2) { v.append(Int(r[i]) + 256 * Int(r[i + 1])) }
        let c = Calibration(values: v)
        guard c.valid else { throw Failure(L.unusual) }
        return c
    }
    func inspect(_ identity: Identity) throws -> Calibration {
        guard let y = Int(identity.firmware.suffix(4)),
            (2022...Calendar.current.component(.year, from: Date())).contains(y)
        else {
            throw Failure(L.firmwareUnsupported)
        }
        try locked()
        guard try io.get(0x83)[3] != 1 else { throw Failure(L.interrupted) }
        return try values()
    }
    func preflight(_ key: String, _ expected: Calibration) throws {
        let info = try identity()
        guard info.key == key, expected.valid, try inspect(info) == expected else {
            throw Failure(L.changed)
        }
    }
    enum CenterAction: UInt8 {
        case begin = 1
        case finish = 2
        case sample = 3
    }
    func center(_ action: CenterAction) throws {
        try io.send([0x82, action.rawValue, 1, 1])
        pause(35000)
        let r = try io.get(0x83)
        guard r[1] == 1 && r[2] == 1 && r[3] == (action == .finish ? 2 : 1) else {
            throw Failure(L.unconfirmed)
        }
    }
    func apply(_ target: Calibration, key: String, expected: Calibration) throws {
        guard target.valid else { throw Failure(L.damaged) }
        try preflight(key, expected)
        var b: [UInt8] = [0x80, 12, 1]
        for x in target.values { b += [UInt8(x & 255), UInt8(x >> 8)] }
        try io.send(b)
        pause(150000)
        try locked()
        guard try values() == target else { throw Failure(L.applyFailed) }
    }
    // Standard DualSense returns an empty reply to both save commands.
    // Always relock, even on an I/O failure. Persistence is checked after reboot.
    func persist(key: String, expected: Calibration) throws {
        try preflight(key, expected)
        var problem: Error?
        do {
            try io.send([0x80, 3, 2, 101, 50, 64, 12])
            pause(100000)
            _ = try io.get(0x81)
        } catch { problem = error }
        for attempt in 0..<2 {
            do {
                try io.send([0x80, 3, 1])
                pause(100000)
                _ = try io.get(0x81)
                pause(800000)
                try locked()
                break
            } catch {
                if attempt == 1 { throw Failure(L.lockFailed) }
                pause(500000)
            }
        }
        if let problem { throw problem }
        guard try values() == expected else { throw Failure(L.writeChanged) }
    }
    func reboot() { try? io.send([0x80, 1, 1]) }
}
