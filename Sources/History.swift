import Foundation

/// Data shared by the live panels and the last read-only view of a controller.
/// A device handle, write permission and full identifiers never enter this type.
struct ControllerReading: Codable {
    let owner: String
    let date: Date
    var live = Live()
    var rate = 0
    var left = Sweep(), right = Sweep()
    var leftHistory = CenterHistory(), rightHistory = CenterHistory()
    var lastTest: DriftTest?
    var buttonTest = ButtonTest()
    var calibration: Calibration?
    var calibratedHere = false
    var temporary = false
    var threshold = 5.0
    var firmwareDate: String?
    var powerSample: PowerSample?
    var details: DeviceFacts?
    var detailsDate: Date?

    var valid: Bool {
        guard left.bins.count == 72, right.bins.count == 72,
            buttonTest.counts.count == PadButton.allCases.count,
            calibration?.valid != false, lastTest?.complete != false,
            (0...20).contains(threshold), (0...1).contains(live.l), (0...1).contains(live.r),
            (0...1).contains(left.trigger), (0...1).contains(right.trigger),
            live.a.radius <= 1.5, live.b.radius <= 1.5,
            (0...100).contains(live.power.percent ?? 0)
        else { return false }
        return true
    }
}

/// Allowlist of non-identifying firmware fields. ControllerDetails is intentionally not Codable.
struct DeviceFacts: Codable {
    let firmware: Firmware?
    let patch: Int?
    let touchVersion, touchBuild: String?
    let locked: Bool?
    let usage: Usage?
    init(_ raw: ControllerDetails) {
        firmware = raw.firmware
        patch = raw.patch
        touchVersion = raw.touchVersion
        touchBuild = raw.touchBuild
        locked = raw.locked
        usage = raw.usage
    }
}

extension Library {
    private func readingURL(_ id: String) throws -> URL {
        guard !id.isEmpty, id.utf8.count <= 128,
            id.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") })
        else { throw Failure(L.badLibrary) }
        return file.deletingLastPathComponent().appendingPathComponent("LastReadings", isDirectory: true)
            .appendingPathComponent(id).appendingPathExtension("json")
    }

    func lastReading(_ id: String) -> ControllerReading? {
        guard let url = try? readingURL(id), let bytes = try? Data(contentsOf: url),
            let value = try? JSONDecoder().decode(ControllerReading.self, from: bytes),
            value.owner == id, value.valid
        else { return nil }
        return value
    }

    func saveReading(_ value: ControllerReading) throws {
        guard value.valid else { throw Failure(L.badLibrary) }
        let url = try readingURL(value.owner)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(value).write(to: url, options: .atomic)
    }
}
