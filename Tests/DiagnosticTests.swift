import Foundation

private final class SimulatedReports: Transport {
    var requests: [[UInt8]] = []
    var pages: [[UInt8]] = []
    var version: UInt8 = 6
    var includeExtras = true
    func send(_ bytes: [UInt8]) throws { requests.append(bytes) }
    func get(_ report: UInt8) throws -> [UInt8] {
        var b = [UInt8](repeating: 0, count: 64)
        b[0] = report
        switch report {
        case 0x20:
            b.replaceSubrange(1...19, with: "Mar 01 202508:02:55".utf8)
            b[25] = 4
            b[45] = version
        case 0x22 where includeExtras:
            b[31] = 42
            b[39] = 7
            b[45] = 42
        case 9:
            b[1] = 1
        case 0x81:
            guard let last = requests.last else { throw Failure("No query") }
            if last == [128, 112, 1] {
                guard !pages.isEmpty else { throw Failure("No page") }
                return pages.removeFirst()
            }
            b[1] = last[1]
            b[2] = last[2]
            b[3] = 2
            switch last {
            case [128, 3, 3]: b[4] = 1
            case [128, 1, 19]: b.replaceSubrange(4...20, with: "TEST00-FAKE-12345".utf8)
            case [128, 4, 3]:
                b[5] = 14
                b[7] = 8
            default: throw Failure("Unavailable")
            }
        default: throw Failure("Unavailable")
        }
        return b
    }
}

