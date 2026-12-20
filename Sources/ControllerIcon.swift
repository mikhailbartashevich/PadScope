import AppKit
import SwiftUI

extension View {
    @MainActor func controllerDockIcon(rgb: Int?) -> some View {
        onChange(of: rgb, initial: true) { _, value in
            NSApp.applicationIconImage = ControllerIcon.dockImage(rgb: value)
            NSApp.dockTile.display()
        }
    }
}

/// The same light illuminates the window and the tile. The profile's button accent is independent.
struct ShellLight {
    let color: Color
    let strength: Double

    init(rgb: Int?) {
        let value = rgb ?? 0x9a97b3
        let red = Double(value >> 16) / 255
        let green = Double((value >> 8) & 255) / 255
        let blue = Double(value & 255) / 255
        color = Color(red: red, green: green, blue: blue)
        // Keep white controller backgrounds dark enough for the interface's white text.
        strength = 0.34 - 0.18 * (red * 0.21 + green * 0.72 + blue * 0.07)
    }
}

/// Both the installed .icns and the running Dock tile use the original offline illustration.
@MainActor enum ControllerIcon {
    private static let cache: NSCache<NSNumber, NSImage> = {
        let images = NSCache<NSNumber, NSImage>()
        images.countLimit = 4
        return images
    }()

    static func load(from url: URL) throws -> CGImage {
        guard let image = NSBitmapImageRep(data: try Data(contentsOf: url))?.cgImage,
            image.width == 1536, image.height == 1024
        else { throw CocoaError(.fileReadCorruptFile) }
        return image
    }

    static func render(_ controller: CGImage, rgb: Int? = nil, pixels: Int) -> CGImage? {
        let light = ShellLight(rgb: rgb)
        let tile = RoundedRectangle(cornerRadius: 186, style: .continuous)
        let art = ZStack {
            tile.fill(
                RadialGradient(
                    colors: [light.color, light.color.opacity(0.52), .clear],
                    center: UnitPoint(x: 0.5, y: 0.35), startRadius: 10, endRadius: 565)
            ).background(Color(white: 0.10), in: tile)
                .overlay {
                    tile.strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.48), .white.opacity(0.09), .white.opacity(0.24)],
                            startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 5)
                }
                .frame(width: 828, height: 828)
                .shadow(color: .black.opacity(0.32), radius: 20, y: 14)
            Image(decorative: controller, scale: 1)
                .resizable().interpolation(.high).scaledToFit()
                .frame(width: 804, height: 536)
                .shadow(color: .black.opacity(0.58), radius: 22, y: 22)
        }.frame(width: 1024, height: 1024)

        let renderer = ImageRenderer(content: art)
        renderer.scale = CGFloat(pixels) / 1024
        return renderer.cgImage
    }

    // Explicitly display the steel controller at launch and on disconnect. Letting AppKit
    // choose a default can show the previous release's icon in a pinned Dock tile.
    static func dockImage(rgb: Int?) -> NSImage? {
        let key = NSNumber(value: rgb ?? -1)
        if let cached = cache.object(forKey: key) { return cached }
        guard let url = Bundle.main.url(forResource: "SpaceMarine", withExtension: "png"),
            let source = try? load(from: url)
        else { return nil }
        let painted = rgb.flatMap { armour(source, rgb: $0) } ?? source
        guard let output = render(painted, rgb: rgb, pixels: 512) else { return nil }
        let result = NSImage(cgImage: output, size: NSSize(width: 256, height: 256))
        cache.setObject(result, forKey: key)
        return result
    }

    /// In the original 1536 x 1024 painting the blued metal is cooler than the silver bevels,
    /// cape, gold and enamel. Restrict this material mask to the armour and casing.
    static func armour(_ source: CGImage, rgb: Int) -> CGImage? {
        let w = source.width
        let h = source.height
        guard w == 1536, h == 1024,
            let ctx = CGContext(
                data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
            let pixels = ctx.data?.assumingMemoryBound(to: UInt8.self)
        else { return nil }
        ctx.draw(source, in: CGRect(x: 0, y: 0, width: w, height: h))
        let paint = SIMD3(Double(rgb >> 16), Double((rgb >> 8) & 255), Double(rgb & 255))
        let ramp = (0...255).map { level in
            let diffuse = min(1, Double(level) / 118)
            let shine = pow(max(0, Double(level - 118) / 137), 1.5)
            return paint * diffuse + (SIMD3<Double>(repeating: 255) - paint) * shine
        }
        for y in 0..<h {
            for x in 0..<w {
                let p = pixels.advanced(by: (y * w + x) * 4)
                guard p[3] > 240 else { continue }
                let cool = Int(p[2]) - Int(p[0])
                guard cool > 0 else { continue }
                let weight: Double
                if y < 386 && (430...1102).contains(x) {
                    // Keep the horizon, ship and striped pauldron outside the mask.
                    let helmet = (x - 745) * (x - 745) + (y - 136) * (y - 136) < 85 * 85
                    let chest = (666...932).contains(x) && y > 172 && y < 377
                    let shoulder = (933...1024).contains(x) && y > x - 722 && y < 359
                    guard helmet || chest || shoulder else { continue }
                    weight = 0.95 * min(1, Double(cool) / 5)
                } else {
                    // A softer reflection on the controller keeps the finish legible at Dock size.
                    guard cool > 3, y < 470 || x > 430 else { continue }
                    weight = 0.70 * min(1, Double(cool - 3) / 6)
                }
                let level = (Int(p[0]) + 2 * Int(p[1]) + Int(p[2])) / 4
                for c in 0..<3 {
                    p[c] = UInt8(clamping: Int(Double(p[c]) * (1 - weight) + ramp[level][c] * weight))
                }
            }
        }
        return ctx.makeImage()
    }
}
