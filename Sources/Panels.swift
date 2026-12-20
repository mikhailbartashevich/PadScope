import SwiftUI

extension CenterAdvice {
    var title: String {
        switch self {
        case .normal: L.text("Within limit", "В норме")
        case .retest: L.text("Retest", "Повторить")
        case .calibrate: L.text("Recalibrate", "Калибровка")
        case .inspect: L.text("Check hardware", "Осмотр")
        case .unstable: L.text("Unstable", "Нестабильно")
        }
    }
    var guidance: String {
        switch self {
        case .normal:
            L.text(
                "The peak stayed within your threshold. No center adjustment needed.",
                "Пик в пределах порога профиля. Калибровка центра не нужна.")
        case .retest:
            L.text(
                "Peak above the limit. Move past halfway, release from another direction and retest hands off.",
                "Пик выше порога. Отклоните стик больше чем наполовину в другую сторону, отпустите и повторите тест без касаний."
            )
        case .calibrate:
            L.text(
                "Two returns show a steady offset in the same direction. Try center calibration, then retest before saving.",
                "После двух отпусканий стик смещён в одну сторону. Откалибруйте центр и повторите тест перед сохранением."
            )
        case .inspect:
            L.text(
                "Offset persisted after calibration or is too large for the guide. If this also affects play, ask a technician to check the stick for wear before replacing it.",
                "Смещение осталось после калибровки или слишком велико для неё. Если это мешает в игре, проверьте стик в сервисе. При подтверждённом износе стоит заменить модуль."
            )
        case .unstable:
            L.text(
                "Two inconsistent returns. Repeat without touching the stick. If it keeps jumping, have the mechanism checked.",
                "При двух замерах отклонение нестабильно. Повторите без касаний. Если скачки останутся, проверьте механизм в сервисе."
            )
        }
    }
}