func diagnosticTests() throws -> Int {
    var count = 0
    func check(_ name: String, _ ok: Bool) throws {
        guard ok else { throw Failure(name) }
        count += 1
    }
    var raw = [UInt8](repeating: 0, count: 64)
    var frame = Frame()
    try check("reject non-input ID", decodeUSBFrame(raw, 64, &frame) == 0)
    raw[0] = 1
    try check("reject short USB input", decodeUSBFrame(raw, 63, &frame) == 0)
    raw[8] = 8
    raw[16] = 0xfd
    raw[17] = 0xff
    raw[26] = 1
    raw[27] = 32
    raw.replaceSubrange(33..<37, with: [0, 0x56, 0x34, 0x12])
    raw[37] = 128
    raw[53] = 0x13
    raw[54] = 0xf5
    try check("valid report", decodeUSBFrame(raw, 64, &frame) == 1)
    let reading = Live(frame)
    try check("charging", reading.power.state == .charging && reading.power.percent == 35)
    try check("headphones and mute", reading.audio == 5)
    try check("signed gyro and acceleration", reading.gyro.x == -3 && reading.acceleration.z == 8193)
    try check(
        "touch coordinates",
        reading.firstTouch?.x == 0x456 && reading.firstTouch?.y == 0x123 && reading.secondTouch == nil)
    try check("touch is not a click", reading.pressed == 0)
    try check("out-of-bounds touch", TouchPoint(0xffff_ff00) == nil)
    try check("discharging", Battery(0).state == .discharging && Battery(0).percent == 5)
    try check("maximum level", Battery(0x1a).percent == 100)
    try check("full override", Battery(0x20).state == .full && Battery(0x20).label == "100%")
    try check("unknown state", Battery(0x46).state == .unknown)
    try check("temperature", Battery(0xb1).state == .temperature)
    for code: UInt8 in [0x1f, 0x46, 0xa2, 0xb7, 0xf0] {
        try check("no misleading percentage", Battery(code).percent == nil)
    }
    let directions: [[PadButton]] = [
        [.up], [.up, .right], [.right], [.right, .down], [.down], [.down, .left], [.left], [.left, .up], [],
        [], [], [], [], [], [], [],
    ]
    var buttons = ButtonTest()
    for (hat, keys) in directions.enumerated() {
        raw[8] = UInt8(hat)
        _ = decodeUSBFrame(raw, 64, &frame)
        let input = Live(frame)
        try check("D-pad \(hat)", input.pressed == keys.reduce(0) { $0 | $1.bit })
        buttons.record(input.pressed)
    }
    try check("release directions", buttons.total == 4)
    raw[8] = 8
    let others: [PadButton] = [
        .square, .cross, .circle, .triangle, .l1, .r1, .l2, .r2, .create, .options, .l3, .r3, .ps, .touchpad,
        .mute,
    ]
    for (i, key) in others.enumerated() {
        let offset = 8 + (i + 4) / 8
        let saved = raw[offset]
        raw[offset] |= UInt8(1 << ((i + 4) % 8))
        _ = decodeUSBFrame(raw, 64, &frame)
        let mask = Live(frame).pressed
        try check("single \(key)", mask == key.bit)
        buttons.record(mask)
        buttons.record(mask)
        try check("held \(key)", buttons.counts[key.rawValue] == 0 && !buttons.complete)
        buttons.record(0)
        try check("single release \(key)", buttons.counts[key.rawValue] == 1)
        raw[offset] = saved
    }
    try check("all 19", buttons.complete && buttons.total == 19)
    var second = ButtonTest(held: PadButton.l3.bit)
    second.record(0)
    try check("held on entry and isolated", second.total == 0 && buttons.complete)
    second.record(PadButton.ps.bit | PadButton.options.bit)
    second.record(0)
    try check("chord", second.total == 2 && second.flagged == 0)
    second.confirmAttempts()
    second.confirmAttempts()
    try check("confirm only once", second.flagged.nonzeroBitCount == 17 && second.repeated == 0)
    second.retry()
    second.record(PadButton.l1.bit)
    second.record(0)
    second.confirmAttempts()
    try check(
        "repeat only missing keys",
        second.repeated.nonzeroBitCount == 16 && second.flagged & PadButton.l1.bit == 0)
    second.record(PadButton.r3.bit)
    second.resume(held: 0)
    second.record(0)
    try check("interrupted press ignored", second.total == 3)
    var sweep = Sweep()
    sweep.add(Stick(), 1)
    try check("squeeze only", !sweep.triggerReleased)
    sweep.add(Stick(), 0)
    try check("release trigger", sweep.triggerReleased && sweep.coverage == 0)

    func sample(_ x: UInt8) -> RestSample {
        var r = RestSample()
        for _ in 0..<1250 { r.add(Stick(x, 128)) }
        return r
    }
    var history = CenterHistory()
    try check("no test", history.advice(threshold: 4, calibrated: false) == nil)
    history.finish(sample(128))
    try check("8-bit rounding", history.advice(threshold: 0, calibrated: false) == .normal)
    history.finish(sample(136))
    try check("single high", history.advice(threshold: 4, calibrated: false) == .retest)
    history.finish(sample(136))
    try check("not released again", history.advice(threshold: 4, calibrated: false) == .retest)
    history.observe(Stick(255, 128))
    history.finish(sample(137))
    try check("consistent bias", history.advice(threshold: 4, calibrated: false) == .calibrate)
    try check("post calibration", history.advice(threshold: 4, calibrated: true) == .inspect)
    try check("custom threshold", history.advice(threshold: 9, calibrated: false) == .normal)
    history.observe(Stick(20, 128))
    history.finish(sample(118))
    try check("opposite offsets", history.advice(threshold: 4, calibrated: false) == .unstable)
    history.observe(Stick(255, 128))
    history.finish(sample(101))
    try check("guide cannot handle", history.advice(threshold: 4, calibrated: false) == .inspect)
    history.finish(sample(128))
    try check("recovered", history.advice(threshold: 4, calibrated: true) == .normal)
    var interrupted = DriftTest()
    var input = Live()
    input.time = 1
    interrupted.add(input)
    input.time += 4.9
    interrupted.add(input)
    try check("USB gap resets drift", interrupted.count == 1 && interrupted.progress == 0)
    input.a = Stick(0, 0)
    interrupted.add(input)
    try check("motion resets drift", interrupted.count == 0)

    var block = [UInt8](repeating: 0, count: 336)
    block[22] = 2
    block[23] = 1
    block[61] = 17
    block[111] = 10
    block[167] = 11
    block[171] = 12
    block[187] = 13
    block[69] = 255
    block[70] = 255
    let pages: [[UInt8]] = (0..<6).map { i in
        var page: [UInt8] = [129, 112, 1, i == 5 ? 2 : 3]
        page += block[(56 * i)..<(56 * i + 56)]
        page += [0, 0, 0, 0]
        return page
    }
    let io = SimulatedReports()
    let device = Device(io: io, pause: { _ in })
    io.pages = [[129, 112, 1, 3]] + pages
    let info = device.details()
    try check("revision", info.firmware?.board == "BDM-020")
    try check("usage offsets", info.usage?.active == 258 && info.usage?.fullCharges == 17)
    try check("empty field", info.usage?.bluetooth == nil)
    try check("touch counts", info.usage?.presses[.touchpad] == 12 && info.usage?.touches == 11)
    try check("button counts", info.usage?.presses[.up] == 10 && info.usage?.presses[.mute] == 13)
    try check("touch firmware", info.touchVersion == "7.0.0.0" && info.patch == 42)
    try check("private fields", info.host == nil && info.address == "00:00:00:00:00:01")
    try check("serial masked", ControllerDetails.masked("PRIVATE0000", reveal: false) == "••••  0000")
    try check("voltage fallback", device.powerSample().millivolts == 3584)
    try check("NTC estimate", abs((device.powerSample().estimatedCelsius ?? 0) - 25) < 0.1)
    try check("invalid ADC", PowerSample(millivolts: 0, thermistor: 4096).estimatedCelsius == nil)
    io.pages = [pages[5]]
    try check("short response", try device.readUsage() == nil)
    io.pages = Array(repeating: pages[0], count: 6)
    try check("missing last page", try device.readUsage() == nil)
    io.version = 2
    io.includeExtras = false
    io.requests = []
    let old = device.details()
    try check(
        "old firmware", old.usage == nil && old.touchVersion == nil && !io.requests.contains([128, 112, 1]))
    try check(
        "no write commands",
        io.requests.allSatisfy {
            $0.first == 128 && $0 != [128, 3, 1] && $0 != [128, 3, 2] && $0 != [128, 12, 1]
        })
    print("\(count) diagnostic checks passed")
    return count
}
