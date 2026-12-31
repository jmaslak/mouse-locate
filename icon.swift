// Copyright (c) 2026 Joelle Maslak
// SPDX-License-Identifier: Artistic-2.0

// Draws the app icon. Usage: swift icon.swift <output.iconset>
// Coordinates are on a 1024x1024 canvas with y pointing down.
import Cocoa

func draw(_ ctx: CGContext) {
    // Background tile
    let tile = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824),
                      cornerWidth: 185, cornerHeight: 185, transform: nil)
    ctx.saveGState()
    ctx.addPath(tile)
    ctx.clip()
    let colors = [CGColor(srgbRed: 0.10, green: 0.50, blue: 0.48, alpha: 1),
                  CGColor(srgbRed: 0.03, green: 0.18, blue: 0.20, alpha: 1)] as CFArray
    let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors, locations: nil)!
    ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 100), end: CGPoint(x: 0, y: 924), options: [])
    ctx.restoreGState()

    let tip = CGPoint(x: 420, y: 380)

    // Rays around the pointer tip
    ctx.setStrokeColor(CGColor(srgbRed: 1, green: 0.52, blue: 0.42, alpha: 1))
    ctx.setLineWidth(44)
    ctx.setLineCap(.round)
    for degrees in stride(from: 135.0, through: 360.0, by: 45.0) {
        let a = degrees * .pi / 180
        ctx.move(to: CGPoint(x: tip.x + 95 * cos(a), y: tip.y + 95 * sin(a)))
        ctx.addLine(to: CGPoint(x: tip.x + 190 * cos(a), y: tip.y + 190 * sin(a)))
    }
    ctx.strokePath()

    // Pointer
    let outline: [(CGFloat, CGFloat)] = [(0, 0), (0, 17), (4, 13.2), (6.6, 19.2), (9.4, 18), (6.8, 12.1), (12.2, 12.1)]
    let scale: CGFloat = 24
    let pointer = CGMutablePath()
    pointer.addLines(between: outline.map { CGPoint(x: tip.x + $0.0 * scale, y: tip.y + $0.1 * scale) })
    pointer.closeSubpath()
    ctx.setLineJoin(.round)
    ctx.setLineWidth(28)
    ctx.setStrokeColor(.black)
    ctx.setFillColor(.white)
    ctx.addPath(pointer)
    ctx.drawPath(using: .fillStroke)
}

func png(pixels: Int) -> Data {
    let ctx = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let s = CGFloat(pixels) / 1024
    ctx.translateBy(x: 0, y: CGFloat(pixels))
    ctx.scaleBy(x: s, y: -s)
    draw(ctx)
    return NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!
}

guard CommandLine.arguments.count == 2 else { fatalError("usage: swift icon.swift <output.iconset>") }
let out = URL(fileURLWithPath: CommandLine.arguments[1])
for size in [16, 32, 128, 256, 512] {
    try png(pixels: size).write(to: out.appendingPathComponent("icon_\(size)x\(size).png"))
    try png(pixels: size * 2).write(to: out.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