extension MainView {
    func diagnostics(_ s: ControllerReading, _ f: Live) -> some View {
        let zone = s.threshold
        let test = store.offline ? s.lastTest : store.drift
        let finished = test?.complete == true
        let left = finished ? s.leftHistory.advice(threshold: zone, calibrated: s.calibratedHere) : nil
        let right = finished ? s.rightHistory.advice(threshold: zone, calibrated: s.calibratedHere) : nil
        return VStack(spacing: 14) {
            HStack(spacing: 14) {
                trigger("L2", f.l, s.left)
                Group {
                    if store.offline {
                        OfflineControllerArt(finish: store.profile?.finish)
                    } else {
                        ControllerArt(f: f, tint: tint, finish: store.profile?.finish ?? .white)
                            .shadow(color: .black.opacity(0.35), radius: 12, y: 9)
                    }
                }.frame(maxWidth: .infinity).frame(height: 218)
                trigger("R2", f.r, s.right)
            }.padding(.horizontal, 16).panel(14)
            HStack(spacing: 14) {
                meter(L.leftStick, f.a, s.left, tint, zone, left)
                meter(L.rightStick, f.b, s.right, palette[1], zone, right)
            }
            HStack(spacing: 12) {
                if let test {
                    if test.complete {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L.peak(test.count)).font(.callout).foregroundStyle(Color.white.opacity(0.76))
                            Text(L.peaks(pct(test.peakA), pct(test.peakB))).font(.headline)
                        }
                    } else {
                        VStack(alignment: .leading) {
                            Text(L.releaseFive).font(.headline)
                            ProgressView(value: test.progress).frame(maxWidth: 290)
                            if max(f.a.radius, f.b.radius) > 0.4 {
                                Text(
                                    L.text(
                                        "Over 40%. If released, check for a stuck stick.",
                                        "Отклонение выше 40%. Если стики отпущены, проверьте, не заедают ли они."
                                    )
                                )
                                .font(.callout).foregroundStyle(.orange)
                            }
                        }
                    }
                } else if store.offline {
                    Text(
                        L.text(
                            "No completed drift test in this snapshot.",
                            "В этом снимке нет завершённого теста дрейфа."))
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L.text("Center and travel", "Центр и ход")).font(.headline)
                        Text(
                            L.text(
                                "Release both sticks and run the drift test for advice.",
                                "Отпустите оба стика и запустите тест дрейфа для оценки.")
                        )
                        .foregroundStyle(Color.white.opacity(0.82)).font(.callout)
                    }
                }
                Spacer(minLength: 0)
                if !store.offline {
                    Button {
                        store.resetSweep()
                    } label: {
                        Image(systemName: "arrow.counterclockwise").frame(width: 22, height: 23)
                    }.buttonStyle(PillButtonStyle(color: nil)).help(L.resetTests)
                    Button {
                        store.drift = store.drift?.complete == false ? s.lastTest : DriftTest()
                    } label: {
                        Label(store.drift?.complete == false ? L.stop : L.driftTest, systemImage: "timer")
                            .padding(.horizontal, 5)
                    }.prominentGlass(tint)
                }
            }.padding(.horizontal, 4).panel(15)
            if let left, let right {
                VStack(alignment: .leading, spacing: 10) {
                    if left == right {
                        recommendation(L.text("Both sticks", "Оба стика"), left)
                    } else {
                        recommendation(L.leftStick, left)
                        recommendation(L.rightStick, right)
                    }
                    if (left == .calibrate || right == .calibrate) && store.canEdit {
                        Button(L.calibrateCenter) { store.section = .calibrate }.buttonStyle(
                            PillButtonStyle(color: nil))
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).panel(15)
            }
            let rangeOK =
                s.left.coverage == 100 && s.right.coverage == 100 && s.left.triggerReleased
                && s.right.triggerReleased
            Label(
                rangeOK
                    ? L.text(
                        "Full stick travel and trigger release recorded.",
                        "Полный ход стиков и возврат курков подтверждены.")
                    : store.offline
                        ? L.text("Full travel was not recorded.", "Полный ход не зафиксирован.")
                        : L.rangeInstructions + " "
                            + L.text(
                                "Gaps show unverified directions. Repeat slowly before judging the range.",
                                "Разрывы на круге показывают непроверенные направления. Медленно повторите полный оборот."
                            ),
                systemImage: rangeOK ? "checkmark.circle.fill" : "info.circle"
            )
            .font(.callout).foregroundStyle(rangeOK ? mint : .white.opacity(0.82))
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 8)
        }
    }
    private func recommendation(_ name: String, _ advice: CenterAdvice) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            Image(systemName: advice == .normal ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .foregroundStyle(advice == .normal ? mint : .orange)
            Text(name).font(.headline).fixedSize()
            Text(advice.guidance).fixedSize(horizontal: false, vertical: true)
        }
    }
    func trigger(_ name: String, _ value: Double, _ sweep: Sweep) -> some View {
        VStack(spacing: 9) {
            Text(name).font(.headline).foregroundStyle(Color.white.opacity(0.76))
            ZStack(alignment: .bottom) {
                Capsule().fill(.white.opacity(0.1))
                Capsule().fill(tint.gradient).frame(height: max(2, 88 * value))
            }.frame(width: 13, height: 88)
            Text("\(Int((100*value).rounded()))%").font(
                .system(size: 20, weight: .semibold, design: .rounded)
            ).monospacedDigit()
            Text(
                sweep.triggerReleased
                    ? L.text("Full travel ✓", "Полный ход ✓")
                    : L.maximum(Int((100 * sweep.trigger).rounded()))
            ).font(.caption).foregroundStyle(
                sweep.triggerReleased ? mint : Color.white.opacity(0.76)
            ).monospacedDigit()
        }.frame(width: 96)
    }
    func meter(
        _ name: String, _ stick: Stick, _ sweep: Sweep, _ color: Color, _ zone: Double,
        _ advice: CenterAdvice?
    ) -> some View {
        HStack(spacing: 13) {
            Scope(stick: stick, sweep: sweep, tint: color, zone: zone).frame(minWidth: 125, maxWidth: 176)
                .frame(height: 158)
            VStack(alignment: .leading, spacing: 7) {
                Text(name).font(.headline)
                Text(pct(stick.radius)).font(.system(size: 31, weight: .semibold, design: .rounded))
                    .monospacedDigit().foregroundStyle(color)
                Text(pair(stick)).font(.system(size: 11, design: .monospaced)).foregroundStyle(
                    Color.white.opacity(0.76)
                ).lineLimit(1).minimumScaleFactor(0.8)
                Divider().padding(.vertical, 2)
                Text(L.coverage(sweep.coverage)).font(.callout.weight(.medium)).monospacedDigit()
                    .foregroundStyle(sweep.coverage == 100 ? mint : Color.white)
                Text(zone == 0 ? L.text("8-bit minimum", "Минимум 8 бит") : L.threshold(Int(zone))).font(
                    .caption
                ).foregroundStyle(Color.white.opacity(0.82))
                if let advice {
                    Label(
                        advice.title,
                        systemImage: advice == .normal
                            ? "checkmark.circle.fill" : "exclamationmark.circle.fill"
                    )
                    .font(.callout.bold()).foregroundStyle(advice == .normal ? mint : .orange)
                } else {
                    Text(
                        stick.radius <= max(zone / 100, Stick.minimumRadius)
                            ? L.text("Inside threshold", "В пределах порога")
                            : L.text("Outside threshold", "За порогом")
                    )
                    .font(.callout.weight(.medium)).foregroundStyle(.white.opacity(0.84))
                }
            }.frame(minWidth: 125, maxWidth: .infinity, alignment: .leading)
        }.panel(14)
    }
    func calibration(_ s: Session, _ f: Live) -> some View {
        let g = store.guide
        let z = store.profile?.deadZone ?? 5
        return VStack(spacing: 16) {
            VStack(spacing: 17) {
                HStack(spacing: 11) {
                    ForEach(0..<4) { i in
                        let step = g?.step ?? -1
                        Image(systemName: i < step ? "checkmark" : Guide.arrows[i])
                            .font(.system(size: 18, weight: .bold)).frame(width: 44, height: 44)
                            .foregroundStyle(i == step ? ink : i < step ? mint : .white.opacity(0.65))
                            .background(i == step ? tint : .white.opacity(0.08), in: Circle())
                    }
                }
                if let g {
                    Text(L.step(g.step + 1)).smallTitle()
                    Text(g.armed ? L.release : L.both + Guide.captions[g.step]).font(.title2.bold())
                    ProgressView(value: g.progress).frame(width: 250)
                } else {
                    Text(L.calibrateCenter).font(.title2.bold())
                    Text(L.instructions).multilineTextAlignment(.center).foregroundStyle(
                        Color.white.opacity(0.76)
                    ).fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 60) {
                    ForEach(0..<2) { i in
                        let a = i == 0 ? f.a : f.b
                        VStack(spacing: 5) {
                            Scope(
                                stick: a, sweep: Sweep(), tint: tint, zone: z,
                                guided: g?.armed == false ? g?.step : nil
                            ).frame(width: 164, height: 164)
                            Text((i == 0 ? L.left : L.right) + pct(a.radius)).font(
                                .headline.monospacedDigit())
                        }
                    }
                }
                if g == nil {
                    Button {
                        ask(.start)
                    } label: {
                        Label(L.startCalibration, systemImage: "scope").padding(.horizontal, 6)
                    }.prominentGlass(tint).disabled(!store.canEdit)
                } else {
                    Button(L.abort) { ask(.cancel) }.buttonStyle(PillButtonStyle(color: nil)).disabled(
                        store.busy != nil)
                }
            }.padding(.vertical, 5).panel()
            if s.temporary && g == nil {
                HStack {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(L.tempCalibration).font(.headline)
                        Text(L.untilRestart).font(.callout).foregroundStyle(Color.white.opacity(0.76))
                    }
                    Spacer()
                    Button(L.discard) { ask(.discard) }.buttonStyle(PillButtonStyle(color: nil))
                    Button(L.saveDevice) { store.requestWrite() }.prominentGlass(tint)
                }.disabled(!store.canEdit).panel()
            } else if g == nil {
                HStack {
                    Label(L.firmware(s.identity?.firmware ?? "—"), systemImage: "cpu")
                    Spacer()
                    if s.calibration != nil {
                        Label(L.protected, systemImage: "lock.fill").foregroundStyle(mint)
                    }
                }.foregroundStyle(Color.white.opacity(0.76)).padding(.horizontal, 12)
            }
        }
    }
    func offlineCalibration(_ data: ControllerReading) -> some View {
        VStack(spacing: 16) {
            HStack(spacing: 14) {
                meter(L.leftStick, data.live.a, data.left, tint, data.threshold, nil)
                meter(L.rightStick, data.live.b, data.right, palette[1], data.threshold, nil)
            }
            if let c = data.calibration { CalibrationValues(calibration: c) }
            HStack {
                if data.temporary {
                    Label(L.tempCalibration, systemImage: "clock").foregroundStyle(.orange)
                }
                Text(
                    L.text(
                        "Connect this controller to calibrate or write settings.",
                        "Для калибровки или записи настроек подключите этот геймпад."))
                Spacer()
                Button(L.openProfiles) { store.section = .profiles }.buttonStyle(PillButtonStyle(color: nil))
            }.panel()
        }
    }

    func profiles(_ p: Profile) -> some View {
        VStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 15) {
                HStack {
                    Text(L.driftThreshold).font(.headline)
                    Spacer()
                    Text("\(Int(p.deadZone))%").font(.title3.bold()).foregroundStyle(tint)
                }
                Slider(
                    value: Binding(
                        get: { p.deadZone }, set: { value in store.update { $0.deadZone = value } }),
                    in: 0...20, step: 1)
                if store.offline, let data = store.displayed {
                    Text(
                        L.text("Threshold at capture", "Порог на момент снимка") + " · "
                            + String(Int(data.threshold)) + "%")
                }
                Text(L.thresholdExplanation).font(.callout).foregroundStyle(Color.white.opacity(0.76))
            }.panel()
            HStack {
                Text(L.localProfiles).font(.title3.bold())
                Spacer()
                Button {
                    saveKey = store.selected
                    saveCalibration = store.session?.calibration
                    title = L.profileNumber(p.snapshots.count + 1)
                    saving = true
                } label: {
                    Label(L.saveCurrent, systemImage: "plus")
                }.prominentGlass(tint).disabled(!store.canEdit)
            }
            ForEach(p.snapshots) { snap in
                let current = store.displayed?.calibration == snap.calibration
                HStack(spacing: 15) {
                    Image(systemName: current ? "checkmark.circle.fill" : "square.stack.3d.up").font(.title2)
                        .foregroundStyle(current ? mint : tint)
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(snap.displayName).font(.headline).lineLimit(1)
                            if current {
                                Text(store.offline ? L.text("At capture", "На момент снимка") : L.active)
                                    .foregroundStyle(mint).font(.caption)
                            }
                        }
                        Text(
                            snap.date.formatted(
                                .dateTime.day().month().year().hour().minute().locale(Language.current.locale)
                            )
                        ).font(.caption).foregroundStyle(Color.white.opacity(0.76))
                        Text(snap.calibration.center).font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(Color.white.opacity(0.76)).help(L.centers)
                    }
                    Spacer()
                    if !current {
                        Button(L.apply) { ask(.restore, snap) }.buttonStyle(PillButtonStyle(color: nil))
                            .disabled(!store.canEdit)
                    }
                    Button {
                        ask(.remove, snap)
                    } label: {
                        Image(systemName: "trash")
                    }.buttonStyle(.borderless).foregroundStyle(Color.white.opacity(0.76)).disabled(
                        p.snapshots.count <= 1 || store.frozen
                    ).help(L.deleteLocal)
                }.panel()
            }
            if p.snapshots.isEmpty { Text(L.firstSnapshot).foregroundStyle(Color.white.opacity(0.76)) }
            Button(L.showFile) { NSWorkspace.shared.activateFileViewerSelecting([store.library.file]) }
                .buttonStyle(.link)
        }
    }
}

