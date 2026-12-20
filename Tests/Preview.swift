import SwiftUI

@main struct Preview {
    @MainActor static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent(
            ".build")
        let offline = CommandLine.arguments.contains("--offline")
        let folder = root.appendingPathComponent(offline ? "OfflinePreviewData" : "PreviewData")
        let store = Store(library: Library(folder: folder))
        if !offline { store.start() }
        let main = MainView(store: store)
        let host = NSHostingView(rootView: main)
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
        win.setContentSize(NSSize(width: 1000, height: 705))
        for section in [SectionID.check, .buttons, .info] {
            store.section = section
            RunLoop.main.run(until: Date().addingTimeInterval(0.5))
            try capture("compact-" + section.rawValue)
        }
        win.orderOut(nil)
    }
}
