import Foundation

struct Snapshot: Identifiable, Codable, Equatable {
    var id = UUID()
    enum Origin: String, Codable {
        case initial, after, before, beforeProfile, deviceSave
        var title: String {
            switch self {
            case .initial: L.initial
            case .after: L.after
            case .before: L.before
            case .beforeProfile: L.beforeProfile
            case .deviceSave: L.deviceSave
            }
        }
    }
    var displayName: String { origin?.title ?? name }
    var origin: Origin? = nil
    let owner: String
    var name: String
    var date = Date()
    let calibration: Calibration
}

struct Profile: Identifiable, Codable, Equatable {
    let id: String
    var suffix: String
    var name: String
    var color: Int
    var factoryFinish: Finish?
    var customFinish: Finish?
    var finish: Finish? { customFinish ?? factoryFinish }
    var deadZone = 5.0
    var snapshots: [Snapshot] = []
    mutating func save(_ title: String, _ c: Calibration, origin: Snapshot.Origin? = nil) {
        snapshots.insert(Snapshot(origin: origin, owner: id, name: title, calibration: c), at: 0)
    }
    func permits(_ snapshot: Snapshot) -> Bool {
        snapshot.owner == id && snapshot.calibration.valid && snapshots.contains(snapshot)
    }
}

extension Array where Element == Profile {
    /// Browsing a disconnected controller keeps the Dock tied to a real connection.
    func dockFinish(selected: String, isConnected: (String) -> Bool) -> Finish? {
        if isConnected(selected) { return first { $0.id == selected }?.finish }
        return first { isConnected($0.id) }?.finish
    }
}

struct Library {
    let file: URL
    init(
        folder: URL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("PadScope")
    ) {
        file = folder.appendingPathComponent("Controllers.json")
    }
    func read() throws -> [Profile] {
        guard FileManager.default.fileExists(atPath: file.path) else { return [] }
        let profiles = try JSONDecoder().decode([Profile].self, from: Data(contentsOf: file))
        guard Set(profiles.map(\.id)).count == profiles.count,
            profiles.allSatisfy({ p in
                Set(p.snapshots.map(\.id)).count == p.snapshots.count && (0..<6).contains(p.color)
                    && (0...20).contains(p.deadZone)
                    && p.snapshots.allSatisfy { $0.owner == p.id && $0.calibration.valid }
            })
        else { throw Failure(L.badLibrary) }
        return profiles
    }
    func write(_ profiles: [Profile]) throws {
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(profiles).write(to: file, options: .atomic)
    }
}

struct Stick: Equatable, Codable {
    var x: Double = 0, y: Double = 0
    init() {}
    init(_ x: UInt8, _ y: UInt8) {
        self.x = (Double(x) - 127.5) / 127.5
        self.y = (Double(y) - 127.5) / 127.5
    }
    var radius: Double { hypot(x, y) }
    static let minimumRadius = Stick(128, 128).radius
    var corner: Int? {
        guard radius > 0.72, abs(x) > 0.30, abs(y) > 0.30 else { return nil }
        return (x > 0 ? 1 : 0) + (y > 0 ? 2 : 0)
    }
    func close(to s: Stick) -> Bool { max(abs(x - s.x), abs(y - s.y)) <= 3.1 / 127.5 }
}

struct Live: Codable {
    func matchesInput(_ other: Live) -> Bool {
        a == other.a && b == other.b && l == other.l && r == other.r && face == other.face
            && buttons == other.buttons && system == other.system
            && firstTouch == other.firstTouch && secondTouch == other.secondTouch
    }
    var a = Stick(), b = Stick()
    var l = 0.0, r = 0.0
    var face = 8, buttons = 0, system = 0
    var time = 0.0
    var power = Battery(0x30)
    var audio: UInt8 = 0
    var gyro = SIMD3<Int16>.zero, acceleration = SIMD3<Int16>.zero
    var firstTouch: TouchPoint?, secondTouch: TouchPoint?
    init() {}
    init(_ f: Frame) {
        time = Double(f.time) * 1e-9
        a = Stick(f.x, f.y)
        b = Stick(f.u, f.v)
        l = Double(f.l) / 255
        r = Double(f.r) / 255
        face = Int(f.face)
        buttons = Int(f.buttons)
        system = Int(f.system)
        power = Battery(f.power)
        audio = f.audio
        gyro = SIMD3(f.gx, f.gy, f.gz)
        acceleration = SIMD3(f.ax, f.ay, f.az)
        firstTouch = TouchPoint(f.touch1)
        secondTouch = TouchPoint(f.touch2)
    }
    var released: Bool { a.radius < 0.12 && b.radius < 0.12 && l == 0 && r == 0 && buttons & 0xC0 == 0 }
}

