import SwiftUI

struct BatteryBadge: View {
    let power: Battery
    var compact = false

    private var color: Color {
        switch power.state {
        case .full, .charging: mint
        case .discharging: (power.percent ?? 100) <= 15 ? .orange : .white
        case .unknown: .white.opacity(0.8)
        default: .orange
        }
    }

    var body: some View {
        let level = ((power.percent ?? 0) + 12) / 25 * 25
        HStack(spacing: compact ? 3 : 7) {
            Image(systemName: power.state == .charging ? "battery.100.bolt" : "battery.\(level)")
                .font(.system(size: compact ? 11 : 17, weight: .semibold)).foregroundStyle(color)
            Text(power.label).fontWeight(.semibold).monospacedDigit()
            if !compact { Text(power.state.title).foregroundStyle(color) }
        }.lineLimit(1).fixedSize()
            .accessibilityElement(children: .combine)
            .accessibilityLabel(power.state.title + " " + power.label)
    }
}

private func number(_ n: Int?) -> String {
    n?.formatted(.number.locale(Language.current.locale)) ?? "—"
}
private func duration(_ seconds: Int?) -> String {
    guard let seconds else { return "—" }
    return "\(number(seconds / 3600))" + L.text("h ", " ч ") + "\(seconds % 3600 / 60)" + L.text("m", " мин")
}
private func hexString(_ value: Int?, digits: Int = 8) -> String {
    guard let value else { return "—" }
    return String(format: "0x%0*X", Int32(digits), UInt32(clamping: value))
}

private typealias InfoRow = (String, String)
private struct InfoCard: View {
    let title: String
    let icon: String
    let rows: [InfoRow]
    init(_ title: String, _ icon: String, _ rows: [InfoRow]) {
        self.title = title
        self.icon = icon
        self.rows = rows
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: icon).font(.system(size: 16, weight: .semibold))
            Divider()
            ForEach(rows.indices, id: \.self) { i in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(rows[i].0).foregroundStyle(.white.opacity(0.8))
                    Spacer(minLength: 0)
                    Text(rows[i].1).fontWeight(.medium).monospacedDigit()
                        .multilineTextAlignment(.trailing).textSelection(.enabled)
                }.font(.system(size: 13)).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }.panel(16)
    }
}

struct InfoView: View {
    let data: ControllerReading
    let session: Session?
    private var live: Live { data.live }
    let tint: Color
    let finish: Finish?
    let refresh: () -> Void
    @ViewState private var reveal = false
    private var details: DeviceFacts { data.details ?? DeviceFacts(ControllerDetails()) }
    private var fw: Firmware? { details.firmware }
    private var usage: Usage? { details.usage }

