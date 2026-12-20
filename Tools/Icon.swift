import AppKit
import SwiftUI

@main struct Icon {
    @MainActor static func main() throws {
        let dir = URL(fileURLWithPath: CommandLine.arguments[1])
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let art = ZStack {
            RoundedRectangle(cornerRadius: 186, style: .continuous).fill(
                LinearGradient(
                    colors: [Color(red: 0.08, green: 0.15, blue: 0.27), ink], startPoint: .topLeading,
                    endPoint: .bottomTrailing)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 186, style: .continuous).stroke(
                    .white.opacity(0.25), lineWidth: 6)
            )
            .shadow(color: .black.opacity(0.32), radius: 20, y: 14).frame(width: 828, height: 828)
            Circle().fill(
                RadialGradient(
                    colors: [palette[0].opacity(0.65), .clear], center: .center, startRadius: 4,
                    endRadius: 387)
            ).frame(width: 780, height: 780)
            Circle().stroke(palette[0].opacity(0.7), lineWidth: 15).frame(width: 600, height: 600)
            Circle().stroke(.white.opacity(0.4), style: StrokeStyle(lineWidth: 24, dash: [4, 25])).frame(
                width: 661, height: 661)
            ControllerArt(f: Live(), tint: palette[0]).frame(width: 724, height: 440).shadow(
                color: .black.opacity(0.42), radius: 20, y: 18)
        }.frame(width: 1024, height: 1024)
        for size in [16, 32, 128, 256, 512] {
            for factor in [1, 2] {
                let r = ImageRenderer(content: art)
                r.scale = CGFloat(size * factor) / 1024
                guard let image = r.cgImage else { throw Failure("icon") }
                let bitmap = NSBitmapImageRep(cgImage: image)
                let name = "icon_\(size)x\(size)" + (factor == 2 ? "@2x" : "") + ".png"
                try bitmap.representation(using: .png, properties: [:])!.write(
                    to: dir.appendingPathComponent(name))
            }
        }
    }
}
