import SwiftUI

@main struct Preview {
    @MainActor static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent(
            ".build")
        let store = Store(library: Library(folder: root.appendingPathComponent("PreviewData")))
        store.start()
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
        RunLoop.main.run(until: Date().addingTimeInterval(2))
        precondition(store.error == nil)
        print(
            "active", store.reading != nil, "Hz", store.session?.rate ?? -1, "profiles", store.profiles.count,
            "time", ProcessInfo.processInfo.systemUptime, store.session?.live.time ?? -1, store.usbIssue ?? ""
        )
        let previous = Language.current
        defer { Language.current = previous }
        for language in Language.allCases {
            store.language = language
            for dark in [false, true] {
                win.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
                for (i, section) in SectionID.allCases.enumerated() {
                    store.section = section
                    RunLoop.main.run(until: Date().addingTimeInterval(0.45))
                    let rect = host.bounds
                    guard let bitmap = host.bitmapImageRepForCachingDisplay(in: rect) else { exit(2) }
                    host.cacheDisplay(in: rect, to: bitmap)
                    try bitmap.representation(using: .png, properties: [:])!.write(
                        to: root.appendingPathComponent("\(language.rawValue)-\(dark)-\(i).png"))
                }
            }
        }
        guard store.reading != nil, store.canEdit, store.session?.rate ?? 0 > 100 else { exit(3) }
        store.drift = DriftTest()
        store.section = .check
        RunLoop.main.run(until: Date().addingTimeInterval(5.5))
        print("Drift", store.drift?.count ?? 0, store.drift?.complete ?? false)
        guard store.drift?.complete == true else { exit(4) }
        win.orderOut(nil)
    }
}
