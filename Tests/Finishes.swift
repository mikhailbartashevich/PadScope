import SwiftUI

/// A hardware-free render test. Uses the same bundled artwork and input overlay as the app.
@main struct FinishPreview {
    @MainActor static func main() throws {
        try checkDockIcons()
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
    @MainActor private static func checkDockIcons() throws {
        let url = URL(fileURLWithPath: "Resources/SpaceMarine.png")
        let original = try ControllerIcon.load(from: url)
        let sample = NSBitmapImageRep(cgImage: original)
        let finishes: [Finish] = [.white, .midnight, .cosmic, .cobalt, .galactic, .remix]
        var images = [NSImage]()
        for finish in finishes {
            let rgb = finish.shellRGB
            guard let icon = ControllerIcon.dockImage(rgb: rgb),
                let painted = ControllerIcon.armour(original, rgb: rgb)
            else { throw Failure("Missing Dock icon") }
            images.append(icon)
            precondition(icon === ControllerIcon.dockImage(rgb: rgb))
            let result = NSBitmapImageRep(cgImage: painted)
            func difference(_ x: Int, _ y: Int) -> CGFloat {
                let a = sample.colorAt(x: x, y: y)!.usingColorSpace(.sRGB)!
                let b = result.colorAt(x: x, y: y)!.usingColorSpace(.sRGB)!
                return max(
                    abs(a.redComponent - b.redComponent), abs(a.greenComponent - b.greenComponent),
                    abs(a.blueComponent - b.blueComponent))
            }
            // Helmet and breastplate change. Ship, red cloak, hazard paint and IV stay intact.
            precondition(difference(740, 82) > 0.05 && difference(738, 273) > 0.05)
            for (x, y) in [(990, 86), (998, 207), (548, 210), (128, 741), (1370, 555)] {
                precondition(difference(x, y) < 0.02)
            }
        }
        guard let steel = ControllerIcon.dockImage(rgb: nil) else { throw Failure("Missing steel icon") }
        precondition(steel === ControllerIcon.dockImage(rgb: nil))
        let icons = images
        let grid = Grid(horizontalSpacing: 0, verticalSpacing: 16) {
            ForEach(0..<2) { row in
                GridRow {
                    ForEach(0..<3) { col in
                        let i = row * 3 + col
                        VStack(spacing: 0) {
                            Image(nsImage: icons[i]).resizable().frame(width: 256, height: 256)
                            Text(finishes[i].name).foregroundStyle(.white)
                        }
                    }
                }
            }
        }.padding().background(ink)
        try render(grid, "dock-icons")
    }

    @MainActor static func render(_ v: some View, _ name: String) throws {
        let renderer = ImageRenderer(content: v)
        guard let cg = renderer.cgImage,
            let data = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])
        else { throw Failure("Render failed") }
        try data.write(to: URL(fileURLWithPath: ".build/\(name).png"))
    }
}