/// One bin per five degrees. Coverage is independent of the order of movement.
struct Sweep: Codable {
    var bins = [Double](repeating: 0, count: 72)
    var trigger = 0.0
    var triggerReleased = false
    var coverage: Int { Int((100 * Double(bins.filter { $0 >= 0.90 }.count) / Double(bins.count)).rounded()) }
    mutating func add(_ s: Stick, _ value: Double) {
        trigger = max(trigger, value)
        if trigger == 1 && value == 0 { triggerReleased = true }
        guard s.radius > 0.1 else { return }
        let i = (Int((atan2(s.y, s.x) * 36 / .pi).rounded()) + 72) % 72
        bins[i] = max(bins[i], s.radius)
    }
}

struct RestSample: Codable {
    private(set) var peak = 0.0
    private(set) var mean = Stick()
    private var count = 0
    mutating func add(_ stick: Stick) {
        count += 1
        peak = max(peak, stick.radius)
        mean.x += (stick.x - mean.x) / Double(count)
        mean.y += (stick.y - mean.y) / Double(count)
    }
}

enum CenterAdvice: Equatable {
    case normal, retest, calibrate, inspect, unstable
}

/// Repeating a test without moving the stick doesn't verify its return to center.
struct CenterHistory: Codable {
    private var previous: RestSample?
    private var latest: RestSample?
    private var moved = false
    mutating func observe(_ stick: Stick) {
        if stick.radius > 0.5 { moved = true }
    }
    mutating func finish(_ reading: RestSample) {
        previous = moved ? latest : nil
        latest = reading
        moved = false
    }
    func advice(threshold: Double, calibrated: Bool) -> CenterAdvice? {
        guard let latest else { return nil }
        // The middle of an 8-bit axis falls between 127 and 128.
        let limit = max(threshold / 100, Stick.minimumRadius)
        if latest.peak <= limit { return .normal }
        guard let previous, previous.peak > limit else { return .retest }
        let a = previous.mean
        let b = latest.mean
        let aligned = a.x * b.x + a.y * b.y > 0.8 * a.radius * b.radius
        let consistent =
            a.radius > limit && b.radius > limit && aligned
            && previous.peak - a.radius <= 0.02 && latest.peak - b.radius <= 0.02
        if consistent {
            // The center guide requires the sticks to return within 12%.
            return calibrated || max(a.radius, b.radius) >= 0.12 ? .inspect : .calibrate
        }
        if min(previous.peak, latest.peak) > limit + 0.02 { return .unstable }
        return .retest
    }
}

struct DriftTest: Codable {
    var start: Double?
    var last: Double = 0
    var count = 0
    var left = RestSample(), right = RestSample()
    var peakA: Double { left.peak }
    var peakB: Double { right.peak }
    var complete: Bool { progress >= 1 }
    var progress: Double { min(1, max(0, (last - (start ?? last)) / 5)) }
    mutating func add(_ f: Live) {
        if complete { return }
        if f.time - last > 0.12 || max(f.a.radius, f.b.radius) > 0.40 { self = DriftTest() }
        guard max(f.a.radius, f.b.radius) <= 0.40 else { return }
        if start == nil { start = f.time }
        last = f.time
        count += 1
        left.add(f.a)
        right.add(f.b)
    }
}

/// A step arms after both sticks hold the same corner. Only a stable, released
/// sample may advance it. Input gaps invalidate the dwell period.
struct Guide {
    static var captions: [String] { [L.upLeft, L.upRight, L.downLeft, L.downRight] }
    static let arrows = ["arrow.up.left", "arrow.up.right", "arrow.down.left", "arrow.down.right"]
    var step = 0
    var armed = false
    var since: Double?
    var anchor: Live?
    var last = 0.0
    var progress = 0.0
    mutating func add(_ f: Live) -> Bool {
        if f.time - last > 0.12 {
            anchor = nil
            since = nil
            progress = 0
        }
        last = f.time
        if !armed {
            if f.a.corner == step && f.b.corner == step {
                if since == nil { since = f.time }
                progress = min(1, (f.time - (since ?? f.time)) / 0.20)
                if progress >= 1 {
                    armed = true
                    progress = 0
                }
            } else {
                since = nil
                progress = 0
            }
        } else {
            if !f.released {
                anchor = nil
                progress = 0
                return false
            }
            if let a = anchor, f.a.close(to: a.a), f.b.close(to: a.b) {
                progress = min(1, (f.time - a.time) / 0.55)
                return progress >= 1
            }
            anchor = f
            progress = 0
        }
        return false
    }
}
