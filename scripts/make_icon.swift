// 生成应用图标：圆角方块 + 蓝色渐变 + 白色 ↓↑ 箭头，输出 .icns
// 用法: swift scripts/make_icon.swift <输出.icns> [预览.png]
import AppKit

let args = CommandLine.arguments
let out = args.count > 1 ? args[1] : "Resources/AppIcon.icns"
let previewPath = args.count > 2 ? args[2] : nil

let master = NSImage(size: NSSize(width: 1024, height: 1024), flipped: false) { rect in
    let bg = NSBezierPath(roundedRect: rect, xRadius: 232, yRadius: 232)
    NSGradient(colors: [
        NSColor(srgbRed: 0.31, green: 0.59, blue: 0.93, alpha: 1),
        NSColor(srgbRed: 0.11, green: 0.35, blue: 0.67, alpha: 1),
    ])?.draw(in: bg, angle: -90)

    let attrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 400, weight: .bold),
        .foregroundColor: NSColor.white,
    ]
    let down = NSAttributedString(string: "↓", attributes: attrs)
    let up = NSAttributedString(string: "↑", attributes: attrs)
    let ds = down.size(), us = up.size()
    let gap: CGFloat = 60
    let lineHeight = max(ds.height, us.height)
    let x0 = (rect.width - ds.width - gap - us.width) / 2
    let y = (rect.height - lineHeight) / 2
    down.draw(at: NSPoint(x: x0, y: y))
    up.draw(at: NSPoint(x: x0 + ds.width + gap, y: y))
    return true
}

func png(_ image: NSImage, px: Int) -> Data? {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    ) else { return nil }
    rep.size = NSSize(width: px, height: px)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    image.draw(in: NSRect(x: 0, y: 0, width: px, height: px))
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

let fm = FileManager.default
let iconset = out + ".iconset"
try? fm.removeItem(atPath: iconset)
try fm.createDirectory(atPath: iconset, withIntermediateDirectories: true)

let sizes: [(String, Int)] = [
    ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024),
]
for (name, px) in sizes {
    guard let data = png(master, px: px) else { fatalError("render \(px)") }
    try data.write(to: URL(fileURLWithPath: "\(iconset)/\(name)"))
}

if let previewPath, let data = png(master, px: 512) {
    try data.write(to: URL(fileURLWithPath: previewPath))
}

let proc = Process()
proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
proc.arguments = ["-c", "icns", iconset, "-o", out]
try proc.run()
proc.waitUntilExit()
guard proc.terminationStatus == 0 else { fatalError("iconutil failed") }
try? fm.removeItem(atPath: iconset)
print("wrote \(out)")
