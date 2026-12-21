#!/usr/bin/env swift
import AppKit

let outputPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "docs/icon-1024.png"
let pixelSize: CGFloat = 1024

guard let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(pixelSize),
    pixelsHigh: Int(pixelSize),
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
) else {
    fatalError("Could not allocate bitmap")
}
bitmap.size = NSSize(width: pixelSize, height: pixelSize)

guard let context = NSGraphicsContext(bitmapImageRep: bitmap) else {
    fatalError("Could not create graphics context")
}
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = context
context.imageInterpolation = .high

let full = NSRect(x: 0, y: 0, width: pixelSize, height: pixelSize)
NSColor.clear.setFill()
full.fill()

let inset: CGFloat = 86
let iconRect = full.insetBy(dx: inset, dy: inset)
let corner: CGFloat = 190
let iconPath = NSBezierPath(roundedRect: iconRect, xRadius: corner, yRadius: corner)

// Soft drop shadow under the tile.
NSGraphicsContext.saveGraphicsState()
let shadow = NSShadow()
shadow.shadowColor = NSColor.black.withAlphaComponent(0.30)
shadow.shadowBlurRadius = 42
shadow.shadowOffset = NSSize(width: 0, height: -22)
shadow.set()
NSColor.black.setFill()
iconPath.fill()
NSGraphicsContext.restoreGraphicsState()

// Indigo -> cyan gradient.
NSGraphicsContext.saveGraphicsState()
iconPath.addClip()
let gradient = NSGradient(colors: [
    NSColor(calibratedRed: 0.39, green: 0.47, blue: 1.00, alpha: 1),
    NSColor(calibratedRed: 0.25, green: 0.64, blue: 0.96, alpha: 1),
    NSColor(calibratedRed: 0.15, green: 0.77, blue: 0.85, alpha: 1)
])!
gradient.draw(in: iconRect, angle: -58)

// Translucent decorative light blobs.
NSColor.white.withAlphaComponent(0.10).setFill()
NSBezierPath(ovalIn: NSRect(x: iconRect.maxX - 360, y: iconRect.maxY - 280, width: 520, height: 520)).fill()
NSColor.white.withAlphaComponent(0.07).setFill()
NSBezierPath(ovalIn: NSRect(x: iconRect.minX - 210, y: iconRect.minY - 230, width: 560, height: 560)).fill()

// Subtle inner border.
NSColor.white.withAlphaComponent(0.20).setStroke()
let border = NSBezierPath(roundedRect: iconRect.insetBy(dx: 4, dy: 4), xRadius: corner - 4, yRadius: corner - 4)
border.lineWidth = 5
border.stroke()

// Three tiny window dots in the top-left, hinting at per-window memory.
let dotColors: [NSColor] = [
    NSColor.white.withAlphaComponent(0.88),
    NSColor.white.withAlphaComponent(0.58),
    NSColor.white.withAlphaComponent(0.38)
]
for (index, color) in dotColors.enumerated() {
    color.setFill()
    let x = iconRect.minX + 108 + CGFloat(index) * 46
    let y = iconRect.maxY - 132
    NSBezierPath(ovalIn: NSRect(x: x, y: y, width: 26, height: 26)).fill()
}

// White keyboard glyph.
var symbolConfig = NSImage.SymbolConfiguration(pointSize: 330, weight: .semibold)
symbolConfig = symbolConfig.applying(NSImage.SymbolConfiguration(paletteColors: [NSColor.white]))
if let symbol = NSImage(systemSymbolName: "keyboard.fill", accessibilityDescription: nil)?
    .withSymbolConfiguration(symbolConfig) {
    let symbolSize = symbol.size
    let scale = min(560 / symbolSize.width, 560 / symbolSize.height)
    let drawSize = NSSize(width: symbolSize.width * scale, height: symbolSize.height * scale)
    let origin = NSPoint(
        x: (pixelSize - drawSize.width) / 2,
        y: (pixelSize - drawSize.height) / 2 - 22
    )
    NSGraphicsContext.saveGraphicsState()
    let glyphShadow = NSShadow()
    glyphShadow.shadowColor = NSColor.black.withAlphaComponent(0.22)
    glyphShadow.shadowBlurRadius = 18
    glyphShadow.shadowOffset = NSSize(width: 0, height: -8)
    glyphShadow.set()
    symbol.draw(in: NSRect(origin: origin, size: drawSize), from: .zero, operation: .sourceOver, fraction: 0.97)
    NSGraphicsContext.restoreGraphicsState()
}

// Small language pill at the bottom.
let pillRect = NSRect(x: (pixelSize - 372) / 2, y: iconRect.minY + 94, width: 372, height: 84)
let pillPath = NSBezierPath(roundedRect: pillRect, xRadius: 43, yRadius: 43)
NSColor.white.withAlphaComponent(0.18).setFill()
pillPath.fill()
NSColor.white.withAlphaComponent(0.35).setStroke()
pillPath.lineWidth = 3
pillPath.stroke()

let pillText = "EN  ·  GE  ·  RU" as NSString
let paragraph = NSMutableParagraphStyle()
paragraph.alignment = .center
let attrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.monospacedSystemFont(ofSize: 32, weight: .bold),
    .foregroundColor: NSColor.white.withAlphaComponent(0.96),
    .paragraphStyle: paragraph,
    .kern: 1.2
]
let textSize = pillText.size(withAttributes: attrs)
pillText.draw(
    in: NSRect(
        x: pillRect.minX,
        y: pillRect.midY - textSize.height / 2 + 1,
        width: pillRect.width,
        height: textSize.height
    ),
    withAttributes: attrs
)

NSGraphicsContext.restoreGraphicsState()
NSGraphicsContext.restoreGraphicsState()

guard let png = bitmap.representation(using: .png, properties: [:]) else {
    fatalError("Could not encode PNG")
}
let url = URL(fileURLWithPath: outputPath)
try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
try png.write(to: url)
print("Wrote \(outputPath)")
