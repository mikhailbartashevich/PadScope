import Foundation

private let baseline = Calibration(values: [
    500, 500, 500, 500, 3500, 3500, 3500, 3500, 2048, 2048, 2048, 2048,
])
private let tuned = Calibration(values: [500, 500, 500, 500, 3500, 3500, 3500, 3500, 2050, 2040, 2060, 2055])

// Deterministic fake. The test binary never opens an HID device.
private final class Fake: Transport {
    var current = baseline
    var saved = baseline
    var protected = true
    var dropUnlockReply = false
    var last: [UInt8] = []
    var sent: [[UInt8]] = []
    var rejectSample = false
    var identity: UInt8 = 10
    var finishCode = "00"
    func send(_ bytes: [UInt8]) throws {
        last = bytes
        sent.append(bytes)
        switch Array(bytes.prefix(3)) {
        case [128, 3, 2]: protected = false
        case [128, 3, 1]:
            saved = current
            protected = true
        case [128, 12, 1]:
            current = Calibration(
                values: stride(from: 3, to: 27, by: 2).map { Int(bytes[$0]) + 256 * Int(bytes[$0 + 1]) })
        case [128, 1, 1]: current = saved
        case [130, 2, 1]: current = tuned
        default: break
        }
    }
    func get(_ report: UInt8) throws -> [UInt8] {
        var b = [UInt8](repeating: 0, count: 64)
        b[0] = report
        switch report {
        case 0x20: b.replaceSubrange(1...11, with: "Jan 01 2025".utf8)
        case 0x09: b[1] = identity
        case 0x83:
            if last.first == 130 && !rejectSample {
                b[1] = 1
                b[2] = 1
                b[3] = last[1] == 2 ? 2 : 1
            }
        case 0x81:
            if last == [128, 1, 19] {
                b[1] = 1
                b[2] = 19
                b[3] = 2
                b.replaceSubrange(4...9, with: ("A123" + finishCode).utf8)
            } else if last == [128, 3, 3] {
                b[1] = 3
                b[2] = 3
                b[3] = 2
                b[4] = protected ? 1 : 0
            } else if last == [128, 12, 2] {
                b[1] = 12
                b[2] = 2
                b[3] = 2
                for (i, x) in current.values.enumerated() {
                    b[4 + i * 2] = UInt8(x & 255)
                    b[5 + i * 2] = UInt8(x >> 8)
                }
            } else if !protected && dropUnlockReply {
                throw Failure("USB failure")
            }
        default: break
        }
        return b
    }
}

