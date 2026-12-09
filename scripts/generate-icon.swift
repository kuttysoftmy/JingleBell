#!/usr/bin/env swift
import AppKit
import Foundation

func renderIcon(size: Int, outputURL: URL) throws {
    let s = CGFloat(size)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: s, height: s)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    let rect = NSRect(x: 0, y: 0, width: s, height: s)
    let bgRect = rect.insetBy(dx: s * 0.06, dy: s * 0.06)
    let path = NSBezierPath(roundedRect: bgRect, xRadius: s * 0.22, yRadius: s * 0.22)

    // Deep evergreen to forest gradient
    let grad = NSGradient(colors: [
        NSColor(red: 0.094, green: 0.349, blue: 0.220, alpha: 1.0),
        NSColor(red: 0.055, green: 0.204, blue: 0.129, alpha: 1.0)
    ])!
    grad.draw(in: path, angle: -90)

    NSColor(red: 0.945, green: 0.761, blue: 0.302, alpha: 0.65).setStroke()
    path.lineWidth = max(1.0, s * 0.024)
    path.stroke()

    // Warm gold bell symbol
    if let bell = NSImage(systemSymbolName: "bell.fill", accessibilityDescription: nil) {
        let cfg = NSImage.SymbolConfiguration(pointSize: s * 0.44, weight: .semibold)
            .applying(NSImage.SymbolConfiguration(paletteColors: [NSColor(red: 0.96, green: 0.80, blue: 0.34, alpha: 1.0)]))
        if let styled = bell.withSymbolConfiguration(cfg) {
            let sz = styled.size
            let drawRect = NSRect(x: (s - sz.width) / 2, y: (s - sz.height) / 2 - s * 0.03, width: sz.width, height: sz.height)
            styled.draw(in: drawRect, from: .zero, operation: .sourceOver, fraction: 1.0)
        }
    }

    // Festive red holly berry dot at top
    if let ctx = NSGraphicsContext.current?.cgContext {
        ctx.setFillColor(NSColor(calibratedRed: 0.84, green: 0.16, blue: 0.22, alpha: 1.0).cgColor)
        ctx.fillEllipse(in: CGRect(x: s * 0.64, y: s * 0.66, width: s * 0.14, height: s * 0.14))
    }

    NSGraphicsContext.restoreGraphicsState()

    guard let png = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "JingleBellIcon", code: 1)
    }
    try png.write(to: outputURL)
}

guard CommandLine.arguments.count > 1 else {
    fputs("Usage: generate-icon.swift <iconset_dir>\n", stderr)
    exit(1)
}

let iconsetURL = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: iconsetURL, withIntermediateDirectories: true)

let specs: [(Int, String)] = [
    (16, "icon_16x16.png"), (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"), (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"), (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"), (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"), (1024, "icon_512x512@2x.png")
]

for (px, name) in specs {
    try renderIcon(size: px, outputURL: iconsetURL.appendingPathComponent(name))
}

print("Generated JingleBell iconset at \(iconsetURL.path)")
