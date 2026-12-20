import SwiftUI

extension View {
    func panel(_ padding: CGFloat = 18) -> some View {
        self.padding(padding).frame(maxWidth: .infinity)
            .background(
                LinearGradient(
                    colors: [.white.opacity(0.078), .white.opacity(0.027)], startPoint: .topLeading,
                    endPoint: .bottomTrailing), in: .rect(cornerRadius: 23)
            )
            .overlay(RoundedRectangle(cornerRadius: 23).stroke(.white.opacity(0.105), lineWidth: 1))
    }
    func smallTitle() -> some View {
        self.font(.system(size: 11, weight: .semibold)).tracking(1.05).foregroundStyle(
            Color.white.opacity(0.76))
    }
}
enum Prompt: String, Identifiable {
    case start, cancel, discard, restore, remove
    var id: String { rawValue }
    var title: String {
        switch self {
        case .start: L.startTitle
        case .cancel: L.stopTitle
        case .discard: L.restartTitle
        case .restore: L.applyTitle
        case .remove: L.deleteTitle
        }
    }
    var action: String {
        switch self {
        case .start: L.start
        case .cancel, .discard: L.restart
        case .restore: L.apply
        case .remove: L.delete
        }
    }
    var detail: String {
        switch self {
        case .start: L.startExplanation
        case .cancel, .discard: L.restartExplanation
        case .restore: L.applyExplanation
        case .remove: L.deleteExplanation
        }
    }
}
struct MainView: View {
    @ObservedObject var store: Store
    @ViewState var edit = false
    @ViewState var saving = false
    @ViewState var title = ""
    @ViewState var prompt: Prompt?
    @ViewState var target: Snapshot?
    @ViewState var promptKey = ""
    @ViewState var promptPort: UInt64?
    @ViewState var help = false
    @ViewState var saveKey = ""
    @ViewState var saveCalibration: Calibration?
    var tint: Color { palette[store.profile?.color ?? 0] }
    var body: some View {
        let light = ShellLight(rgb: store.profile?.finish?.shellRGB)
        ZStack {
            Color(red: 0.045, green: 0.050, blue: 0.065).ignoresSafeArea()
            RadialGradient(
                colors: [light.color.opacity(light.strength), .clear], center: .init(x: 0.68, y: 0.20),
                startRadius: 0, endRadius: 600
            ).ignoresSafeArea()
            RadialGradient(
                colors: [light.color.opacity(light.strength * 0.55), .clear], center: .bottomLeading,
                startRadius: 0, endRadius: 560
            ).ignoresSafeArea()
            HStack(spacing: 24) {
                sidebar
                VStack(spacing: 17) {
                    tabs
                    if let issue = store.usbIssue { notice(issue, .orange) }
                    if let issue = store.historyWarning { notice(issue, .orange) }
                    if let busy = store.busy, store.write == nil { notice(busy, tint) }
                    if store.offline { offlineStatus }
                    if let message = store.message {
                        HStack {
                            Label(message, systemImage: "checkmark.circle.fill").foregroundStyle(mint)
                            Spacer()
                            Button {
                                store.message = nil
                            } label: {
                                Image(systemName: "xmark")
                            }.buttonStyle(.plain)
                        }
                    }
                    if let warning = store.session?.warning {
                        HStack {
                            Text(warning).foregroundStyle(.orange)
                            Spacer()
                            Button(L.restart) { ask(.discard) }.buttonStyle(PillButtonStyle(color: nil))
                        }
                    }
                    ScrollView {
                        VStack(spacing: 16) {
                            header
                            if store.section == .profiles, let p = store.profile {
                                profiles(p)
                            } else if let data = store.displayed {
                                switch store.section {
                                case .check: diagnostics(data, data.live)
                                case .buttons:
                                    ButtonsView(
                                        test: data.buttonTest, live: data.live,
                                        finish: store.profile?.finish ?? .white,
                                        tint: tint, offline: store.offline, reset: store.resetButtons,
                                        review: store.reviewButtons)
                                case .info:
                                    InfoView(
                                        data: data, session: store.session, tint: tint,
                                        finish: store.profile?.factoryFinish,
                                        refresh: { store.refreshDetails() }
                                    ).id(store.session?.port.id)
                                case .calibrate:
                                    if let s = store.session {
                                        calibration(s, data.live)
                                    } else {
                                        offlineCalibration(data)
                                    }
                                case .profiles: EmptyView()
                                }
                            } else {
                                empty
                            }
                        }.padding(.horizontal, 2).padding(.bottom, 12)
                    }.id(store.section).id(store.selected)
                }.padding(.trailing, 10).padding(.top, 6)
            }.padding(.horizontal, 15).padding(.top, 8).padding(.bottom, 15)
        }
        .foregroundStyle(Color.white).tint(tint).environment(\.locale, store.language.locale)
        .preferredColorScheme(.dark)
        .controllerDockIcon(rgb: store.dockFinish?.shellRGB)
        .frame(minWidth: 1000, minHeight: 705)
        .sheet(isPresented: Binding(get: { store.write != nil }, set: { if !$0 { store.closeWrite() } })) {
            WriteSheet(store: store, tint: tint)
        }
        .sheet(isPresented: $edit) { if let p = store.profile { Editor(store: store, p: p) } }
        .sheet(isPresented: $help) { HelpView() }
        .sheet(isPresented: $saving) {
            VStack(alignment: .leading, spacing: 18) {
                Text(L.saveTitle).font(.title2.bold())
                TextField(L.profileName, text: $title).textFieldStyle(.roundedBorder)
                Text(L.snapshotDescription(store.profile?.name ?? "")).foregroundStyle(
                    Color.white.opacity(0.76))
                HStack {
                    Spacer()
                    Button(L.cancel) { saving = false }.keyboardShortcut(.cancelAction)
                    Button(L.save) {
                        let label = String(title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))
                        if store.selected == saveKey, let c = saveCalibration,
                            store.update({ $0.save(label, c) })
                        {
                            saving = false
                        }
                    }.prominentGlass(tint).keyboardShortcut(.defaultAction).disabled(
                        store.selected != saveKey || saveCalibration == nil
                            || title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }.padding(26).frame(width: 410)
        }
        .alert(item: $prompt) { item in
            let name = store.profile?.name ?? ""
            let label = name + "  ·  " + (store.profile?.suffix ?? "")
            let action = { perform(item) }
            let primary: Alert.Button =
                [.remove, .cancel, .discard].contains(item)
                ? .destructive(Text(item.action), action: action)
                : .default(Text(item.action), action: action)
            return Alert(
                title: Text(item.title), message: Text(label + "\n\n" + item.detail), primaryButton: primary,
                secondaryButton: .cancel(Text(L.cancel)))
        }
        .alert(
            "PadScope",
            isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })
        ) {
            Button(L.close) { store.error = nil }
        } message: {
            Text(store.error ?? "")
        }
    }
    func ask(_ item: Prompt, _ value: Snapshot? = nil) {
        promptKey = store.selected
        promptPort = store.session?.port.id
        target = value
        prompt = item
    }
    func perform(_ item: Prompt) {
        guard promptKey == store.selected, promptPort == store.session?.port.id else {
            store.error = L.connectionChanged
            return
        }
        switch item {
        case .start: store.startGuide()
        case .cancel, .discard: store.restart()
        case .restore: if let target { store.restore(target) }
        case .remove: if let target { store.update { $0.snapshots.removeAll { $0.id == target.id } } }
        }
    }
    func notice(_ text: String, _ color: Color) -> some View {
        Label(text, systemImage: color == .orange ? "exclamationmark.triangle" : "hourglass").foregroundStyle(
            color
        ).frame(maxWidth: .infinity, alignment: .leading)
    }
    var offlineStatus: some View {
        HStack(spacing: 12) {
            Label(L.offline, systemImage: "cable.connector.slash").font(.headline).foregroundStyle(.orange)
            Spacer()
            if let date = store.lastSeen(store.selected) {
                Label(
                    L.text("Last snapshot", "Последний снимок") + "  ·  " + L.recorded(date),
                    systemImage: "clock"
                )
                .monospacedDigit()
            } else {
                Text(
                    L.text(
                        "No snapshot yet. Connect once to save readings.",
                        "Снимка ещё нет. Подключите геймпад, чтобы сохранить данные."))
            }
        }.padding(.horizontal, 15).padding(.vertical, 11)
            .background(.orange.opacity(0.10), in: .rect(cornerRadius: 14))
    }
    var sidebar: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 6) {
                if let icon = ControllerIcon.dockImage(rgb: store.dockFinish?.shellRGB) {
                    Image(nsImage: icon).resizable().interpolation(.high)
                        .frame(width: 42, height: 42).accessibilityHidden(true)
                }
                Text("PadScope").font(.system(size: 22, weight: .bold, design: .rounded))
            }.padding(.leading, 5).padding(.top, 5)
            Text(L.controllers).smallTitle().padding(.leading, 10).padding(.top, 13)
            ScrollView {
                VStack(spacing: 7) {
                    ForEach(store.profiles) { p in
                        let connected = store.find(p.id)
                        let online = connected != nil
                        let current = p.id == store.selected
                        let color = palette[p.color]
                        let shell = ShellLight(rgb: p.finish?.shellRGB)
                        Button {
                            store.select(p.id)
                        } label: {
                            HStack(spacing: 10) {
                                ControllerArt(f: Live(), tint: color, finish: p.finish ?? .white)
                                    .frame(width: 41, height: 30)
                                    .opacity(online ? 1 : 0.70)
                                    .shadow(color: .black.opacity(0.42), radius: 3, y: 2)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(p.name).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                                    HStack(spacing: 5) {
                                        Text(online ? p.suffix : L.offline + " · " + p.suffix)
                                        if let connected, connected.active {
                                            BatteryBadge(power: connected.live.power, compact: true)
                                        }
                                    }.font(.caption.monospacedDigit()).foregroundStyle(
                                        Color.white.opacity(0.82))
                                    if !online, let date = store.lastSeen(p.id) {
                                        Text(L.shortDate(date)).font(.caption2.monospacedDigit())
                                            .foregroundStyle(.white.opacity(0.82)).lineLimit(1)
                                            .minimumScaleFactor(0.8)
                                    }
                                }
                                Spacer(minLength: 0)
                                Circle().fill(online ? mint : .secondary.opacity(0.35)).frame(
                                    width: 7, height: 7)
                            }.padding(.horizontal, 12).frame(
                                height: online || store.lastSeen(p.id) == nil ? 62 : 75
                            ).contentShape(Rectangle())
                                .background(
                                    shell.color.opacity(current ? shell.strength * 0.75 : 0),
                                    in: .rect(cornerRadius: 16)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16).stroke(
                                        Color.white.opacity(current ? 0.24 : 0)))
                        }.buttonStyle(.plain).disabled(store.frozen && !current)
                    }
                    ForEach(store.profiles.count..<max(4, store.profiles.count), id: \.self) { i in
                        HStack(spacing: 10) {
                            Image(systemName: "gamecontroller").font(.system(size: 20)).frame(width: 30)
                            Text("DualSense \(i+1)").font(.system(size: 14, weight: .medium))
                            Spacer()
                        }.foregroundStyle(Color.white.opacity(0.61)).padding(.horizontal, 12).frame(
                            height: 56
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 16).stroke(
                                .white.opacity(0.12), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        )
                        .help(L.another)
                    }
                }
            }.scrollIndicators(.hidden)
            VStack(alignment: .leading, spacing: 8) {
                Label(L.connected(store.online), systemImage: "cable.connector").font(
                    .callout.weight(.medium))
                Text(L.autoDetect).font(.callout).foregroundStyle(Color.white.opacity(0.76)).fixedSize(
                    horizontal: false, vertical: true)
            }.padding(.horizontal, 9)
            Divider()
            Picker(selection: $store.language) {
                ForEach(Language.allCases, id: \.self) { lang in Text(lang.title).tag(lang) }
            } label: {
                Image(systemName: "globe")
            }.pickerStyle(.segmented).labelsHidden().disabled(store.frozen)
            Button {
                help = true
            } label: {
                Label(L.help, systemImage: "questionmark.circle").padding(.horizontal, 8)
            }.buttonStyle(.plain).foregroundStyle(Color.white.opacity(0.76))
        }.padding(14).frame(width: 221).frame(maxHeight: .infinity)
            .foregroundStyle(Color.white)
            .glassEffect(.regular, in: .rect(cornerRadius: 26))
            .background(.white.opacity(0.065), in: .rect(cornerRadius: 26))
            .overlay(RoundedRectangle(cornerRadius: 26).stroke(.white.opacity(0.10)).allowsHitTesting(false))
    }
    var tabs: some View {
        HStack(spacing: 1) {
            ForEach(SectionID.allCases, id: \.self) { section in
                let current = section == store.section
                Button {
                    store.section = section
                } label: {
                    Label(section.title, systemImage: section.symbol).font(
                        .system(size: 13, weight: .semibold)
                    )
                    .lineLimit(1).padding(.horizontal, 14).frame(height: 35)
                    .background(current ? .white.opacity(0.17) : .clear, in: Capsule()).contentShape(
                        Capsule())
                }.buttonStyle(.plain).foregroundStyle(current ? Color.white : .white.opacity(0.65)).disabled(
                    store.frozen && !current)
            }
        }.padding(4).glassEffect(.regular, in: .capsule).background(.white.opacity(0.06), in: Capsule())
    }
    var header: some View {
        HStack(spacing: 12) {
            Text(store.profile?.name ?? L.connect).font(.system(size: 27, weight: .bold, design: .rounded))
                .lineLimit(1)
            if store.profile != nil {
                Button {
                    edit = true
                } label: {
                    Image(systemName: "pencil").frame(width: 23, height: 23)
                }.buttonStyle(PillButtonStyle(color: nil)).disabled(store.frozen).help(L.editController)
            }
            if let p = store.profile, store.session != nil || store.section == .profiles {
                Text(p.finish?.name ?? L.unknownFinish)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(.white.opacity(0.085), in: Capsule())
                    .help(
                        (p.customFinish == nil ? L.detectedFinish : L.manualFinish) + " · "
                            + (p.finish?.name ?? L.unknownFinish))
            }
            Spacer()
            if store.offline, let data = store.displayed {
                BatteryBadge(power: data.live.power, compact: true)
                    .foregroundStyle(.white.opacity(0.8))
            }
            if let s = store.session {
                if s.temporary { Text(L.temporary).foregroundStyle(.orange) }
                if s.active {
                    Button {
                        store.section = .info
                    } label: {
                        BatteryBadge(power: s.live.power)
                    }.buttonStyle(.plain).fixedSize().disabled(store.frozen).help(L.info)
                    HStack(spacing: 6) {
                        Circle().fill(mint).frame(width: 7, height: 7)
                        Text(L.frequency(s.rate)).monospacedDigit()
                    }.foregroundStyle(Color.white.opacity(0.80)).fixedSize()
                } else {
                    Text(L.waiting).foregroundStyle(Color.white.opacity(0.76))
                }
            }
        }.frame(height: 38)
    }
    var empty: some View {
        VStack(spacing: 18) {
            if store.session == nil {
                OfflineControllerArt(finish: store.profile?.finish).frame(
                    height: store.profile == nil ? 330 : 300)
            } else {
                ControllerArt(f: Live(), tint: tint, finish: store.profile?.finish ?? .white)
                    .frame(height: 238)
            }
            VStack(spacing: 8) {
                Text(store.profile == nil ? L.needCable : L.disconnected).font(.title2.bold())
                Text(L.empty).foregroundStyle(Color.white.opacity(0.82)).frame(maxWidth: 410)
            }.multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            if store.profile != nil {
                Button(L.openProfiles) { store.section = .profiles }.buttonStyle(PillButtonStyle(color: nil))
                    .disabled(store.frozen)
            }
        }.padding(.vertical, 12).panel(22).clipShape(.rect(cornerRadius: 23))
    }
}
// Explicitly use the property wrapper on Command Line Tools without SwiftUIMacros.
typealias ViewState<T> = SwiftUI.State<T>
