import AppKit
import JingleBellCore
import SwiftUI

enum ChristmasTheme {
    static let background = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 0.055, green: 0.094, blue: 0.071, alpha: 1.0)
            : NSColor(red: 0.984, green: 0.969, blue: 0.933, alpha: 1.0)
    })

    static let cardSurface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 0.090, green: 0.145, blue: 0.114, alpha: 1.0)
            : NSColor(red: 1.000, green: 0.996, blue: 0.984, alpha: 1.0)
    })

    static let subtleSurface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 0.125, green: 0.192, blue: 0.153, alpha: 1.0)
            : NSColor(red: 0.945, green: 0.922, blue: 0.875, alpha: 1.0)
    })

    static let evergreen = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 0.247, green: 0.616, blue: 0.420, alpha: 1.0)
            : NSColor(red: 0.094, green: 0.349, blue: 0.220, alpha: 1.0)
    })

    static let warmGold = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 0.945, green: 0.761, blue: 0.302, alpha: 1.0)
            : NSColor(red: 0.757, green: 0.541, blue: 0.118, alpha: 1.0)
    })

    static let festiveRed = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 0.890, green: 0.306, blue: 0.333, alpha: 1.0)
            : NSColor(red: 0.761, green: 0.165, blue: 0.204, alpha: 1.0)
    })

    static let cardBorder = Color.primary.opacity(0.08)

    static func colorScheme(for mode: AppearancePreference) -> ColorScheme? {
        switch mode {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

struct FestiveCard<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(ChristmasTheme.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(ChristmasTheme.cardBorder, lineWidth: 1)
            )
    }
}

struct FestiveSectionHeader: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let tint: Color
    var toggleBinding: Binding<Bool>? = nil

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 44, height: 44)
                .background(tint.opacity(0.14))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.title2.weight(.semibold))
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if let toggleBinding {
                Toggle("", isOn: toggleBinding)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .tint(ChristmasTheme.evergreen)
            }
        }
    }
}

struct LabeledSliderRow: View {
    let title: String
    let valueLabel: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var onCommit: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Text(title)
            Spacer()
            Slider(value: $value, in: range, onEditingChanged: { editing in
                if !editing { onCommit() }
            })
            .frame(width: 210)
            .tint(ChristmasTheme.evergreen)

            Text(valueLabel)
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 52, alignment: .trailing)
        }
    }
}

/// Renders distinct monochrome template icons for the macOS menu bar so JingleBell
/// is immediately distinguishable from CareBell.
@MainActor
enum JingleBellMenuBarIcon {
    private static let activeImage = render(enabled: true)
    private static let pausedImage = render(enabled: false)

    static func image(enabled: Bool) -> NSImage {
        enabled ? activeImage : pausedImage
    }

    private static func render(enabled: Bool) -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let img = NSImage(size: size, flipped: false) { _ in
            NSColor.black.setFill()
            NSColor.black.setStroke()

            // Top 5-point star
            let star = starPath(center: CGPoint(x: 9.0, y: 15.4), outerRadius: 1.85, innerRadius: 0.78)
            star.fill()

            // Three evergreen pine tiers
            let tiers: [(apexY: CGFloat, baseY: CGFloat, halfW: CGFloat)] = [
                (14.1, 10.3, 3.3),
                (11.6, 7.1, 4.7),
                (8.5, 3.7, 6.2)
            ]
            for tier in tiers {
                let path = NSBezierPath()
                path.move(to: CGPoint(x: 9.0, y: tier.apexY))
                path.line(to: CGPoint(x: 9.0 + tier.halfW, y: tier.baseY))
                path.line(to: CGPoint(x: 9.0 - tier.halfW, y: tier.baseY))
                path.close()
                path.lineJoinStyle = .round
                path.fill()
            }

            // Trunk
            NSBezierPath(
                roundedRect: NSRect(x: 7.75, y: 1.4, width: 2.5, height: 2.4),
                xRadius: 0.5,
                yRadius: 0.5
            ).fill()

            if !enabled {
                // Cut out a clean halo then draw diagonal slash matching SF Symbol style
                NSGraphicsContext.saveGraphicsState()
                let slash = NSBezierPath()
                slash.move(to: CGPoint(x: 3.1, y: 2.4))
                slash.line(to: CGPoint(x: 14.9, y: 15.2))
                slash.lineCapStyle = .round

                NSGraphicsContext.current?.compositingOperation = .destinationOut
                slash.lineWidth = 2.9
                slash.stroke()

                NSGraphicsContext.current?.compositingOperation = .sourceOver
                slash.lineWidth = 1.4
                slash.stroke()
                NSGraphicsContext.restoreGraphicsState()
            }
            return true
        }
        img.isTemplate = true
        return img
    }

    private static func starPath(center: CGPoint, outerRadius: CGFloat, innerRadius: CGFloat) -> NSBezierPath {
        let path = NSBezierPath()
        for i in 0..<10 {
            let angle = (CGFloat(i) * .pi / 5.0) + (.pi / 2.0)
            let radius = i.isMultiple(of: 2) ? outerRadius : innerRadius
            let pt = CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
            if i == 0 {
                path.move(to: pt)
            } else {
                path.line(to: pt)
            }
        }
        path.close()
        return path
    }
}

