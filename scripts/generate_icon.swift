import AppKit
import CoreGraphics

let size = CGSize(width: 1024, height: 1024)
let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(size.width),
    pixelsHigh: Int(size.height),
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
)!

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

let rect = NSRect(origin: .zero, size: size)
let insetRect = rect.insetBy(dx: 72, dy: 72)
let squircle = NSBezierPath(roundedRect: insetRect, xRadius: 200, yRadius: 200)

// Deep macOS teal-blue gradient
let gradient = NSGradient(colors: [
    NSColor(calibratedRed: 0.08, green: 0.52, blue: 0.92, alpha: 1.0),
    NSColor(calibratedRed: 0.04, green: 0.28, blue: 0.68, alpha: 1.0)
])!
gradient.draw(in: squircle, angle: -45)

// Subtle inner highlight border
NSColor.white.withAlphaComponent(0.25).setStroke()
squircle.lineWidth = 10
squircle.stroke()

// Center SF Symbol: sparkles + internaldrive look
if let symbol = NSImage(systemSymbolName: "sparkles", accessibilityDescription: nil) {
    let config = NSImage.SymbolConfiguration(pointSize: 440, weight: .semibold)
    let configured = symbol.withSymbolConfiguration(config)!
    let tinted = configured.copy() as! NSImage
    tinted.lockFocus()
    NSColor.white.set()
    NSRect(origin: .zero, size: tinted.size).fill(using: .sourceAtop)
    tinted.unlockFocus()

    let symSize = tinted.size
    let drawRect = NSRect(
        x: (size.width - symSize.width) / 2,
        y: (size.height - symSize.height) / 2,
        width: symSize.width,
        height: symSize.height
    )
    tinted.draw(in: drawRect)
}

NSGraphicsContext.restoreGraphicsState()

let outPath = CommandLine.arguments.dropFirst().first ?? "AppIcon_1024.png"
if let pngData = rep.representation(using: .png, properties: [:]) {
    try pngData.write(to: URL(fileURLWithPath: outPath))
    print("Generated icon PNG at \(outPath)")
} else {
    fputs("Failed to generate PNG\n", stderr)
    exit(1)
}
