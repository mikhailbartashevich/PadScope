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
