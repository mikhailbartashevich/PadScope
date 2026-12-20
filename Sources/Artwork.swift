import SwiftUI

let palette: [Color] = [
    Color(red: 0.29, green: 0.79, blue: 1), Color(red: 0.65, green: 0.55, blue: 1),
    Color(red: 0.35, green: 0.94, blue: 0.77), Color(red: 1, green: 0.60, blue: 0.39),
    Color(red: 1, green: 0.44, blue: 0.65), Color(red: 0.91, green: 0.82, blue: 0.42),
]
let mint = Color(red: 0.36, green: 0.94, blue: 0.74)
let ink = Color(red: 0.045, green: 0.067, blue: 0.109)
func pct(_ x: Double) -> String { String(format: "%.1f", locale: Language.current.locale, 100 * x) + "%" }
func pair(_ s: Stick) -> String { String(format: "X %+.2f   Y %+.2f", s.x, s.y) }

struct ControllerArt: View {
    var f: Live
    var tint: Color
    var body: some View {
        Canvas { context, size in
            let k = min(size.width / 480, size.height / 312)
            context.translateBy(x: (size.width - 480 * k) / 2, y: (size.height - 312 * k) / 2)
            context.scaleBy(x: k, y: k)
            let black = Color(red: 0.038, green: 0.045, blue: 0.066)
            let steel = Color(red: 0.27, green: 0.30, blue: 0.36)
            let ice = Color(red: 0.97, green: 0.98, blue: 1)
            let pearl = Color(red: 0.69, green: 0.73, blue: 0.81)
            func oval(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
            }
            func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> Path {
                Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r)
            }
            func fill(_ p: Path, _ c: Color) { context.fill(p, with: .color(c)) }
            func line(_ p: Path, _ c: Color, _ w: CGFloat) {
                context.stroke(
                    p, with: .color(c), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
            }
            func grad(_ p: Path, _ colors: [Color]) {
                let r = p.boundingRect
                context.fill(
                    p,
                    with: .linearGradient(
                        Gradient(colors: colors), startPoint: CGPoint(x: r.midX, y: r.minY),
                        endPoint: CGPoint(x: r.midX, y: r.maxY)))
            }
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
            // One shell outline, mirrored across the touch surface.
            var wing = Path()
            wing.move(to: point(145, 29))
            wing.addCurve(to: point(69, 44), control1: point(119, 28), control2: point(87, 28))
            wing.addCurve(to: point(11, 231), control1: point(39, 70), control2: point(12, 178))
            wing.addCurve(to: point(36, 302), control1: point(7, 274), control2: point(15, 301))
            wing.addCurve(to: point(102, 206), control1: point(58, 304), control2: point(79, 233))
            wing.addCurve(to: point(153, 127), control1: point(115, 188), control2: point(114, 143))
            wing.addCurve(to: point(145, 29), control1: point(158, 109), control2: point(124, 48))
            wing.closeSubpath()
            var core = Path()
            core.move(to: point(37, 302))
            core.addCurve(to: point(140, 32), control1: point(55, 272), control2: point(67, 63))
            core.addLine(to: point(340, 32))
            core.addCurve(to: point(443, 302), control1: point(413, 63), control2: point(425, 272))
            core.addCurve(to: point(372, 231), control1: point(415, 307), control2: point(391, 250))
            core.addCurve(to: point(315, 209), control1: point(355, 214), control2: point(339, 210))
            core.addQuadCurve(to: point(165, 209), control: point(240, 202))
            core.addCurve(to: point(108, 231), control1: point(141, 210), control2: point(125, 214))
            core.addCurve(to: point(37, 302), control1: point(89, 250), control2: point(65, 307))
            core.closeSubpath()
            grad(core, [steel, black, Color(white: 0.16), black])
            line(core, steel.opacity(0.7), 1)
            for i in 0...1 {
                let mirror =
                    i == 0
                    ? CGAffineTransform.identity : CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 480, ty: 0)
                let pressed = f.buttons & (1 << i) != 0
                let trigger = i == 0 ? f.l : f.r
                grad(box(72, 10, 70, 44, 17).applying(mirror), [trigger > 0.02 ? tint : steel, black])
                grad(
                    box(65, 19, 83, 41, 20).applying(mirror),
                    [pressed ? tint : Color(white: 0.35), pressed ? tint : black])
                let shell = wing.applying(mirror)
                context.fill(
                    shell,
                    with: .radialGradient(
                        Gradient(stops: [
                            .init(color: ice, location: 0), .init(color: Color(white: 0.88), location: 0.50),
                            .init(color: pearl, location: 0.86), .init(color: steel, location: 1),
                        ]), center: point(i == 0 ? 99 : 381, 78), startRadius: 4, endRadius: 246))
                line(shell, ice.opacity(0.65), 1.2)
                var rim = Path()
                rim.move(to: point(29, 292))
                rim.addCurve(to: point(65, 69), control1: point(7, 262), control2: point(37, 113))
                line(rim.applying(mirror), .white.opacity(0.35), 2)
                let option = box(114, 48, 9, 21, 4.5).applying(mirror)
                line(option, ice, 2)
                grad(option, [f.buttons & (16 << i) != 0 ? tint : steel, black])
                for j in 0..<3 {
                    let x = CGFloat(114 + j * 4)
                    let mark = box(x, 39, 1.5, 5, 0.75).applying(mirror)
                    fill(mark, steel.opacity(0.9))
                }
            }
            var touch = Path()
            touch.move(to: point(147, 29))
            touch.addQuadCurve(to: point(333, 29), control: point(240, 21))
            touch.addQuadCurve(to: point(347, 47), control: point(351, 30))
            touch.addLine(to: point(331, 110))
            touch.addQuadCurve(to: point(309, 126), control: point(327, 126))
            touch.addLine(to: point(171, 126))
            touch.addQuadCurve(to: point(149, 110), control: point(153, 126))
            touch.addLine(to: point(133, 47))
            touch.addQuadCurve(to: point(147, 29), control: point(129, 30))
            line(touch, black, 10)
            context.drawLayer { layer in
                layer.addFilter(.shadow(color: tint.opacity(0.95), radius: 5))
                layer.stroke(touch, with: .color(tint), lineWidth: 5)
            }
            grad(touch, [f.system & 2 != 0 ? tint : ice, Color(white: 0.86), pearl])
            line(touch, .white.opacity(0.65), 1)
            for i in 0..<4 {
                let a = CGFloat(i) * CGFloat.pi / 2
                let hat = f.face & 15
                let down = [2 * i, (2 * i + 1) % 8, (2 * i + 7) % 8].contains(hat)
                var key = Path()
                key.move(to: point(-11, -17))
                key.addLine(to: point(-11, -32))
                key.addQuadCurve(to: point(-6, -37), control: point(-11, -37))
                key.addLine(to: point(6, -37))
                key.addQuadCurve(to: point(11, -32), control: point(11, -37))
                key.addLine(to: point(11, -17))
                key.addQuadCurve(to: point(0, -7), control: point(10, -14))
                key.addQuadCurve(to: point(-11, -17), control: point(-10, -14))
                let p = key.applying(CGAffineTransform(translationX: 92, y: 105).rotated(by: a))
                line(p, .black.opacity(0.4), 3)
                grad(p, down ? [tint, .white] : [Color(white: 0.67), Color(white: 0.88)])
                line(p, .white.opacity(0.9), 1)
                let bx = 388 + sin(a) * 32
                let by = 105 - cos(a) * 32
                let on = f.face & [128, 64, 32, 16][i] != 0
                let circle = oval(bx, by, 15.8)
                fill(oval(bx, by + 1.6, 17), steel.opacity(0.52))
                grad(circle, on ? [ice, tint] : [.white, Color(white: 0.86), pearl])
                line(circle, .white.opacity(0.78), 1.4)
                var icon = context.resolve(Image(systemName: ["triangle", "circle", "xmark", "square"][i]))
                icon.shading = .color(on ? black : steel)
                context.draw(icon, in: CGRect(x: bx - 7.5, y: by - 7.5, width: 15, height: 15))
            }
            for side in 0...1 {
                let x: CGFloat = side == 0 ? 165 : 315
                let s = side == 0 ? f.a : f.b
                let ax = x + s.x * 12
                let ay = 168 + s.y * 12
                grad(oval(x, 168, 43), [Color(white: 0.35), black, steel])
                fill(oval(x, 168, 40), black)
                line(oval(x, 168, 40), steel.opacity(0.8), 1.5)
                grad(oval(ax, ay, 31), [steel, black])
                line(oval(ax, ay, 30), f.buttons & (64 << side) != 0 ? tint : Color.white.opacity(0.28), 2)
                line(oval(ax, ay, 27), .white.opacity(0.27), 1)
                grad(oval(ax, ay, 23), [black, Color(white: 0.22)])
                line(oval(ax, ay, 23), .black.opacity(0.52), 1.5)
            }
            for j in 0...2 {
                for i in -3 + j...3 - j {
                    fill(oval(240 + CGFloat(i) * 6, 136 + CGFloat(j) * 4.7, 1.45), .black)
                }
            }
            var home = context.resolve(Image(systemName: "gamecontroller.fill"))
            home.shading = .color(f.system & 1 != 0 ? tint : ice)
            context.draw(home, in: CGRect(x: 226, y: 158, width: 28, height: 17))
            fill(box(228, 186, 24, 7, 3.5), f.system & 4 != 0 ? .orange : steel)
        }.aspectRatio(480 / 312, contentMode: .fit)
            .accessibilityLabel(L.controllerDescription)
    }
}

