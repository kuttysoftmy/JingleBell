import AppKit
import JingleBellCore
import SwiftUI

struct SantaHatOverlayView: View {
    let settings: SantaHatSettings

    var body: some View {
        HStack(spacing: 14 * settings.hatScale) {
            ForEach(0..<settings.hatCountAlongDock, id: \.self) { idx in
                SantaHatGraphic(scale: settings.hatScale, tiltDegrees: idx.isMultiple(of: 2) ? -8 : 8)
            }
        }
        .padding(.horizontal, 12)
        .allowsHitTesting(false)
    }
}

struct SantaHatGraphic: View {
    let scale: Double
    let tiltDegrees: Double

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let red = Color(red: 0.84, green: 0.13, blue: 0.18)

            // Red velvet cone
            var cone = Path()
            cone.move(to: CGPoint(x: w * 0.16, y: h * 0.72))
            cone.addQuadCurve(to: CGPoint(x: w * 0.68, y: h * 0.12), control: CGPoint(x: w * 0.35, y: h * 0.18))
            cone.addQuadCurve(to: CGPoint(x: w * 0.84, y: h * 0.72), control: CGPoint(x: w * 0.75, y: h * 0.45))
            cone.closeSubpath()
            ctx.fill(cone, with: .color(red))

            // White fluffy cuff
            ctx.fill(
                Path(roundedRect: CGRect(x: w * 0.08, y: h * 0.66, width: w * 0.84, height: h * 0.24), cornerRadius: h * 0.12),
                with: .color(.white)
            )
            // White pom-pom
            ctx.fill(
                Path(ellipseIn: CGRect(x: w * 0.62, y: h * 0.04, width: w * 0.24, height: w * 0.24)),
                with: .color(.white)
            )
        }
        .frame(width: 44 * scale, height: 38 * scale)
        .rotationEffect(.degrees(tiltDegrees))
        .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
    }
}

@MainActor
enum SantaHatDockIconComposer {
    private static var originalIcon: NSImage?

    static func apply(enabled: Bool) {
        if originalIcon == nil {
            originalIcon = NSApp.applicationIconImage?.copy() as? NSImage
        }
        guard let base = originalIcon else { return }
        guard enabled else {
            NSApp.applicationIconImage = base
            return
        }

        let size = NSSize(width: 256, height: 256)
        let composed = NSImage(size: size)
        composed.lockFocus()
        base.draw(in: NSRect(origin: .zero, size: size))

        // Draw festive Santa Hat tilted on top-right corner of JingleBell's own Dock icon
        if let ctx = NSGraphicsContext.current?.cgContext {
            ctx.saveGState()
            ctx.translateBy(x: 162, y: 175)
            ctx.rotate(by: -0.22)

            let cone = CGMutablePath()
            cone.move(to: CGPoint(x: -55, y: -15))
            cone.addQuadCurve(to: CGPoint(x: 24, y: 58), control: CGPoint(x: -25, y: 48))
            cone.addQuadCurve(to: CGPoint(x: 52, y: -15), control: CGPoint(x: 42, y: 20))
            cone.closeSubpath()
            ctx.setFillColor(NSColor(calibratedRed: 0.85, green: 0.12, blue: 0.18, alpha: 1.0).cgColor)
            ctx.addPath(cone)
            ctx.fillPath()

            ctx.setFillColor(NSColor.white.cgColor)
            let cuff = CGPath(roundedRect: CGRect(x: -64, y: -26, width: 126, height: 26), cornerWidth: 13, cornerHeight: 13, transform: nil)
            ctx.addPath(cuff)
            ctx.fillPath()

            ctx.fillEllipse(in: CGRect(x: 16, y: 46, width: 26, height: 26))
            ctx.restoreGState()
        }

        composed.unlockFocus()
        NSApp.applicationIconImage = composed
    }
}
