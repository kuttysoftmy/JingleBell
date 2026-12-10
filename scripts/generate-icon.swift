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

    // Deep evergreen to midnight forest gradient
    let grad = NSGradient(colors: [
        NSColor(red: 0.094, green: 0.349, blue: 0.220, alpha: 1.0),
        NSColor(red: 0.047, green: 0.176, blue: 0.114, alpha: 1.0)
    ])!
    grad.draw(in: path, angle: -90)

    NSColor(red: 0.945, green: 0.761, blue: 0.302, alpha: 0.65).setStroke()
    path.lineWidth = max(1.0, s * 0.024)
    path.stroke()

    if let ctx = NSGraphicsContext.current?.cgContext {
        ctx.saveGState()
        path.addClip()

        // Warm starlight halo behind upper tree
        if let glow = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [
                NSColor(calibratedRed: 0.98, green: 0.84, blue: 0.38, alpha: 0.28).cgColor,
                NSColor(calibratedRed: 0.98, green: 0.84, blue: 0.38, alpha: 0.0).cgColor
            ] as CFArray,
            locations: [0.0, 1.0]
        ) {
            ctx.drawRadialGradient(
                glow,
                startCenter: CGPoint(x: s * 0.50, y: s * 0.72),
                startRadius: 0,
                endCenter: CGPoint(x: s * 0.50, y: s * 0.72),
                endRadius: s * 0.38,
                options: []
            )
        }

        // Trunk
        let trunkPath = NSBezierPath(
            roundedRect: NSRect(x: s * 0.445, y: s * 0.175, width: s * 0.11, height: s * 0.105),
            xRadius: s * 0.02,
            yRadius: s * 0.02
        )
        NSColor(calibratedRed: 0.47, green: 0.29, blue: 0.16, alpha: 1.0).setFill()
        trunkPath.fill()

        // Three layered pine tiers (bottom to top)
        let pineGrad = NSGradient(colors: [
            NSColor(calibratedRed: 0.19, green: 0.67, blue: 0.40, alpha: 1.0),
            NSColor(calibratedRed: 0.08, green: 0.39, blue: 0.22, alpha: 1.0)
        ])!
        let tiers: [(apexY: CGFloat, baseY: CGFloat, halfW: CGFloat)] = [
            (0.54, 0.25, 0.285),
            (0.67, 0.41, 0.225),
            (0.79, 0.56, 0.160)
        ]
        for (idx, tier) in tiers.enumerated() {
            let tri = NSBezierPath()
            tri.move(to: CGPoint(x: s * 0.50, y: s * tier.apexY))
            tri.line(to: CGPoint(x: s * (0.50 + tier.halfW), y: s * tier.baseY))
            tri.line(to: CGPoint(x: s * (0.50 - tier.halfW), y: s * tier.baseY))
            tri.close()
            tri.lineJoinStyle = .round
            pineGrad.draw(in: tri, angle: -90)

            // Subtle shadow below upper tiers onto the tier beneath
            if idx > 0 && s >= 32 {
                ctx.saveGState()
                tri.addClip()
                NSColor(calibratedRed: 0.02, green: 0.14, blue: 0.08, alpha: 0.22).setFill()
                NSBezierPath(rect: NSRect(x: 0, y: s * (tier.baseY - 0.005), width: s, height: s * 0.024)).fill()
                ctx.restoreGState()
            }
        }

        // Warm gold 5-point star on top
        let star = NSBezierPath()
        let starCenter = CGPoint(x: s * 0.50, y: s * 0.805)
        let outerR = s * 0.085
        let innerR = s * 0.037
        for i in 0..<10 {
            let angle = (CGFloat(i) * .pi / 5.0) + (.pi / 2.0)
            let r = i.isMultiple(of: 2) ? outerR : innerR
            let pt = CGPoint(x: starCenter.x + cos(angle) * r, y: starCenter.y + sin(angle) * r)
            if i == 0 { star.move(to: pt) } else { star.line(to: pt) }
        }
        star.close()
        let starGrad = NSGradient(colors: [
            NSColor(calibratedRed: 1.00, green: 0.91, blue: 0.45, alpha: 1.0),
            NSColor(calibratedRed: 0.91, green: 0.67, blue: 0.14, alpha: 1.0)
        ])!
        starGrad.draw(in: star, angle: -90)

        // Festive ornaments (clean subset at 32px, full set at 64px+)
        if s >= 64 {
            let r = s * 0.030
            let red = NSColor(calibratedRed: 0.90, green: 0.18, blue: 0.24, alpha: 1.0).cgColor
            let gold = NSColor(calibratedRed: 0.98, green: 0.80, blue: 0.28, alpha: 1.0).cgColor
            let pearl = NSColor(calibratedRed: 0.98, green: 0.96, blue: 0.90, alpha: 1.0).cgColor
            let ornaments: [(CGFloat, CGFloat, CGColor)] = [
                (0.45, 0.62, red),
                (0.55, 0.60, gold),
                (0.40, 0.48, gold),
                (0.51, 0.46, red),
                (0.60, 0.49, pearl),
                (0.36, 0.32, red),
                (0.47, 0.31, pearl),
                (0.57, 0.34, gold),
                (0.64, 0.30, red)
            ]
            for (ox, oy, col) in ornaments {
                ctx.setFillColor(col)
                ctx.fillEllipse(in: CGRect(x: s * ox - r, y: s * oy - r, width: r * 2, height: r * 2))
            }
        }

        // Subtle falling snow sparkles on left & lower-right
        if s >= 64 {
            ctx.setFillColor(NSColor(calibratedWhite: 1.0, alpha: 0.85).cgColor)
            let flakes: [(CGFloat, CGFloat, CGFloat)] = [
                (0.21, 0.77, 0.015),
                (0.26, 0.61, 0.011),
                (0.17, 0.43, 0.013),
                (0.81, 0.43, 0.014),
                (0.79, 0.24, 0.011),
                (0.24, 0.22, 0.012)
            ]
            for (fx, fy, fr) in flakes {
                let rad = s * fr
                ctx.fillEllipse(in: CGRect(x: s * fx - rad, y: s * fy - rad, width: rad * 2, height: rad * 2))
            }
        }

        ctx.restoreGState()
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