struct Scope: View {
    let stick: Stick
    var sweep: Sweep
    var tint: Color
    var zone: Double
    var guided: Int? = nil
    var body: some View {
        Canvas { ctx, size in
            let m = min(size.width, size.height) / 2
            let r = m * 0.86
            ctx.translateBy(x: size.width / 2, y: size.height / 2)
            func disk(_ radius: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2))
            }
            func point(_ angle: Double, _ length: Double) -> CGPoint {
                .init(x: cos(angle) * length, y: sin(angle) * length)
            }
            ctx.fill(disk(r), with: .color(ink.opacity(0.45)))
            for scale in [0.5, 1.0] {
                ctx.stroke(
                    disk(r * scale), with: .color(.white.opacity(scale == 1 ? 0.30 : 0.12)), lineWidth: 1)
            }
            for i in 0..<72 {
                let a = Double(i) * Double.pi / 36
                var p = Path()
                p.move(to: point(a, i % 18 == 0 ? 0 : r + 2))
                p.addLine(to: point(a, r + (i % 9 == 0 ? 8 : 5)))
                ctx.stroke(p, with: .color(.white.opacity(i % 9 == 0 ? 0.38 : 0.16)), lineWidth: 1)
                if sweep.bins[i] >= 0.9 {
                    var q = Path()
                    q.addArc(
                        center: .zero, radius: r, startAngle: .radians(a - 0.046),
                        endAngle: .radians(a + 0.046), clockwise: false)
                    ctx.stroke(q, with: .color(tint), lineWidth: 3)
                }
            }
            if let i = guided {
                let angle = [-135.0, -45, 135, 45][i] * .pi / 180
                var p = Path()
                p.move(to: .zero)
                p.addArc(
                    center: .zero, radius: r, startAngle: .radians(angle - 0.40),
                    endAngle: .radians(angle + 0.40), clockwise: false)
                p.closeSubpath()
                ctx.fill(p, with: .color(tint.opacity(0.3)))
            }
            ctx.stroke(disk(r * zone / 100), with: .color(mint.opacity(0.85)), lineWidth: 1)
            let target = CGPoint(x: stick.x * r, y: stick.y * r)
            var vector = Path()
            vector.move(to: .zero)
            vector.addLine(to: target)
            ctx.stroke(vector, with: .color(tint.opacity(0.7)), lineWidth: 2)
            ctx.translateBy(x: target.x, y: target.y)
            ctx.fill(disk(10), with: .color(tint.opacity(0.24)))
            ctx.fill(disk(5), with: .color(tint))
            ctx.stroke(disk(5), with: .color(.white), lineWidth: 1.3)
        }.aspectRatio(1, contentMode: .fit)
    }
}