    var body: some View {
        VStack(spacing: 14) {
            overview
            if session == nil, let date = data.detailsDate {
                Label(
                    L.text("Firmware and counters", "Прошивка и счётчики") + "  ·  " + L.recorded(date),
                    systemImage: "clock"
                )
                .font(.callout).foregroundStyle(.white.opacity(0.82))
            }
            HStack(alignment: .top, spacing: 14) {
                hardware
                battery
            }.fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .top, spacing: 14) {
                firmware
                sensors
            }.fixedSize(horizontal: false, vertical: true)
            if let calibration = data.calibration { CalibrationValues(calibration: calibration) }
            if let current = session?.details {
                identifiers(current)
            } else if session == nil {
                Text(
                    L.text(
                        "Full identifiers are available only while connected.",
                        "Полные номера доступны только при подключении.")
                ).foregroundStyle(.white.opacity(0.82))
            }
            if let usage {
                counters(usage)
            } else if session?.readingDetails != true {
                Text(
                    L.text(
                        "This controller did not return usage counters.",
                        "Геймпад не передал счётчики использования.")
                ).foregroundStyle(.white.opacity(0.8))
            }
        }
    }

    private func highlight(_ title: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.callout.weight(.medium)).foregroundStyle(.white.opacity(0.82))
            Text(value).font(.system(size: 24, weight: .bold, design: .rounded)).foregroundStyle(color)
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    private var overview: some View {
        HStack(spacing: 15) {
            highlight(L.text("Battery", "Заряд"), live.power.label, mint)
            highlight(L.text("Active time", "Время работы"), duration(usage?.active), tint)
            highlight(L.text("Full charges", "Полных зарядок"), number(usage?.fullCharges), .white)
            if let session {
                Button(action: refresh) {
                    Label(L.text("Refresh", "Обновить"), systemImage: "arrow.clockwise")
                }.buttonStyle(PillButtonStyle(color: nil)).disabled(session.readingDetails)
            }
        }.panel()
    }
    private var hardware: some View {
        InfoCard(
            L.text("Controller", "Геймпад"), "gamecontroller",
            [
                (L.text("Model", "Модель"), "Sony DualSense"),
                (L.text("Board", "Плата"), fw?.board ?? "—"),
                (L.detectedFinish, finish?.name ?? "—"),
                (L.text("Connection", "Подключение"), data.rate > 0 ? L.frequency(data.rate) : "USB"),
                ("USB VID / PID", "054C / 0CE6"),
                (
                    L.text("Write protection", "Защита записи"),
                    details.locked.map {
                        $0 ? L.text("On", "Включена") : L.text("Off", "Выключена")
                    } ?? "—"
                ),
            ])
    }
    private var battery: some View {
        let sample = data.powerSample
        let voltage = sample?.millivolts.map { "\($0)" + L.text(" mV", " мВ") }
        let temperature = sample?.estimatedCelsius.map { "≈\(Int($0.rounded())) °C" }
        return InfoCard(
            L.text("Battery", "Аккумулятор"), "battery.75",
            [
                (L.text("Status", "Состояние"), live.power.state.title),
                (L.text("Voltage", "Напряжение"), voltage ?? "—"),
                (L.text("Estimated temperature", "Оценка температуры"), temperature ?? "—"),
                (L.text("Thermistor ADC", "АЦП термистора"), number(sample?.thermistor)),
                (L.text("Charge events", "Сеансы зарядки"), number(usage?.charges)),
                (L.text("Charging time", "Время зарядки"), duration(usage?.charging)),
            ])
    }
    private var firmware: some View {
        InfoCard(
            L.text("Firmware", "Прошивка"), "cpu",
            [
                (L.text("Build", "Сборка"), fw?.build ?? data.firmwareDate ?? "—"),
                (L.text("Update", "Обновление"), hexString(fw?.update, digits: 4)),
                (L.text("Update flags", "Флаги обновления"), hexString(fw?.updateInfo, digits: 2)),
                (L.text("Version", "Версия"), hexString(fw?.version)),
                (L.text("Hardware", "Оборудование"), hexString(fw?.hardware)),
                (
                    L.text("Type / series", "Тип / серия"),
                    hexString(fw?.type, digits: 4) + " / " + hexString(fw?.series, digits: 4)
                ),
                ("SBL", hexString(fw?.sbl)),
                ("Venom", hexString(fw?.venom)),
                ("Spider", hexString(fw?.spider)),
                (L.text("Bluetooth patch", "Патч Bluetooth"), hexString(details.patch)),
            ])
    }
    private var sensors: some View {
        func axes(_ v: SIMD3<Int16>) -> String { "\(v.x)   \(v.y)   \(v.z)" }
        func touch(_ p: TouchPoint?) -> String { p.map { "X \($0.x)   Y \($0.y)" } ?? "—" }
        func flag(_ bit: UInt8) -> String {
            live.audio & bit != 0 ? L.text("Yes", "Да") : L.text("No", "Нет")
        }
        return InfoCard(
            L.text("Sensors & audio", "Датчики и звук"), "waveform",
            [
                (L.text("Gyro · raw XYZ", "Гироскоп · XYZ"), axes(live.gyro)),
                (L.text("Accel · raw XYZ", "Акселерометр · XYZ"), axes(live.acceleration)),
                (L.text("Touch 1", "Касание 1"), touch(live.firstTouch)),
                (L.text("Touch 2", "Касание 2"), touch(live.secondTouch)),
                (L.text("Touchpad firmware", "Прошивка тачпада"), details.touchVersion ?? "—"),
                (L.text("Touchpad build", "Сборка тачпада"), details.touchBuild ?? "—"),
                (L.text("Headphones detected", "Наушники подключены"), flag(1)),
                (L.text("External mic detected", "Внешний микрофон"), flag(2)),
                (L.text("Mic mute flag", "Флаг отключения микрофона"), flag(4)),
                (
                    L.text("Trigger input L2 / R2", "Сигнал L2 / R2"),
                    "\(Int((live.l * 255).rounded())) / \(Int((live.r * 255).rounded()))"
                ),
            ])
    }
    private func identifiers(_ details: ControllerDetails) -> some View {
        func value(_ id: String?) -> String {
            id.map { ControllerDetails.masked($0, reveal: reveal) } ?? "—"
        }
        return VStack(spacing: 10) {
            HStack {
                Text(L.text("Identifiers stay on this Mac.", "Идентификаторы остаются на этом Mac."))
                    .foregroundStyle(.white.opacity(0.8))
                Spacer()
                Button {
                    reveal.toggle()
                } label: {
                    Label(
                        reveal
                            ? L.text("Hide IDs", "Скрыть номера") : L.text("Reveal IDs", "Показать номера"),
                        systemImage: reveal ? "eye.slash" : "eye")
                }.buttonStyle(PillButtonStyle(color: nil))
            }
            InfoCard(
                L.text("Identifiers", "Идентификаторы"), "number",
                [
                    (L.text("Serial number", "Серийный номер"), value(details.serial)),
                    (L.text("Bluetooth address", "Адрес Bluetooth"), value(details.address)),
                    (L.text("Paired host", "Сопряжённое устройство"), value(details.host)),
                    ("MCU ID", value(details.mcu)), ("PCBA ID", value(details.pcba)),
                    (L.text("Battery barcode", "Штрихкод аккумулятора"), value(details.batteryCode)),
                    (L.text("Left motor", "Левый вибромотор"), value(details.leftMotor)),
                    (L.text("Right motor", "Правый вибромотор"), value(details.rightMotor)),
                    (L.text("Touchpad ID", "ID тачпада"), value(details.touchID)),
                ])
        }
    }
    private func counters(_ u: Usage) -> some View {
        func pair(_ values: [Int?]) -> String { values.map(number).joined(separator: " / ") }
        let keys =
            PadButton.allCases.map { ($0.name, number(u.presses[$0])) }
            + [(L.text("Touches", "Касания"), number(u.touches))]
        let presses = L.text("Button presses", "Нажатия кнопок")
        return VStack(spacing: 14) {
            Text(
                L.text(
                    "Counters come from the firmware. They can be incomplete and do not measure wear.",
                    "Счётчики прошивки могут быть неполными. По ним нельзя определить износ.")
            )
            .foregroundStyle(.white.opacity(0.82)).frame(maxWidth: .infinity, alignment: .leading)
            HStack(alignment: .top, spacing: 14) {
                InfoCard(
                    L.text("Usage", "Использование"), "clock",
                    [
                        (L.text("Haptics", "Вибрация"), duration(u.haptics)),
                        (L.text("Adaptive L2", "Адаптивный L2"), duration(u.leftTrigger)),
                        (L.text("Adaptive R2", "Адаптивный R2"), duration(u.rightTrigger)),
                        (L.text("Left trips X / Y", "Левый · циклы X / Y"), pair(u.leftTravel)),
                        (L.text("Right trips X / Y", "Правый · циклы X / Y"), pair(u.rightTravel)),
                        (L.text("Left range X / Y", "Левый · ход X / Y"), pair(u.leftRange)),
                        (L.text("Right range X / Y", "Правый · ход X / Y"), pair(u.rightRange)),
                        (L.text("Records", "Записей"), number(u.records)),
                    ])
                InfoCard(
                    L.text("Connections", "Подключения"), "cable.connector",
                    [
                        ("USB / Bluetooth", pair([u.usb, u.bluetooth])),
                        (L.text("Chargers", "Зарядные устройства"), number(u.chargers)),
                        (L.text("Headsets", "Гарнитуры"), number(u.headsets)),
                        (L.text("Headphones", "Наушники"), number(u.headphones)),
                        ("USB SDP / CDP", pair([u.sdp, u.cdp])),
                        ("USB DCP", number(u.dcp)),
                        ("USB-C 1.5 A / 3 A", pair([u.typeC15, u.typeC30])),
                        (L.text("Other USB", "Прочие USB"), number(u.otherUSB)),
                    ])
            }.fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .top, spacing: 14) {
                InfoCard(presses, "gamecontroller", Array(keys.prefix(10)))
                InfoCard(presses, "gamecontroller", Array(keys.suffix(10)))
            }.fixedSize(horizontal: false, vertical: true)
            InfoCard(
                L.text("Diagnostic counters", "Диагностические счётчики"), "stethoscope",
                [
                    (
                        L.text(
                            "Voltage / temperature / power errors",
                            "Ошибки напряжения / температуры / питания"),
                        pair([u.voltageErrors, u.temperatureErrors, u.powerErrors])
                    ),
                    (L.text("Bluetooth timeouts", "Тайм-ауты Bluetooth"), number(u.timeouts)),
                    (
                        L.text("Processor startup errors", "Ошибки запуска процессора"),
                        number(u.startupErrors)
                    ),
                    (
                        L.text(
                            "Authentication attempts / successes / failures",
                            "Аутентификация · попытки / успехи / сбои"),
                        pair([u.challenges, u.successes, u.failures])
                    ),
                ])
        }
    }
}

struct CalibrationValues: View {
    let calibration: Calibration
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(L.text("Stick calibration", "Калибровка стиков"), systemImage: "scope").font(.headline)
            Grid(horizontalSpacing: 12, verticalSpacing: 7) {
                GridRow {
                    Text(L.text("Axis", "Ось")).gridColumnAlignment(.leading)
                    ForEach(["LX", "LY", "RX", "RY"], id: \.self) { key in
                        Text(key).frame(maxWidth: .infinity)
                    }
                }.foregroundStyle(.white.opacity(0.8))
                ForEach([0, 2, 1], id: \.self) { row in
                    GridRow {
                        Text(
                            [
                                L.text("Minimum", "Минимум"), L.text("Maximum", "Максимум"),
                                L.text("Center", "Центр"),
                            ][row])
                        ForEach(0..<4) { i in Text(String(calibration.values[4 * row + i])).monospacedDigit()
                        }
                    }
                }
            }
        }.panel(16)
    }
}
