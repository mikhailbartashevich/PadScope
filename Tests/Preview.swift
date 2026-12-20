import SwiftUI

@main struct Preview {
    // AppKit can re-encode or change the color space of a supplied icon. Compare what it draws.
    @MainActor static func iconPixels(_ image: NSImage?) throws -> Data {
        let size = 128
        let count = size * size * 4
        guard let cg = image?.cgImage(forProposedRect: nil, context: nil, hints: nil),
            let ctx = CGContext(
                data: nil, width: size, height: size, bitsPerComponent: 8,
                bytesPerRow: size * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
            let pixels = ctx.data
        else { throw Failure("Could not read the app icon") }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: size, height: size))
        return Data(bytes: pixels, count: count)
    }

    // A standalone library lets us exercise selection and the cold-start path without USB.
    static func seedHistory(_ db: Library) throws {
        let finishes: [Finish] = [.white, .midnight, .cobalt, .cosmic]
        var profiles = [Profile]()
        for (index, finish) in finishes.enumerated() {
            let id = "preview-\(index)"
            var profile = Profile(
                id: id, suffix: "000\(index + 1)", name: "DualSense \(index + 1)",
                color: index, factoryFinish: finish)
            let values = Calibration(values: [
                498, 490, 530, 511, 3497, 3440, 3509, 3493, 2048 + index, 2044, 2050, 2052,
            ])
            profile.save("", values, origin: .initial)
            profiles.append(profile)
            let date = Date().addingTimeInterval(-Double(423 + index * 4210))
            var data = ControllerReading(owner: id, date: date)
            data.calibration = values
            data.live.power = Battery(0x15 + UInt8(index))
            data.live.a = Stick(128 + UInt8(index), 127)
            data.live.b = Stick(128, 128)
            data.rate = 250
            data.threshold = profile.deadZone
            data.left.add(Stick(255, 128), 1)
            data.left.add(data.live.a, 0)
            data.powerSample = PowerSample(millivolts: 3870, thermistor: 10000)
            for button in PadButton.allCases.prefix(10 + index) {
                data.buttonTest.record(button.bit)
                data.buttonTest.record(0)
            }
            try db.saveReading(data)
        }
        try db.write(profiles)
    }

    @MainActor static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent(
            ".build")
        let history = CommandLine.arguments.contains("--history")
        let offline = history || CommandLine.arguments.contains("--offline")
        let folder = root.appendingPathComponent(
            history ? "HistoryPreview" : offline ? "OfflinePreviewData" : "PreviewData")
        let db = Library(folder: folder)
        if history { try seedHistory(db) }
        let store = Store(library: db)
        if !offline { store.start() }
        let main = MainView(store: store)
        let host = NSHostingView(rootView: AnyView(main))
        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1120, height: 785),
            styleMask: [.titled, .fullSizeContentView, .closable, .resizable], backing: .buffered,
            defer: false)
        win.titleVisibility = .hidden
        win.titlebarAppearsTransparent = true
        win.contentView = host
        win.center()
        win.orderBack(nil)
        func capture(_ name: String) throws {
            let rect = host.bounds
            guard let bitmap = host.bitmapImageRepForCachingDisplay(in: rect) else { exit(2) }
            host.cacheDisplay(in: rect, to: bitmap)
            try bitmap.representation(using: .png, properties: [:])!.write(
                to: root.appendingPathComponent(name + ".png"))
        }
        let previous = Language.current
        defer { Language.current = previous }
        if history {
            for language in Language.allCases {
                store.language = language
                for section in SectionID.allCases {
                    store.section = section
                    for (i, p) in store.profiles.enumerated().reversed() {
                        store.select(p.id)
                        precondition(store.offline && !store.canEdit && store.reading == nil)
                        precondition(store.dockFinish == nil)
                        if section == .check && language == .english {
                            RunLoop.main.run(until: Date().addingTimeInterval(0.35))
                            try capture("background-\(i)")
                        }
                        precondition(
                            store.displayed?.owner == p.id && store.displayed?.buttonTest.total == 10 + i)
                        precondition(store.displayed?.date == store.lastSeen(p.id))
                    }
                    RunLoop.main.run(until: Date().addingTimeInterval(0.35))
                    try capture("snapshot-\(language.rawValue)-\(section.rawValue)")
                }
            }
            // Only simulate the presentation model. No calls to Device or Store.confirmWrite.
            guard let c = store.displayed?.calibration else { throw Failure("No sample calibration") }
            var request = WriteRequest(
                key: "demo", label: "DualSense 1  ·  0001", portID: 1, expected: c, calibrated: true)
            win.setContentSize(NSSize(width: 520, height: 330))
            func panel(_ name: String) throws {
                host.rootView = AnyView(
                    WritePanel(request: request, tint: palette[0], confirm: {}, close: {})
                        .frame(maxWidth: .infinity, maxHeight: .infinity).background(ink))
                RunLoop.main.run(until: Date().addingTimeInterval(0.3))
                try capture("write-" + name)
            }
            try panel("confirm")
            precondition(request.begin(key: "demo", portID: 1, values: c, ready: true))
            try panel("writing")
            request.written()
            try panel("verifying")
            request.verify(key: "demo", portID: 2, values: c)
            try panel("saved")
            let source = try ControllerIcon.load(from: URL(fileURLWithPath: "Resources/SpaceMarine.png"))
            guard let steel = ControllerIcon.render(source, pixels: 512) else {
                throw Failure("Could not render the offline icon")
            }
            let defaultImage = NSImage(cgImage: steel, size: NSSize(width: 256, height: 256))
            func checkIcon(_ expected: NSImage) throws {
                let actual = try iconPixels(app.applicationIconImage)
                let target = try iconPixels(expected)
                let difference = zip(actual, target).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }
                guard difference < target.count * 2 else { throw Failure("Incorrect Dock icon color") }
            }
            try checkIcon(defaultImage)
            for profile in store.profiles {
                let finish = store.profiles.dockFinish(selected: profile.id) { _ in true }
                guard let rgb = finish?.shellRGB, let expected = ControllerIcon.dockImage(rgb: rgb)
                else { throw Failure("No controller icon") }
                host.rootView = AnyView(Color.clear.controllerDockIcon(rgb: rgb))
                RunLoop.main.run(until: Date().addingTimeInterval(0.25))
                try checkIcon(expected)
            }
            host.rootView = AnyView(Color.clear.controllerDockIcon(rgb: nil))
            RunLoop.main.run(until: Date().addingTimeInterval(0.25))
            try checkIcon(defaultImage)
            print("Dock icon matched on startup, for all four finishes and after disconnect")
            win.orderOut(nil)
            return
        }
        if offline {
            guard let image = OfflineControllerArt.image, image.isValid else {
                throw Failure("Missing offline illustration")
            }
            for language in Language.allCases {
                store.language = language
                store.profiles = []
                store.select("")
                win.setContentSize(NSSize(width: 1120, height: 785))
                RunLoop.main.run(until: Date().addingTimeInterval(0.45))
                try capture("welcome-" + language.rawValue)
                let profile = Profile(
                    id: "example", suffix: "0001", name: "DualSense 1", color: 0,
                    factoryFinish: .white)
                store.profiles = [profile]
                store.select(profile.id)
                win.setContentSize(NSSize(width: 1000, height: 705))
                RunLoop.main.run(until: Date().addingTimeInterval(0.45))
                try capture("offline-" + language.rawValue)
                precondition(store.profile?.finish == .white && store.session == nil)
            }
            win.orderOut(nil)
            return
        }
        RunLoop.main.run(until: Date().addingTimeInterval(2))
        precondition(store.error == nil)
        if store.session != nil { precondition(store.dockFinish == store.profile?.finish) }
        print(
            "active", store.reading != nil, "Hz", store.session?.rate ?? -1, "profiles", store.profiles.count,
            "time", ProcessInfo.processInfo.systemUptime, store.session?.live.time ?? -1, store.usbIssue ?? ""
        )
        for language in Language.allCases {
            store.language = language
            for dark in [false, true] {
                win.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
                for (i, section) in SectionID.allCases.enumerated() {
                    store.section = section
                    RunLoop.main.run(until: Date().addingTimeInterval(section == .info ? 1.4 : 0.45))
                    try capture("\(language.rawValue)-\(dark)-\(i)")
                }
            }
        }
        guard store.reading != nil, store.canEdit, store.session?.rate ?? 0 > 100 else { exit(3) }
        guard let session = store.session, session.details?.firmware != nil else { exit(5) }
        print(
            "Battery", session.live.power.label, session.live.power.state.title,
            "Usage available", session.details?.usage != nil)
        store.drift = DriftTest()
        store.section = .check
        RunLoop.main.run(until: Date().addingTimeInterval(5.5))
        print("Drift", store.drift?.count ?? 0, store.drift?.complete ?? false)
        guard store.drift?.complete == true else { exit(4) }
        if let result = store.drift {
            print("Peaks", pct(result.peakA), pct(result.peakB))
        }
        try capture("verdict")
        store.flushReadings()
        let reopened = Store(library: db)
        reopened.select(store.selected)
        precondition(reopened.offline && !reopened.canEdit)
        precondition(
            reopened.displayed?.details?.firmware != nil && reopened.displayed?.lastTest?.complete == true)
        win.setContentSize(NSSize(width: 1000, height: 705))
        for section in [SectionID.check, .buttons, .info] {
            store.section = section
            RunLoop.main.run(until: Date().addingTimeInterval(0.5))
            try capture("compact-" + section.rawValue)
        }
        win.orderOut(nil)
    }
}
