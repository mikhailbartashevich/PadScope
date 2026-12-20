import AppKit
import SwiftUI

/// Decorative cover art only. Never use it to identify a controller or render live input.
struct OfflineControllerArt: View {
    var finish: Finish? = nil
    static let image: NSImage? = {
        guard let url = Bundle.main.url(forResource: "SpaceMarine", withExtension: "png") else {
            return nil
        }
        return NSImage(contentsOf: url)
    }()

    var body: some View {
        Group {
            if let image = Self.image {
                Image(nsImage: image).resizable().interpolation(.high).scaledToFit()
            } else {
                ControllerArt(f: Live(), tint: palette[0], finish: .cobalt)
            }
        }
        .shadow(color: .black.opacity(0.52), radius: 16, y: 12)
        .background {
            let glow = ShellLight(rgb: finish?.shellRGB)
            EllipticalGradient(
                colors: [glow.color.opacity(glow.strength * 0.75), .clear],
                center: UnitPoint(x: 0.5, y: 0.43), startRadiusFraction: 0.12, endRadiusFraction: 0.56
            ).scaleEffect(x: 1.65, y: 1.30).allowsHitTesting(false)
        }
        .accessibilityHidden(true)
    }
}

/// The asset and every moving control share one 1536 × 1024 coordinate space.
/// This geometry is shared by the shell shader and input overlay.
private enum Layout {
    static let bounds = CGRect(x: 0, y: 0, width: 1536, height: 1024)
    static let sticks = [CGPoint(x: 524, y: 531), CGPoint(x: 1015, y: 531)]
    static let face = [
        CGPoint(x: 1258, y: 192), CGPoint(x: 1371, y: 306), CGPoint(x: 1258, y: 419),
        CGPoint(x: 1145, y: 306),
    ]
    static func disk(_ p: CGPoint, _ r: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
    }
    static let directions: [Path] = {
        var key = Path()
        key.move(to: .init(x: -47, y: -65))
        key.addQuadCurve(to: .init(x: -45, y: -113), control: .init(x: -50, y: -104))
        key.addCurve(
            to: .init(x: 45, y: -113), control1: .init(x: -41, y: -141), control2: .init(x: 41, y: -141))
        key.addLine(to: .init(x: 46, y: -65))
        key.addQuadCurve(to: .init(x: 34, y: -48), control: .init(x: 46, y: -54))
        key.addLine(to: .init(x: 10, y: -23))
        key.addQuadCurve(to: .init(x: -10, y: -23), control: .init(x: 0, y: -16))
        key.addLine(to: .init(x: -34, y: -48))
        key.closeSubpath()
        return (0...3).map {
            key.applying(CGAffineTransform(translationX: 284, y: 305).rotated(by: CGFloat($0) * .pi / 2))
        }
    }()
    static let pad: Path = {
        var p = Path()
        p.move(to: .init(x: 493, y: 34))
        p.addQuadCurve(to: .init(x: 1045, y: 34), control: .init(x: 768, y: 12))
        p.addQuadCurve(to: .init(x: 1085, y: 88), control: .init(x: 1098, y: 35))
        p.addLine(to: .init(x: 1033, y: 297))
        p.addQuadCurve(to: .init(x: 957, y: 361), control: .init(x: 1018, y: 362))
        p.addLine(to: .init(x: 576, y: 361))
        p.addQuadCurve(to: .init(x: 503, y: 298), control: .init(x: 520, y: 362))
        p.addLine(to: .init(x: 451, y: 87))
        p.addQuadCurve(to: .init(x: 493, y: 34), control: .init(x: 440, y: 32))
        return p
    }()
}