struct Editor: View {
    @ObservedObject var store: Store
    let p: Profile
    @Environment(\.dismiss) var dismiss
    @ViewState private var name = ""
    @ViewState private var color = 0
    @ViewState private var override: Finish?
    private var display: Finish? { override ?? p.factoryFinish }
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(L.controller(p.suffix)).font(.title2.bold())
            TextField(L.name, text: $name).textFieldStyle(.roundedBorder)
            ControllerArt(f: Live(), tint: palette[color], finish: display ?? .white)
                .frame(height: 146).frame(maxWidth: .infinity)
                .shadow(color: .black.opacity(0.28), radius: 8, y: 5)
            VStack(alignment: .leading, spacing: 6) {
                Picker(L.finish, selection: $override) {
                    Text(L.automatic + " · " + (p.factoryFinish?.name ?? L.unknownFinish)).tag(nil as Finish?)
                    Divider()
                    ForEach(Finish.allCases.filter { !$0.isEdition }) { finish in
                        Text(finish.name).tag(Optional(finish))
                    }
                    Section(L.editions) {
                        ForEach(Finish.allCases.filter { $0.isEdition }) { finish in
                            Text(finish.name).tag(Optional(finish))
                        }
                    }
                }
                if display?.isEdition == true {
                    Text(L.editionNote).font(.caption).foregroundStyle(.secondary)
                }
            }
            Text(L.accent).font(.headline)
            HStack(spacing: 17) {
                ForEach(0..<palette.count, id: \.self) { i in
                    Button {
                        color = i
                    } label: {
                        Circle().fill(palette[i]).frame(width: 32, height: 32).overlay {
                            if i == color { Image(systemName: "checkmark").bold().foregroundStyle(ink) }
                        }
                    }.buttonStyle(.plain)
                }
            }
            HStack {
                Spacer()
                Button(L.cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(L.save) {
                    guard store.selected == p.id else {
                        dismiss()
                        return
                    }
                    if store.update({
                        $0.name = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(28))
                        $0.color = color
                        $0.customFinish = override
                    }) {
                        dismiss()
                    }
                }.prominentGlass(palette[color]).keyboardShortcut(.defaultAction).disabled(
                    name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }.frame(width: 350).padding(26).onAppear {
            name = p.name
            color = p.color
            override = p.customFinish
        }
    }
}