@main struct Tests {
    static func rejects(_ work: () throws -> Void) -> Bool {
        do {
            try work()
            return false
        } catch { return true }
    }
    static func main() throws {
        var passed = try diagnosticTests()
        func test(_ title: String, _ result: @autoclosure () throws -> Bool) throws {
            guard try result() else { throw Failure(title) }
            print("PASS", title)
            passed += 1
        }
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let db = Library(folder: temp)
        defer { try? FileManager.default.removeItem(at: temp) }
        let fake = Fake()
        let device = Device(io: fake, pause: { _ in })
        let info = try device.identity()
        try test("read parameters", try device.inspect(info) == baseline)
        for finish in Finish.allCases {
            fake.finishCode = finish.rawValue
            try test("factory finish " + finish.rawValue, device.factoryFinish() == finish)
        }
        fake.finishCode = "XX"
        try test(
            "unknown finish does not break diagnostics",
            try device.factoryFinish() == nil && device.inspect(info) == baseline)
        try test("reject missing serial", Finish.decode(report: [0x81, 1, 19, 2]) == nil)
        try test(
            "reject unrelated response",
            Finish.decode(report: [0x81, 12, 2, 2] + Array("A12300".utf8)) == nil)
        try test("reject invalid serial", Finish.decode(report: [0x81, 1, 19, 2, 0, 0, 0, 0, 48, 48]) == nil)
        try test("reject malformed payload", !Calibration(values: [1, 2]).valid)
        try test("check identity", rejects { try device.preflight("unknown", baseline) })
        try test("reject stale data", rejects { try device.persist(key: info.key, expected: tuned) })
        try test("no unlock on mismatch", !fake.sent.contains { $0.starts(with: [128, 3, 2]) })
        fake.protected = false
        try test("reject unprotected memory", rejects { try device.preflight(info.key, baseline) })
        fake.protected = true
        fake.rejectSample = true
        try test("invalid sample acknowledgement", rejects { try device.center(.sample) })
        fake.rejectSample = false
        try device.center(.begin)
        for _ in 0..<4 { try device.center(.sample) }
        try device.center(.finish)
        try test("temporary center only", fake.current == tuned && fake.saved == baseline)
        try device.apply(baseline, key: info.key, expected: tuned)
        try test("temporary restore", fake.current == baseline && fake.protected)
        try device.apply(tuned, key: info.key, expected: baseline)
        try device.persist(key: info.key, expected: tuned)
        device.reboot()
        try test("save and reboot", fake.protected && fake.current == tuned && fake.saved == tuned)
        fake.dropUnlockReply = true
        try test(
            "failed acknowledgement does not report success",
            rejects { try device.persist(key: info.key, expected: tuned) })
        try test("always relock", fake.protected)
        var profiles = [Profile]()
        for i in 0..<4 {
            fake.identity = UInt8(i + 1)
            let id = try device.identity()
            var p = Profile(id: id.key, suffix: id.suffix, name: "Controller \(i)", color: i)
            if i > 0 { p.factoryFinish = Finish.allCases[i] }
            if i == 2 { p.customFinish = .teal }
            p.save("My setup", i % 2 == 0 ? tuned : baseline)
            profiles.append(p)
        }
        try db.write(profiles)
        let loaded = try db.read()
        try test("four profiles round trip", loaded == profiles)
        try test("legacy profiles without shell fields", loaded[0].finish == nil)
        let connected = Set(loaded.dropFirst().map(\.id))
        func icon(_ index: Int) -> Finish? {
            loaded.dockFinish(selected: loaded[index].id, isConnected: connected.contains)
        }
        try test("Dock follows connected controller", icon(3) == .nova)
        try test("Dock respects a replacement shell", icon(2) == .teal)
        try test("offline selection uses first connected controller", icon(0) == .midnight)
        try test(
            "last disconnect restores steel", loaded.dockFinish(selected: loaded[2].id) { _ in false } == nil)
        try test("unknown finish keeps steel", loaded.dockFinish(selected: loaded[0].id) { _ in true } == nil)
        try test(
            "independent finishes and accents",
            loaded[1].finish == .midnight && loaded[2].finish == .teal && loaded[2].color == 2)
        var customized = loaded[2]
        customized.customFinish = nil
        try test("remove manual override", customized.finish == .cosmic)
        try test("matching snapshot", loaded[0].permits(loaded[0].snapshots[0]))
        try test("cross-controller restore blocked", !loaded[1].permits(loaded[0].snapshots[0]))
        try db.write(profiles + [profiles[0]])
        try test("duplicate profile blocked", rejects { _ = try db.read() })
        try db.write([Profile(id: "bad", suffix: "", name: "bad", color: 100)])
        try test("bad palette index blocked", rejects { _ = try db.read() })
        var sweep = Sweep()
        for i in 0..<72 {
            let angle = Double(i) * Double.pi / 36
            var s = Stick()
            s.x = sin(angle)
            s.y = cos(angle)
            sweep.add(s, 1)
        }
        try test("full sweep", sweep.coverage == 100 && sweep.trigger == 1)
        var drift = DriftTest()
        var live = Live()
        live.a = Stick(132, 125)
        for i in 0...1250 {
            live.time = Double(i) / 250
            drift.add(live)
        }
        try test("drift test", drift.complete && drift.count == 1251 && drift.peakA == live.a.radius)
        for step in 0...3 {
            var g = Guide(step: step)
            var f = Live()
            let corner = Stick(step % 2 == 0 ? 20 : 235, step < 2 ? 20 : 235)
            f.a = corner
            for i in 0...15 {
                f.time = Double(i) / 50
                _ = g.add(f)
            }
            try test("one stick cannot arm step \(step)", !g.armed)
            f.b = corner
            for i in 16...30 {
                f.time = Double(i) / 50
                _ = g.add(f)
            }
            try test("step \(step) armed", g.armed)
            f.a = Stick(127, 128)
            f.b = f.a
            f.l = 1
            var sampled = false
            for i in 31...65 {
                f.time = Double(i) / 50
                sampled = g.add(f)
            }
            try test("trigger blocks step \(step)", !sampled)
            f.l = 0
            for i in 66...98 {
                f.time = Double(i) / 50
                sampled = g.add(f)
            }
            try test("stable release \(step)", sampled)
        }
        let captureDate = Date(timeIntervalSinceReferenceDate: 700_000_001)
        var privateInfo = ControllerDetails()
        privateInfo.serial = "PRIVATE-CONTROLLER-ID"
        privateInfo.address = "PRIVATE-CONTROLLER-MAC"
        privateInfo.host = "PRIVATE-PAIRING"
        privateInfo.mcu = "PRIVATE-MCU-ID"
        privateInfo.usage = Usage([UInt8](repeating: 0, count: 336))
        var record = ControllerReading(owner: profiles[0].id, date: captureDate)
        record.details = DeviceFacts(privateInfo)
        record.detailsDate = captureDate
        record.lastTest = drift
        record.calibration = tuned
        record.temporary = true
        record.live.power = Battery(0x14)
        record.buttonTest.record(PadButton.ps.bit)
        record.buttonTest.record(0)
        record.left = sweep
        let serialized = String(decoding: try JSONEncoder().encode(record), as: UTF8.self)
        try test("private identifiers omitted", !serialized.contains("PRIVATE-"))
        try db.saveReading(record)
        let saved = db.lastReading(profiles[0].id)
        try test("saved time and owner", saved?.date == captureDate && saved?.owner == profiles[0].id)
        try test("saved diagnostics", saved?.left.coverage == 100 && saved?.lastTest?.complete == true)
        try test("saved button state", saved?.buttonTest.total == 1)
        try test("saved calibration", saved?.calibration == tuned && saved?.temporary == true)
        try test(
            "saved counters and battery",
            saved?.details?.usage?.active == 0 && saved?.live.power.percent == 45)
        try test("legacy profile lacks invented snapshot", db.lastReading(profiles[1].id) == nil)
        for (i, p) in profiles.enumerated() {
            try db.saveReading(
                ControllerReading(owner: p.id, date: captureDate.addingTimeInterval(Double(i + 1))))
        }
        for (i, p) in profiles.enumerated() {
            try test(
                "isolated capture \(i)",
                db.lastReading(p.id)?.date == captureDate.addingTimeInterval(Double(i + 1)))
        }
        record.left.bins.removeAll()
        try test("invalid coverage rejected", rejects { try db.saveReading(record) })
        try test(
            "reject escaping paths",
            rejects { try db.saveReading(ControllerReading(owner: "../other", date: captureDate)) })
        let initialRequest = WriteRequest(
            key: "test", label: "Pad", portID: 7, expected: tuned, calibrated: true)
        var request = initialRequest
        try test("requires confirmation", request.phase == .confirm && !request.phase.running)
        try test(
            "start shows progress",
            request.begin(key: "test", portID: 7, values: tuned, ready: true) && request.phase.running)
        try test(
            "duplicate confirmation blocked",
            !request.begin(key: "test", portID: 7, values: tuned, ready: true))
        request.written(now: captureDate)
        try test(
            "reboot still locked",
            request.phase.running && !request.begin(key: "test", portID: 7, values: tuned, ready: true))
        request.verify(key: "other", portID: 8, values: tuned, now: captureDate)
        request.verify(key: "test", portID: 7, values: tuned, now: captureDate)
        try test("only a matching reconnect can verify", request.phase.running)
        var timeoutRequest = request
        timeoutRequest.expire(now: captureDate.addingTimeInterval(19))
        try test(
            "timeout releases lock",
            timeoutRequest.phase == .failed(L.timeout) && !timeoutRequest.phase.running)
        var mismatch = request
        mismatch.verify(key: "test", portID: 8, values: baseline, now: captureDate)
        try test("mismatch reported", mismatch.phase == .failed(L.mismatch))
        request.verify(key: "test", portID: 8, values: tuned, now: captureDate)
        try test("verified save", request.phase == .saved && !request.phase.running)
        var stale = initialRequest
        try test(
            "stale confirmation fails visibly",
            !stale.begin(key: "test", portID: 8, values: tuned, ready: true)
                && stale.phase == .failed(L.connectionChanged))
        var interrupted = initialRequest
        _ = interrupted.begin(key: "test", portID: 7, values: tuned, ready: true)
        interrupted.fail(L.unplugged)
        try test(
            "failure releases lock", interrupted.phase == .failed(L.unplugged) && !interrupted.phase.running)
        let previous = Language.current
        defer { Language.current = previous }
        Language.current = .english
        try test("English labels", L.check == "Diagnostics" && L.start == "Start")
        Language.current = .russian
        try test("Russian labels", L.check == "Проверка" && L.start == "Начать")
        print("\(passed) checks passed")
    }
}
