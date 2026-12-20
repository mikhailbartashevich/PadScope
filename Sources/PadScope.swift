import SwiftUI

@main
struct PadScopeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    var body: some Scene {
        Window("PadScope", id: "main") {
            MainView(store: delegate.store)
                .environment(\.locale, Language.current.locale)
                .onAppear {
                    delegate.store.start()
                    NSApp.setActivationPolicy(.regular)
                    NSApp.activate(ignoringOtherApps: true)
                }
        }
        .defaultSize(width: 1120, height: 785)
        .windowResizability(.contentMinSize)
        .windowStyle(.hiddenTitleBar)
        .commands { CommandGroup(replacing: .newItem) {} }
    }
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    let store = Store()
    func applicationWillTerminate(_ notification: Notification) { store.flushReadings() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if store.busy != nil || store.write?.phase.running == true {
            if let w = sender.windows.first { w.makeKeyAndOrderFront(nil) }
            NSSound.beep()
            return .terminateCancel
        }
        if store.guide != nil {
            let alert = NSAlert()
            alert.messageText = L.ongoing
            alert.informativeText = L.quitExplanation
            alert.addButton(withTitle: L.resume)
            alert.addButton(withTitle: L.restartQuit)
            if alert.runModal() == .alertFirstButtonReturn {
                sender.windows.first?.makeKeyAndOrderFront(nil)
                return .terminateCancel
            }
            if let p = store.session?.port { Device(io: p).reboot() }
        }
        return .terminateNow
    }
}
