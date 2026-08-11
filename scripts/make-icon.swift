// Генерирует AppIcon.icns: скруглённый квадрат с градиентом
// Apple Intelligence и белой скрепкой. Запускается из build.sh на маке.
import AppKit

let master = 1024

func renderIcon(size: Int) -> NSImage {
    let s = CGFloat(size)
    let image = NSImage(size: NSSize(width: s, height: s))
    image.lockFocus()

    // Squircle-подложка с полями, как у системных иконок macOS
    let inset = s * 0.098
    let rect = NSRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let radius = rect.width * 0.225
    let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)

    // Диагональный градиент в палитре Apple Intelligence
    let gradient = NSGradient(colors: [
        NSColor(red: 0.99, green: 0.36, blue: 0.62, alpha: 1),
        NSColor(red: 0.69, green: 0.32, blue: 0.87, alpha: 1),
        NSColor(red: 0.21, green: 0.53, blue: 0.98, alpha: 1),
        NSColor(red: 0.22, green: 0.80, blue: 0.85, alpha: 1),
    ])!
    gradient.draw(in: path, angle: -60)

    // Белая скрепка по центру, с мягкой тенью
    let config = NSImage.SymbolConfiguration(pointSize: rect.width * 0.52, weight: .medium)
        .applying(.init(paletteColors: [.white]))
    if let symbol = NSImage(systemSymbolName: "paperclip", accessibilityDescription: nil)?
        .withSymbolConfiguration(config) {
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.25)
        shadow.shadowBlurRadius = s * 0.02
        shadow.shadowOffset = NSSize(width: 0, height: -s * 0.008)
        shadow.set()
        let symSize = symbol.size
        let scale = (rect.width * 0.55) / max(symSize.width, symSize.height)
        let w = symSize.width * scale, h = symSize.height * scale
        symbol.draw(in: NSRect(x: rect.midX - w / 2, y: rect.midY - h / 2, width: w, height: h))
    }

    image.unlockFocus()
    return image
}

func pngData(_ image: NSImage, pixels: Int) -> Data? {
    guard let tiff = image.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff) else { return nil }
    rep.size = NSSize(width: pixels, height: pixels)
    guard let cg = rep.cgImage else { return nil }
    let scaled = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                                  bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                  isPlanar: false, colorSpaceName: .deviceRGB,
                                  bytesPerRow: 0, bitsPerPixel: 0)!
    let ctx = NSGraphicsContext(bitmapImageRep: scaled)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = ctx
    ctx.cgContext.interpolationQuality = .high
    ctx.cgContext.draw(cg, in: CGRect(x: 0, y: 0, width: pixels, height: pixels))
    NSGraphicsContext.restoreGraphicsState()
    return scaled.representation(using: .png, properties: [:])
}

let fm = FileManager.default
let iconset = "AppIcon.iconset"
try? fm.removeItem(atPath: iconset)
try! fm.createDirectory(atPath: iconset, withIntermediateDirectories: true)

let base = renderIcon(size: master)
let sizes = [16, 32, 128, 256, 512]
for size in sizes {
    for scale in [1, 2] {
        let px = size * scale
        let name = scale == 1 ? "icon_\(size)x\(size).png" : "icon_\(size)x\(size)@2x.png"
        if let data = pngData(base, pixels: px) {
            fm.createFile(atPath: "\(iconset)/\(name)", contents: data)
        }
    }
}

let task = Process()
task.launchPath = "/usr/bin/iconutil"
task.arguments = ["-c", "icns", iconset, "-o", "AppIcon.icns"]
task.launch()
task.waitUntilExit()
try? fm.removeItem(atPath: iconset)
print(task.terminationStatus == 0 ? "✓ AppIcon.icns" : "✗ iconutil failed")
