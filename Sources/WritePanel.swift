import SwiftUI

/// Observe changes in the presented sheet, including while USB disappears during restart.
struct WriteSheet: View {
    @ObservedObject var store: Store
    let tint: Color

    var body: some View {
        if let request = store.write {
            WritePanel(request: request, tint: tint, confirm: store.confirmWrite, close: store.closeWrite)
                .interactiveDismissDisabled(request.phase.running)
        }
    }
}

struct WritePanel: View {
    let request: WriteRequest
    let tint: Color
    let confirm: () -> Void
    let close: () -> Void

    private var title: String {
        switch request.phase {
        case .confirm: L.writeTitle
        case .writing: L.text("Writing calibration…", "Записываем калибровку…")
        case .verifying: L.text("Restarting DualSense…", "Перезапускаем DualSense…")
        case .saved: L.text("Saved and verified", "Сохранено и проверено")
        case .failed: L.text("Save not confirmed", "Сохранение не подтверждено")
        }
    }

    private var explanation: String {
        switch request.phase {
        case .confirm: L.writeExplanation
        case .writing:
            L.text(
                "Keep the USB cable connected. The controller will restart automatically.",
                "Не отключайте USB. После записи геймпад перезапустится автоматически.")
        case .verifying:
            L.text(
                "Keep USB connected while PadScope waits for the controller and checks the saved values.",
                "Не отключайте USB. PadScope дождётся подключения и проверит сохранённые значения.")
        case .saved: L.saved
        case .failed(let reason): reason
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label(request.label, systemImage: "gamecontroller.fill")
                .font(.headline).foregroundStyle(.white.opacity(0.82)).lineLimit(1)
            Text(title).font(.system(size: 22, weight: .bold, design: .rounded))
            Text(explanation).fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(.white.opacity(0.9)).frame(minHeight: 55, alignment: .topLeading)
            HStack(spacing: 12) {
                switch request.phase {
                case .confirm:
                    Spacer()
                    Button(L.cancel, action: close).buttonStyle(PillButtonStyle(color: nil)).keyboardShortcut(
                        .cancelAction)
                    Button(L.write, action: confirm).prominentGlass(.orange)
                case .writing, .verifying:
                    let first = request.phase == .writing
                    Text(first ? L.text("Step 1 of 2", "Шаг 1 из 2") : L.text("Step 2 of 2", "Шаг 2 из 2"))
                        .font(.headline).foregroundStyle(tint)
                    Spacer()
                    HStack(spacing: 8) {
                        ProgressView().progressViewStyle(.circular).controlSize(.small).tint(.white)
                        Text(first ? L.text("Writing…", "Запись…") : L.text("Verifying…", "Проверка…"))
                            .font(.headline)
                    }.padding(.horizontal, 16).frame(height: 34)
                        .background(tint.opacity(0.2), in: Capsule())
                        .accessibilityElement(children: .combine).accessibilityLabel(title)
                case .saved, .failed:
                    Image(
                        systemName: request.phase == .saved
                            ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
                    )
                    .foregroundStyle(request.phase == .saved ? mint : .orange).font(.title2)
                    Spacer()
                    Button(L.close, action: close).prominentGlass(tint).keyboardShortcut(.defaultAction)
                }
            }.frame(height: 36)
        }
        .padding(26).frame(width: 460).foregroundStyle(.white)
        .background(ink).environment(\.colorScheme, .dark)
    }
}