/// Diffuse finishes use a single albedo. Metallic and pearlescent plastics
/// shift toward a second tone at the outer edges of the grips.
private struct Material {
    let base: Int
    let edge: Int
    let keys: Int
    let gloss: Double
    init(_ base: Int, edge: Int? = nil, keys: Int = 0x34363d, gloss: Double = 0.18) {
        self.base = base
        self.edge = edge ?? base
        self.keys = keys
        self.gloss = gloss
    }
    static func forFinish(_ finish: Finish) -> Material {
        switch finish {
        case .white: Material(0xe4e6ed, keys: 0xd9dce6)
        case .midnight, .gtaBlack, .lastOfUs: Material(0x303138, keys: 0x25262b, gloss: 0.32)
        case .cosmic: Material(0xb21847, keys: 0x922243)
        case .nova: Material(0xf4458a, keys: 0xcc437e)
        case .galactic: Material(0x623cb0, keys: 0x553599)
        case .starlight: Material(0x37b8ed, keys: 0x389ac9)
        case .camouflage: Material(0x63656a)
        case .volcanic: Material(0xd4262d, edge: 0x871327, keys: 0xb32c34, gloss: 0.58)
        case .silver, .wolverineSilver: Material(0xb8bbc1, edge: 0x767c86, gloss: 0.8)
        case .cobalt: Material(0x244ac9, edge: 0x1f2c8a, keys: 0x223786, gloss: 0.6)
        case .teal: Material(0x368a84, edge: 0x173b59, keys: 0x1b5b65, gloss: 0.65)
        case .indigo: Material(0x4349bb, edge: 0x8c489f, keys: 0x494092, gloss: 0.65)
        case .pearl: Material(0xe4e4ee, edge: 0xe9b8cb, keys: 0xdccedb, gloss: 0.65)
        case .techno: Material(0xfa2521, edge: 0xa40f19, gloss: 0.52)
        case .remix: Material(0xa6f532, edge: 0x52bf21, gloss: 0.52)
        case .rhythm: Material(0x0d99ed, edge: 0x1265d8, gloss: 0.52)
        case .anniversary: Material(0xbdb9b3, keys: 0x6a686b)
        case .ragnarok: Material(0x445586, keys: 0x344475)
        case .spider: Material(0x21232a, edge: 0xd32134)
        case .astro, .joyful: Material(0x2466cc, keys: 0xe4e6ed, gloss: 0.5)
        case .fortnite, .iconBlue, .granTurismo: Material(0x1750b6)
        case .wilds: Material(0xa1202d)
        case .yoteiGold, .firstLight: Material(0xc9a666, edge: 0x986633, gloss: 0.72)
        case .yoteiBlack: Material(0x303036, edge: 0x1a1b22, gloss: 0.4)
        case .spartan: Material(0xe1e0df, edge: 0xc23030, keys: 0xdfdbde)
        case .genshin: Material(0xe7ede4, edge: 0xa7cec0, keys: 0xd4e4dc)
        case .marathon, .gtaWhite: Material(0xe5e7ee)
        case .wolverineYellow: Material(0xf3b823)
        }
    }
}

extension Finish {
    /// Share the actual shell palette with window lighting and the running Dock icon.
    var shellRGB: Int { Material.forFinish(self).base }
}

/// Render once per finish. Input updates draw the cached texture with live controls on top.
@MainActor enum ShellRenderer {
    private static let cache: NSCache<NSString, CGImage> = {
        let c = NSCache<NSString, CGImage>()
        c.countLimit = 8
        return c
    }()
    private static let source: CGImage? = {
        guard let url = Bundle.main.url(forResource: "DualSense", withExtension: "png"),
            let source = CGImageSourceCreateWithURL(url as CFURL, nil),
            let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
            image.width == 1536, image.height == 1024
        else { return nil }
        return image
    }()

