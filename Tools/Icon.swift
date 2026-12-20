import AppKit

@main struct Icon {
    enum IconError: Error {
        case usage
        case renderFailed(Int)
    }

    @MainActor static func main() throws {
        guard CommandLine.arguments.count == 3 else { throw IconError.usage }
        let source = URL(fileURLWithPath: CommandLine.arguments[1])
        let dir = URL(fileURLWithPath: CommandLine.arguments[2])
        let controller = try ControllerIcon.load(from: source)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for size in [16, 32, 128, 256, 512] {
            for factor in [1, 2] {
                let pixels = size * factor
                guard let image = ControllerIcon.render(controller, pixels: pixels),
                    image.width == pixels, image.height == pixels,
                    let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
                else { throw IconError.renderFailed(pixels) }
                let name = "icon_\(size)x\(size)" + (factor == 2 ? "@2x" : "") + ".png"
                try png.write(to: dir.appendingPathComponent(name), options: .atomic)
            }
        }
    }
}