/// Festive Christmas tree emblem used in the popover header and dashboard hero card.
struct JingleBellEmblemView: View {
    let size: CGFloat
    var isEnabled: Bool = true

    var body: some View {
        let cornerRadius = size >= 44 ? 14.0 : 8.0
        Canvas { ctx, canvasSize in
            let w = canvasSize.width
            let h = canvasSize.height

            let treeColor = isEnabled ? ChristmasTheme.evergreen : Color.secondary.opacity(0.6)
            let starColor = isEnabled ? ChristmasTheme.warmGold : Color.secondary.opacity(0.55)
            let redOrnament = isEnabled ? ChristmasTheme.festiveRed : Color.secondary.opacity(0.45)

            // Trunk
            let trunkRect = CGRect(x: w * 0.43, y: h * 0.76, width: w * 0.14, height: h * 0.12)
            ctx.fill(Path(roundedRect: trunkRect, cornerRadius: w * 0.03), with: .color(Color(red: 0.45, green: 0.28, blue: 0.16).opacity(isEnabled ? 1 : 0.45)))

            // 3 layered pine tiers (SwiftUI Canvas has top-left origin)
            let tiers: [(topY: CGFloat, botY: CGFloat, halfW: CGFloat)] = [
                (0.46, 0.78, 0.34),
                (0.32, 0.60, 0.27),
                (0.20, 0.44, 0.19)
            ]
            for tier in tiers {
                var p = Path()
                p.move(to: CGPoint(x: w * 0.5, y: h * tier.topY))
                p.addLine(to: CGPoint(x: w * (0.5 + tier.halfW), y: h * tier.botY))
                p.addLine(to: CGPoint(x: w * (0.5 - tier.halfW), y: h * tier.botY))
                p.closeSubpath()
                ctx.fill(p, with: .color(treeColor))
            }

            // Star on top
            var star = Path()
            let cx = w * 0.5
            let cy = h * 0.16
            let outer = w * 0.095
            let inner = w * 0.042
            for i in 0..<10 {
                let angle = (CGFloat(i) * .pi / 5.0) - (.pi / 2.0)
                let r = i.isMultiple(of: 2) ? outer : inner
                let pt = CGPoint(x: cx + cos(angle) * r, y: cy + sin(angle) * r)
                if i == 0 { star.move(to: pt) } else { star.addLine(to: pt) }
            }
            star.closeSubpath()
            ctx.fill(star, with: .color(starColor))

            // Ornaments
            let dotR = w * 0.052
            let ornaments: [(CGFloat, CGFloat, Color)] = [
                (0.44, 0.50, redOrnament),
                (0.57, 0.54, starColor),
                (0.38, 0.70, starColor),
                (0.52, 0.68, redOrnament),
                (0.62, 0.72, redOrnament)
            ]
            for (ox, oy, col) in ornaments {
                let rect = CGRect(x: w * ox - dotR, y: h * oy - dotR, width: dotR * 2, height: dotR * 2)
                ctx.fill(Path(ellipseIn: rect), with: .color(col))
            }
        }
        .frame(width: size, height: size)
        .background(ChristmasTheme.evergreen.opacity(isEnabled ? 0.16 : 0.08))
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}
