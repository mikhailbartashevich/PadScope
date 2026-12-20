import SwiftUI

/// A hardware-free render test. Uses the same bundled artwork and input overlay as the app.
@main struct FinishPreview {
    @MainActor static func main() throws {
        let cases: [Finish] = [
            .white, .midnight, .cosmic, .nova, .galactic, .starlight, .camouflage, .volcanic, .silver,
            .cobalt, .teal, .indigo, .pearl, .techno, .remix, .rhythm, .anniversary, .astro,
        ]
        for finish in Finish.allCases {
            guard let cg = ShellRenderer.image(finish), cg.width == 1536, cg.height == 1024 else {
                throw Failure("Missing controller image")
            }
        }
        let sheet = Grid(horizontalSpacing: 16, verticalSpacing: 16) {
            ForEach(0..<6) { r in
                GridRow {
                    ForEach(0..<3) { c in
                        let finish = cases[r * 3 + c]
                        VStack {
                            ControllerArt(f: Live(), tint: palette[0], finish: finish).frame(
                                width: 330, height: 220)
                            Text(finish.name).font(.headline).foregroundStyle(.white)
                        }
                    }
                }
            }
        }.padding(16).background(ink)
        try render(sheet, "finishes")
        var input = Live()
        input.a = Stick(28, 52)
        input.b = Stick(232, 198)
        input.face = 0x31
        input.buttons = 0x51
        input.system = 4
        input.r = 0.95
        try render(
            ControllerArt(f: input, tint: palette[0]).frame(width: 600, height: 400).padding().background(
                ink), "pressed")
    }
    @MainActor static func render(_ v: some View, _ name: String) throws {
        let renderer = ImageRenderer(content: v)
        guard let cg = renderer.cgImage,
            let data = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])
        else { throw Failure("Render failed") }
        try data.write(to: URL(fileURLWithPath: ".build/\(name).png"))
    }
}