    static func image(_ finish: Finish) -> CGImage? {
        guard let source else { return nil }
        if finish == .white { return source }
        let key = finish.rawValue as NSString
        if let texture = cache.object(forKey: key) { return texture }
        let width = source.width
        let height = source.height
        guard
            let canvas = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
            let pixels = canvas.data?.assumingMemoryBound(to: UInt8.self)
        else { return source }
        canvas.draw(source, in: Layout.bounds)
        let material = Material.forFinish(finish)
        let surface = ramp(material.base, gloss: material.gloss)
        let edge = ramp(material.edge, gloss: material.gloss)
        let caps = ramp(material.keys, gloss: 0.55)
        let darkKeys = (material.keys & 255) < 210 || (material.keys >> 16) < 150
        for y in 0..<height {
            for x in 0..<width {
                let p = pixels.advanced(by: (y * width + x) * 4)
                let alpha = Int(p[3])
                if alpha < 10 { continue }
                let luma = min(
                    255, ((Int(p[0]) * 54 + Int(p[1]) * 183 + Int(p[2]) * 19) * 255) / (alpha * 256))
                // Retain dark inset, speaker, triggers, sticks, clearances and blue LED strips.
                if luma < 82 || Int(p[2]) - Int(p[0]) > 50 { continue }
                let localX = min(x, width - 1 - x)
                if y < 77 && localX > 180 && localX < 400 && luma < 160 { continue }
                if y > 365 && localX > 470 { continue }
                if y > 330 && localX > 270 && luma < 140 && !isCap(x: x, y: y) { continue }
                let touch = localX > 445 + min(y, 360) * 56 / 360 && y < 365
                let cap = isCap(x: x, y: y)
                var rgb = surface[luma]
                if cap {
                    rgb = caps[luma]
                    if darkKeys && luma < 147 && isSymbol(x: x, y: y) {
                        rgb = SIMD3(repeating: Double(205 - luma / 3))
                    }
                } else if finish == .camouflage {
                    let amount = camo(x: x, y: y)
                    rgb *= amount
                } else if finish == .ragnarok && touch || (finish == .astro || finish == .joyful) && !touch {
                    continue
                } else if material.edge != material.base {
                    let distance = 1 - Double(localX) / 768
                    var mix = distance * distance
                    if finish == .techno || finish == .rhythm || finish == .remix {
                        let amount = min(1, max(0, (Double(y) - 55) / 465))
                        rgb = rgb * amount + SIMD3<Double>(repeating: Double(luma) * 0.105) * (1 - amount)
                        mix *= amount
                    } else if finish == .spider {
                        mix = min(1, max(0, (Double(x) - 1100) / 250))
                    } else if finish == .spartan {
                        mix = abs(Double(x) - 480 + Double(y) * 0.46) < 85 ? 1 : 0
                    }
                    rgb += (edge[luma] - rgb) * mix
                }
                let opacity = Double(alpha) / 255
                for c in 0..<3 { p[c] = UInt8(clamping: Int(min(255, rgb[c]) * opacity)) }
            }
        }
        guard let image = canvas.makeImage() else { return source }
        cache.setObject(image, forKey: key)
        return image
    }
    private static func ramp(_ hex: Int, gloss: Double) -> [SIMD3<Double>] {
        let base = SIMD3(Double(hex >> 16), Double((hex >> 8) & 255), Double(hex & 255))
        return (0...255).map { level in
            let diffuse = pow(Double(level) / 225, 1.65)
            let highlight = pow(max(0, (Double(level) - 222) / 33), 2) * gloss
            let reflection = SIMD3<Double>(repeating: 255) * highlight
            return base * (diffuse * (1 - highlight)) + reflection
        }
    }
    private static func isCap(x: Int, y: Int) -> Bool {
        guard y >= 90, y < 480 else { return false }
        let dx = abs(x - 284)
        let dy = abs(y - 305)
        if dx + dy < 183 && max(dx, dy) < 137 && min(dx, dy) < 50 {
            return max(dx, dy) > 18 + min(dx, dy) && (max(dx, dy) < 115 || min(dx, dy) < 42)
        }
        if x > 1085 {
            for center in Layout.face {
                let u = x - Int(center.x)
                let v = y - Int(center.y)
                if u * u + v * v < 54 * 54 { return true }
            }
        }
        return false
    }
    private static func isSymbol(x: Int, y: Int) -> Bool {
        if x < 500 {
            let dx = abs(x - 284)
            let dy = abs(y - 305)
            return min(dx, dy) < 15 && (82...112).contains(max(dx, dy))
        }
        return Layout.face.contains { abs(x - Int($0.x)) < 36 && abs(y - Int($0.y)) < 36 }
    }
    private static func camo(x: Int, y: Int) -> Double {
        // Angular, irregular patches with a smaller, offset second pattern.
        func cell(_ x: Int, _ y: Int, _ scale: Int) -> Int {
            let a = (x + y / 2) / scale
            let b = (y + (1536 - x) / 3) / scale
            let c = (x + 2 * y) / scale
            return ((a * 73_856_093) ^ (b * 19_349_663) ^ (c * 83_492_791)) % 13
        }
        let block = cell(x, y, 142)
        let fine = cell(x + 109, y + 270, 63)
        let index = fine < 3 ? fine * 4 : block
        switch index {
        case 0...2: return 0.39
        case 3...5: return 0.65
        case 6...8: return 0.91
        case 9...10: return 1.18
        default: return 1.5
        }
    }
}

