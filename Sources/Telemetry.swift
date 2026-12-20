import Foundation

struct TouchPoint: Equatable, Codable {
    let x, y: Int
    init?(_ packed: UInt32) {
        guard packed & 0x80 == 0 else { return nil }
        x = Int(packed >> 8 & 0xfff)
        y = Int(packed >> 20)
        guard x < 1920, y < 1080 else { return nil }
    }
}

struct Battery: Equatable, Codable {
    enum State: UInt8, Codable {
        case discharging, charging, full
        case outOfRange = 10
        case temperature = 11
        case fault = 15
        case unknown = 255
        var title: String {
            switch self {
            case .discharging: L.text("Discharging", "Разряжается")
            case .charging: L.text("Charging", "Заряжается")
            case .full: L.text("Fully charged", "Заряжен")
            case .outOfRange: L.text("Charging paused", "Зарядка остановлена")
            case .temperature: L.text("Temperature error", "Ошибка температуры")
            case .fault: L.text("Charge error", "Ошибка зарядки")
            case .unknown: L.text("Unknown", "Нет данных")
            }
        }
    }
    let state: State
    let percent: Int?
    init(_ raw: UInt8) {
        state = State(rawValue: raw >> 4) ?? .unknown
        let level = Int(raw & 15)
        // The pad gives deciles. Use the midpoint, as in Linux hid-playstation.
        switch state {
        case .full: percent = 100
        case .charging, .discharging: percent = level <= 10 ? min(100, level * 10 + 5) : nil
        default: percent = nil
        }
    }
    var label: String {
        guard let percent else { return "—" }
        return (percent == 100 ? "" : "≈") + "\(percent)%"
    }
}

extension Array where Element == UInt8 {
    // All callers validate the fixed length report or counter block first.
    fileprivate func word(_ i: Int) -> Int { Int(self[i]) | Int(self[i + 1]) << 8 }
    fileprivate func dword(_ i: Int) -> Int { word(i) | word(i + 2) << 16 }
    fileprivate func ascii(_ i: Int, _ length: Int) -> String? {
        let bytes = self[i..<(i + length)].prefix { $0 != 0 && $0 != 255 }
        guard !bytes.isEmpty, bytes.allSatisfy({ (32...126).contains($0) }) else { return nil }
        let value = String(decoding: bytes, as: UTF8.self).trimmingCharacters(in: .whitespaces)
        return value.isEmpty ? nil : value
    }
    fileprivate func hex(_ i: Int, _ length: Int, address: Bool = false) -> String? {
        let bytes = self[i..<(i + length)]
        guard bytes.contains(where: { $0 != 0 }), bytes.contains(where: { $0 != 255 }) else { return nil }
        let pairs = bytes.map { String(format: "%02X", $0) }
        return address ? pairs.reversed().joined(separator: ":") : pairs.joined()
    }
}

struct Firmware: Codable {
    let build: String
    let type, series, hardware, version, update, updateInfo, sbl, venom, spider: Int
    init?(_ bytes: [UInt8]) {
        guard bytes.count == 64, bytes[0] == 0x20, let date = bytes.ascii(1, 11) else { return nil }
        build = [date, bytes.ascii(12, 8)].compactMap { $0 }.joined(separator: "  ")
        type = bytes.word(20)
        series = bytes.word(22)
        hardware = bytes.dword(24)
        version = bytes.dword(28)
        update = bytes.word(44)
        updateInfo = Int(bytes[46])
        sbl = bytes.dword(48)
        venom = bytes.dword(52)
        spider = bytes.dword(56)
    }
    var board: String? {
        switch (hardware >> 8) & 255 {
        case 3: "BDM-010"
        case 4: "BDM-020"
        case 5: "BDM-030"
        case 6: "BDM-040"
        case 7, 8: "BDM-050"
        case 9: "BDM-060R"
        case 0x11: "BDM-060M"
        case 0x13: "BDM-060X"
        default: nil
        }
    }
}

struct PowerSample: Codable {
    let millivolts: Int?
    let thermistor: Int?
    var estimatedCelsius: Double? {
        guard let raw = thermistor else { return nil }
        // Unofficial 10k NTC model. The actual component characteristics are unknown.
        return 1 / (1 / 298.15 + log(Double(raw) / Double(4096 - raw)) / 3950) - 273.15
    }
    init(millivolts: Int?, thermistor: Int?) {
        self.millivolts = millivolts.flatMap { (1...65534).contains($0) ? $0 : nil }
        self.thermistor = thermistor.flatMap { (1..<4096).contains($0) ? $0 : nil }
    }
}

