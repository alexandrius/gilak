#!/usr/bin/env swift
import AppKit

let outputPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "docs/icon-1024.png"
let size = 1024
let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

guard let context = CGContext(
    data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
    space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else {
    fatalError("Could not create the icon canvas")
}

func color(_ hex: UInt32, alpha: CGFloat = 1) -> CGColor {
    CGColor(
        red: CGFloat((hex >> 16) & 255) / 255,
        green: CGFloat((hex >> 8) & 255) / 255,
        blue: CGFloat(hex & 255) / 255,
        alpha: alpha
    )
}

func rounded(_ rect: CGRect, radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func fill(_ path: CGPath, with color: CGColor) {
    context.addPath(path)
    context.setFillColor(color)
    context.fillPath()
}

func stroke(_ path: CGPath, with color: CGColor, width: CGFloat) {
    context.addPath(path)
    context.setStrokeColor(color)
    context.setLineWidth(width)
    context.strokePath()
}

func gradient(_ path: CGPath, in rect: CGRect, colors: [CGColor]) {
    context.saveGState()
    context.addPath(path)
    context.clip()
    let gradient = CGGradient(colorsSpace: colorSpace, colors: colors as CFArray, locations: nil)!
    context.drawLinearGradient(
        gradient,
        start: CGPoint(x: rect.minX, y: rect.maxY),
        end: CGPoint(x: rect.maxX, y: rect.minY),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )
    context.restoreGState()
}

let tile = CGRect(x: 92, y: 92, width: 840, height: 840)
let outline = rounded(tile, radius: 192)

context.saveGState()
context.setShadow(offset: CGSize(width: 0, height: -24), blur: 52, color: color(0x322653, alpha: 0.28))
fill(outline, with: color(0x3B315D))
context.restoreGState()

gradient(outline, in: tile, colors: [color(0x584579), color(0x302649), color(0x201A33)])
stroke(rounded(tile.insetBy(dx: 4, dy: 4), radius: 188), with: color(0xE9D7FF, alpha: 0.23), width: 6)

// The rear keyboard peeks out along the top and right edges of the active one.
let rear = CGRect(x: 306, y: 462, width: 452, height: 238)
let rearOutline = rounded(rear, radius: 70)
gradient(rearOutline, in: rear, colors: [color(0xF8D7FF), color(0xBFA2FD), color(0x8B64D9)])
stroke(rounded(rear.insetBy(dx: 4, dy: 4), radius: 66), with: color(0xFFF3FF, alpha: 0.45), width: 5)

let front = CGRect(x: 254, y: 316, width: 488, height: 286)
let edge = front.offsetBy(dx: 0, dy: -28)
context.saveGState()
context.setShadow(offset: CGSize(width: 0, height: -20), blur: 30, color: color(0x171025, alpha: 0.55))
fill(rounded(edge, radius: 72), with: color(0x8775B7))
context.restoreGState()

gradient(rounded(front, radius: 72), in: front, colors: [color(0xFFFFFF), color(0xF1E9FF), color(0xCBB9F4)])
stroke(rounded(front.insetBy(dx: 4, dy: 4), radius: 68), with: color(0xFFFFFF, alpha: 0.62), width: 6)

let keyColor = color(0x51416F)
for row in 0..<2 {
    for column in 0..<5 {
        let key = CGRect(x: 318 + column * 76, y: 472 - row * 58, width: 54, height: 40)
        fill(rounded(key, radius: 13), with: row == 0 && column == 0 ? color(0x9E62D8) : keyColor)
    }
}
fill(rounded(CGRect(x: 394, y: 356, width: 206, height: 35), radius: 12), with: keyColor)

guard let image = context.makeImage(),
      let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
    fatalError("Could not encode the icon")
}

let url = URL(fileURLWithPath: outputPath)
try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
try png.write(to: url)
print("Wrote \(outputPath)")