struct HelpView: View {
    @Environment(\.dismiss) var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 19) {
            Text("PadScope").font(.title.bold())
            Text(L.helpConnect)
            Text(L.check).font(.headline)
            Text(L.helpCheck)
            Text(L.buttons + " · " + L.info).font(.headline)
            Text(
                L.buttonInstructions + " "
                    + L.text(
                        "Click the battery to view device details. The percentage is approximate.",
                        "Нажмите на батарею для просмотра сведений. Уровень заряда приблизительный."))
            Text(L.calibrate).font(.headline)
            Text(L.helpCalibrate)
            Text(L.profiles).font(.headline)
            Text(L.helpProfiles)
            HStack {
                Spacer()
                Button(L.gotIt) { dismiss() }.prominentGlass(palette[0]).keyboardShortcut(.defaultAction)
            }
        }.lineSpacing(2).fixedSize(horizontal: false, vertical: true).frame(width: 465).padding(28)
    }
}

struct PillButtonStyle: ButtonStyle {
    let color: Color?
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .bold))
            .foregroundStyle(color == nil ? Color.white : Color.black)
            .padding(.horizontal, 13).frame(minHeight: 33)
            .background {
                if let color {
                    Capsule().fill(color)
                } else {
                    Capsule().fill(.white.opacity(0.12)).glassEffect(.regular.interactive(), in: Capsule())
                }
            }
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(isEnabled ? 1 : 0.72)
            .contentShape(Capsule())
    }
}
extension View {
    func prominentGlass(_ tint: Color) -> some View {
        buttonStyle(PillButtonStyle(color: tint))
    }
}