/// Standard DualSense counters. Offsets exclude the leading status byte.
/// Erased fields are unavailable, distinct from a recorded zero.
struct Usage: Codable {
    let records, active, charging, haptics, leftTrigger, rightTrigger: Int?
    let charges, fullCharges, chargers, usb, bluetooth, timeouts, headsets, headphones: Int?
    let sdp, cdp, dcp, typeC15, typeC30, otherUSB: Int?
    let voltageErrors, temperatureErrors, powerErrors, startupErrors: Int?
    let challenges, successes, failures: Int?
    let leftTravel, rightTravel, leftRange, rightRange: [Int?]
    let touches: Int?
    let presses: [PadButton: Int]
    init?(_ block: [UInt8]) {
        guard block.count == 6 * 56, block[18...190].contains(where: { $0 != 255 }) else { return nil }
        let data = Array(block.dropFirst())
        func long(_ i: Int) -> Int? {
            let n = data.dword(i)
            return n == 0xffff_ffff ? nil : n
        }
        func short(_ i: Int) -> Int? {
            let n = data.word(i)
            return n == 0xffff ? nil : n
        }
        func byte(_ i: Int) -> Int? { data[i] == 255 ? nil : Int(data[i]) }
        records = long(17)
        active = long(21)
        charging = long(25)
        haptics = long(29)
        leftTrigger = long(33)
        rightTrigger = long(37)
        charges = short(41)
        sdp = short(43)
        cdp = short(45)
        dcp = short(47)
        typeC15 = short(49)
        typeC30 = short(51)
        otherUSB = short(53)
        chargers = short(55)
        voltageErrors = byte(57)
        temperatureErrors = byte(58)
        powerErrors = byte(59)
        fullCharges = short(60)
        headsets = short(62)
        headphones = short(64)
        usb = short(66)
        bluetooth = short(68)
        timeouts = short(70)
        startupErrors = short(72)
        challenges = long(74)
        successes = long(78)
        failures = long(82)
        leftTravel = [long(86), long(92)]
        rightTravel = [long(98), long(104)]
        leftRange = [short(90), short(96)]
        rightRange = [short(102), short(108)]
        let order: [PadButton?] = [
            .up, .down, .left, .right, .triangle, .cross, .square, .circle,
            .l1, .l2, .l3, .r1, .r2, .r3, nil, .touchpad, .options, .create, .ps, .mute,
        ]
        touches = long(166)
        var counters = [PadButton: Int]()
        for (i, key) in order.enumerated() {
            if let key { counters[key] = long(110 + 4 * i) }
        }
        presses = counters
    }
}

/// Session only. Full identifiers never enter the profile library.
struct ControllerDetails {
    var firmware: Firmware?
    var patch: Int?
    var serial, address, host, mcu, pcba, batteryCode, leftMotor, rightMotor, touchID: String?
    var touchVersion, touchBuild: String?
    var locked: Bool?
    var usage: Usage?
    static func masked(_ identifier: String, reveal: Bool) -> String {
        reveal ? identifier : "••••  " + (identifier.count > 4 ? String(identifier.suffix(4)) : "")
    }
}

extension Device {
    func powerSample() -> PowerSample {
        let adc = try? query(4, 3)
        let voltage = (try? query(2, 6))?.word(4) ?? adc?.word(4)
        return PowerSample(millivolts: voltage, thermistor: adc?.word(6))
    }

    /// Keep the entire transfer on the same serial feature queue. The controller
    /// advances on each successful read, and only the sixth page may be final.
    func readUsage() throws -> Usage? {
        try io.send([0x80, 0x70, 1])
        var block = [UInt8]()
        for _ in 0..<24 {
            let r = try io.get(0x81)
            guard r.count == 64, r.starts(with: [0x81, 0x70, 1]), r[3] == 3 || r[3] == 2 else {
                pause(10000)
                continue
            }
            block.append(contentsOf: r[4..<60])
            if r[3] == 2 { return Usage(block) }
            if block.count >= 6 * 56 { break }
        }
        return nil
    }

    func details() -> ControllerDetails {
        var info = ControllerDetails()
        if let fw = try? io.get(0x20) { info.firmware = Firmware(fw) }
        if let pairing = try? io.get(9), pairing.count >= 16, pairing.first == 9 {
            info.address = pairing.hex(1, 6, address: true)
            info.host = pairing.hex(10, 6, address: true)
        }
        if let lock = try? query(3, 3), lock[4] <= 1 { info.locked = lock[4] == 1 }
        func code(_ id: UInt8, _ length: Int) -> String? { (try? query(1, id))?.ascii(4, length) }
        info.serial = code(19, 17)
        info.mcu = (try? query(1, 9))?.hex(4, 9)
        info.pcba = code(17, 14).map { String($0.reversed()) }
        info.batteryCode = code(24, 23)
        info.leftMotor = code(26, 16)
        info.rightMotor = code(28, 16)
        var touch: [UInt8]?
        if let extra = try? io.get(0x22), extra.count >= 53, extra.first == 0x22 {
            if extra.hex(31, 4) != nil { info.patch = extra.dword(31) }
            info.touchID = extra.hex(45, 8)
            if extra.hex(35, 8) != nil { touch = Array(extra[35..<43]) }
        }
        if info.touchID == nil { info.touchID = (try? query(5, 2))?.hex(4, 8) }
        if touch == nil, let r = try? query(5, 4), r.hex(4, 8) != nil { touch = Array(r[4..<12]) }
        if let touch {
            info.touchVersion = touch.suffix(4).map(String.init).joined(separator: ".")
            info.touchBuild = touch.hex(0, 4)
        }
        if let fw = info.firmware, (0x0453..<0xffff).contains(fw.update), info.serial != nil,
            info.locked == true
        {
            info.usage = try? readUsage()
        }
        return info
    }
}
