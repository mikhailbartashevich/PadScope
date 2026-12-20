import SwiftUI

extension L {
    static var buttons: String { text("Buttons", "Кнопки") }
    static var info: String { text("Info", "Сведения") }
    static var buttonInstructions: String {
        text(
            "Press and release each button. Push both sticks down for L3 and R3. Click the touchpad.",
            "Нажмите и отпустите каждую кнопку. Для L3 и R3 нажмите на стики. Нажмите тачпад до щелчка.")
    }
    static var buttonSuccess: String {
        text(
            "All 19 buttons responded and released. No repair indicated by this test.",
            "Все 19 кнопок сработали и отпустились. По этому тесту ремонт не требуется.")
    }
}

struct ButtonsView: View {
    let test: ButtonTest
    let live: Live
    let finish: Finish
    let tint: Color
    let offline: Bool
    let reset: () -> Void
    let review: () -> Void

    private func names(_ mask: UInt32) -> String {
        PadButton.allCases.filter { $0.bit & mask != 0 }.map(\.name).joined(separator: ", ")
    }

    private var message: String {
        if test.complete { return L.buttonSuccess }
        if offline {
            if test.flagged != 0 {
                return L.text("Incomplete response", "Неполный отклик") + " · " + names(test.flagged)
            }
            return L.text(
                "Last recorded presses and releases. Reconnect to run a new test.",
                "Последние нажатия и отпускания. Для нового теста подключите геймпад.")
        }
        if test.repeated != 0 {
            let keys = names(test.repeated)
            return L.text(
                "\(keys) failed twice. Reconnect and verify in another app. If confirmed, have the contacts checked and replace a worn button.",
                "Дважды нет полного отклика у кнопок \(keys). Переподключите геймпад и проверьте в другой программе. Если сбой повторится, проверьте контакты. Изношенную кнопку стоит заменить."
            )
        }
        if test.flagged != 0 {
            let keys = names(test.flagged)
            return L.text(
                "Missing press or release for \(keys). Try these again, one at a time.",
                "Не зафиксировано нажатие или отпускание для \(keys). Проверьте их ещё раз по одной.")
        }
        if live.pressed != 0 {
            let keys = names(live.pressed)
            return L.text(
                "Release \(keys) to finish the check.", "Отпустите \(keys), чтобы завершить проверку.")
        }
        return L.buttonInstructions
    }

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 12) {
                HStack(spacing: 16) {
                    side([.l1, .l2, .l3])
                    ControllerArt(f: live, tint: tint, finish: finish)
                        .frame(maxWidth: .infinity).frame(height: 220)
                        .shadow(color: .black.opacity(0.35), radius: 11, y: 8)
                    side([.r1, .r2, .r3])
                }.padding(.horizontal, 12)
                HStack(spacing: 22) {
                    row([.up, .right, .down, .left])
                    row([.triangle, .circle, .cross, .square])
                }
                row([.create, .options, .ps, .touchpad, .mute])
            }.panel(16)

            VStack(alignment: .leading, spacing: 11) {
                HStack(spacing: 12) {
                    Text(L.text("Button test", "Тест кнопок")).font(.title3.bold())
                    Text("\(test.total) / \(PadButton.allCases.count)").monospacedDigit()
                        .font(.headline).foregroundStyle(test.complete ? mint : tint)
                    Spacer()
                    if !offline && !test.complete {
                        Button(
                            test.review
                                ? L.text("Try again", "Проверить ещё раз")
                                : test.flagged == 0
                                    ? L.text("I tried every button", "Я нажал все кнопки")
                                    : L.text("I tried again", "Проверил повторно"), action: review
                        )
                        .buttonStyle(PillButtonStyle(color: nil))
                    }
                    if !offline {
                        Button(action: reset) {
                            Label(L.text("Reset", "Сбросить"), systemImage: "arrow.counterclockwise")
                        }.buttonStyle(PillButtonStyle(color: nil))
                    }
                }
                ProgressView(value: Double(test.total), total: Double(PadButton.allCases.count))
                    .tint(test.complete ? mint : tint)
                HStack(alignment: .firstTextBaseline, spacing: 9) {
                    Image(
                        systemName: test.complete
                            ? "checkmark.circle.fill"
                            : test.flagged != 0 ? "exclamationmark.triangle.fill" : "hand.tap"
                    )
                    .foregroundStyle(test.complete ? mint : test.flagged != 0 ? .orange : tint)
                    Text(message).font(.system(size: 13, weight: .medium))
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 20) {
                    Label(L.text("Untested", "Не проверена"), systemImage: "circle")
                    Label(L.text("Pressed", "Нажата"), systemImage: "circle.fill").foregroundStyle(tint)
                    Label(L.text("Verified", "Проверена"), systemImage: "checkmark.circle.fill")
                        .foregroundStyle(mint)
                    Spacer()
                    Text(
                        L.text("Touches", "Касания")
                            + "  \([live.firstTouch, live.secondTouch].compactMap { $0 }.count) / 2")
                }.font(.callout.weight(.medium)).foregroundStyle(.white.opacity(0.8))
            }.panel(16)
        }
    }

    private func row(_ keys: [PadButton]) -> some View {
        HStack(spacing: 8) { ForEach(keys, id: \.self) { key in tile(key) } }
    }
    private func side(_ keys: [PadButton]) -> some View {
        VStack(spacing: 10) { ForEach(keys, id: \.self) { key in tile(key) } }.frame(width: 116)
    }
    private func tile(_ key: PadButton) -> some View {
        let held = live.isDown(key)
        let count = test.counts[key.rawValue]
        let flagged = test.flagged & key.bit != 0
        let color: Color = held ? tint : flagged ? .orange : count > 0 ? mint : .white
        let icon =
            held
            ? "circle.fill"
            : flagged ? "exclamationmark.circle.fill" : count > 0 ? "checkmark.circle.fill" : "circle"
        let status =
            held
            ? L.text("Pressed", "Нажата")
            : flagged
                ? L.text("Retry", "Повторите")
                : count > 0 ? L.text("Verified", "Проверена") : L.text("Untested", "Не проверена")
        return HStack(spacing: 6) {
            if let symbol = key.symbol {
                Image(systemName: symbol).font(.system(size: 16, weight: .semibold))
            } else {
                Text(key.name).font(.system(size: 14, weight: .bold)).lineLimit(1).minimumScaleFactor(0.85)
            }
            if key == .l2 || key == .r2 {
                Text("\(Int(((key == .l2 ? live.l : live.r) * 100).rounded()))%")
                    .font(.caption.monospacedDigit())
            }
            Image(systemName: icon).foregroundStyle(
                held ? ink : color.opacity(count == 0 && !flagged ? 0.6 : 1))
        }
        .frame(maxWidth: .infinity).frame(height: 43)
        .foregroundStyle(held ? ink : .white)
        .background(
            color.opacity(held ? 1 : count == 0 && !flagged ? 0.065 : 0.14), in: .rect(cornerRadius: 13)
        )
        .overlay(RoundedRectangle(cornerRadius: 13).stroke(color.opacity(count > 0 || flagged ? 0.5 : 0.13)))
        .accessibilityElement(children: .ignore).accessibilityLabel(key.name)
        .accessibilityValue(status + " · \(count)")
        .help(key.name + " · " + status + " · " + L.text("Presses", "Нажатий") + " \(count)")
    }
}
