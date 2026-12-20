import Foundation

/// Bits 4...18 are in USB report order. The hat is expanded into bits 0...3.
enum PadButton: Int, CaseIterable, Codable {
    case up, right, down, left
    case square, cross, circle, triangle
    case l1, r1, l2, r2, create, options, l3, r3
    case ps, touchpad, mute

    var bit: UInt32 { 1 << rawValue }

    var name: String {
        switch self {
        case .up: L.text("Up", "Вверх")
        case .right: L.text("Right", "Вправо")
        case .down: L.text("Down", "Вниз")
        case .left: L.text("Left", "Влево")
        case .square: L.text("Square", "Квадрат")
        case .cross: L.text("Cross", "Крест")
        case .circle: L.text("Circle", "Круг")
        case .triangle: L.text("Triangle", "Треугольник")
        case .l1: "L1"
        case .l2: "L2"
        case .l3: "L3"
        case .r1: "R1"
        case .r2: "R2"
        case .r3: "R3"
        case .create: "Create"
        case .options: "Options"
        case .ps: "PS"
        case .touchpad: L.text("Touchpad", "Тачпад")
        case .mute: L.text("Mute", "Микрофон")
        }
    }

    var symbol: String? {
        switch self {
        case .up: "arrow.up"
        case .right: "arrow.right"
        case .down: "arrow.down"
        case .left: "arrow.left"
        case .square: "square"
        case .triangle: "triangle"
        case .circle: "circle"
        case .cross: "xmark"
        default: nil
        }
    }
}

extension Live {
    private static let hats: [UInt32] = [1, 3, 2, 6, 4, 12, 8, 9, 0, 0, 0, 0, 0, 0, 0, 0]
    var pressed: UInt32 {
        Self.hats[face & 15] | UInt32(face & 0xf0) | UInt32(buttons & 255) << 8 | UInt32(system & 7) << 16
    }
    func isDown(_ key: PadButton) -> Bool { pressed & key.bit != 0 }
}

/// Track transitions on every report, including taps shorter than a display frame.
/// A key held on entry or reset must be released and pressed again.
struct ButtonTest: Codable {
    private var previous: UInt32
    private var pending: UInt32 = 0
    private(set) var verified: UInt32 = 0
    private(set) var counts = Array(repeating: 0, count: PadButton.allCases.count)
    private(set) var flagged: UInt32 = 0
    private(set) var repeated: UInt32 = 0
    private(set) var review = false
    var total: Int { verified.nonzeroBitCount }
    var complete: Bool { total == PadButton.allCases.count && previous == 0 }
    var missing: UInt32 { ((1 << PadButton.allCases.count) - 1) & ~verified | previous }
    init(held: UInt32 = 0) { previous = held }
    mutating func resume(held: UInt32) {
        previous = held
        pending = 0
        updateFlags()
    }
    private mutating func updateFlags() {
        flagged &= missing
        repeated &= flagged
        if flagged == 0 { review = false }
    }
    /// Only the operator can tell us that a silent button was actually tried.
    mutating func confirmAttempts() {
        guard !review else { return }
        repeated = flagged & missing
        flagged = missing
        review = flagged != 0
    }
    mutating func retry() {
        review = false
    }
    @discardableResult
    mutating func record(_ current: UInt32) -> Bool {
        guard current != previous else { return false }
        let released = pending & ~current
        pending = (pending | (current & ~previous)) & current
        previous = current
        verified |= released
        updateFlags()
        for key in PadButton.allCases where released & key.bit != 0 { counts[key.rawValue] += 1 }
        return true
    }
}