struct ControllerArt: View {
    let f: Live
    let tint: Color
    var finish: Finish = .white
    var body: some View {
        let photo = ShellRenderer.image(finish)
        Canvas { context, size in
            guard let photo else { return }
            let scale = min(size.width / Layout.bounds.width, size.height / Layout.bounds.height)
            context.translateBy(x: (size.width - 1536 * scale) / 2, y: (size.height - 1024 * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            let texture = Image(decorative: photo, scale: 1).interpolation(.high)
            context.draw(texture, in: Layout.bounds)
            func illuminate(_ path: Path, _ color: Color, _ strength: Double = 1) {
                context.drawLayer { layer in
                    layer.addFilter(.shadow(color: color.opacity(0.9 * strength), radius: 12))
                    layer.fill(path, with: .color(color.opacity(0.42 * strength)))
                    layer.stroke(path, with: .color(color.opacity(strength)), lineWidth: 9)
                }
                context.stroke(path, with: .color(.white.opacity(strength * 0.9)), lineWidth: 3)
            }
            for side in 0...1 {
                let origin = Layout.sticks[side]
                let stick = side == 0 ? f.a : f.b
                let pressed = f.isDown(side == 0 ? .l3 : .r3)
                let motion = min(1, stick.radius)
                let travel = 42 / max(1, stick.radius)
                let center = CGPoint(x: origin.x + stick.x * travel, y: origin.y + stick.y * travel)
                if stick.radius > 0.035 || pressed {
                    let recess = Layout.disk(origin, 111)
                    context.fill(
                        recess,
                        with: .radialGradient(
                            Gradient(colors: [Color(white: 0.21), .black]), center: origin, startRadius: 20,
                            endRadius: 111))
                    let radius = pressed ? 96.0 : 102.0
                    let cap = Layout.disk(center, radius)
                    context.drawLayer { layer in
                        layer.addFilter(.shadow(color: .black.opacity(0.85), radius: 9, y: 8))
                        layer.fill(cap, with: .color(.black))
                    }
                    context.drawLayer { layer in
                        layer.clip(to: cap)
                        layer.translateBy(x: center.x, y: center.y)
                        layer.scaleBy(x: radius / 102, y: radius / 102)
                        layer.translateBy(x: -origin.x, y: -origin.y)
                        layer.draw(texture, in: Layout.bounds)
                    }
                    if pressed {
                        illuminate(cap, tint)
                    } else if motion > 0.15 {
                        context.stroke(cap, with: .color(tint.opacity(motion * 0.90)), lineWidth: 5)
                    }
                }
                let mirror =
                    side == 0
                    ? CGAffineTransform.identity : CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 1536, ty: 0)
                if f.isDown(side == 0 ? .create : .options) {
                    var path = Path(
                        roundedRect: CGRect(x: -18, y: -35, width: 36, height: 70), cornerRadius: 18)
                    path = path.applying(CGAffineTransform(translationX: 400, y: 130).rotated(by: -0.23))
                    illuminate(path.applying(mirror), tint)
                }
                if f.isDown(side == 0 ? .l1 : .r1) {
                    var p = Path()
                    p.move(to: .init(x: 194, y: 69))
                    p.addQuadCurve(to: .init(x: 393, y: 35), control: .init(x: 264, y: 41))
                    p.addLine(to: .init(x: 388, y: 17))
                    p.addQuadCurve(to: .init(x: 198, y: 50), control: .init(x: 279, y: 19))
                    p.closeSubpath()
                    illuminate(p.applying(mirror), tint)
                }
                let trigger = max(side == 0 ? f.l : f.r, f.isDown(side == 0 ? .l2 : .r2) ? 0.6 : 0)
                if trigger > 0 {
                    var p = Path()
                    p.move(to: .init(x: 208, y: 43))
                    p.addQuadCurve(to: .init(x: 375, y: 10), control: .init(x: 291, y: 1))
                    context.stroke(p.applying(mirror), with: .color(tint.opacity(trigger)), lineWidth: 14)
                }
            }
            for i in 0..<4 {
                if f.isDown([.triangle, .circle, .cross, .square][i]) {
                    illuminate(Layout.disk(Layout.face[i], 51), tint)
                }
                if f.isDown([.up, .right, .down, .left][i]) {
                    illuminate(Layout.directions[i], tint)
                }
            }
            if f.isDown(.ps) { illuminate(Layout.disk(.init(x: 768, y: 519), 59), tint) }
            if f.isDown(.touchpad) { illuminate(Layout.pad, tint) }
            for point in [f.firstTouch, f.secondTouch].compactMap({ $0 }) {
                let v = CGFloat(point.y) / 1080
                let x = 768 + (CGFloat(point.x) / 1920 - 0.5) * (536 - 125 * v)
                let mark = Layout.disk(CGPoint(x: x, y: 58 + 270 * v), 22)
                context.fill(mark, with: .color(ink))
                context.stroke(mark, with: .color(mint), lineWidth: 9)
            }
            if f.isDown(.mute) {
                illuminate(
                    Path(roundedRect: .init(x: 728, y: 603, width: 80, height: 22), cornerRadius: 11), .orange
                )
            }
        }.aspectRatio(1.5, contentMode: .fit)
            .accessibilityLabel(L.controllerDescription + " " + finish.name)
    }
}
