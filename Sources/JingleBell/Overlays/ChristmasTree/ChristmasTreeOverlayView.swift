import JingleBellCore
import SwiftUI

struct ChristmasTreeOverlayView: View {
    @ObservedObject var controller: JingleBellController

    private var treeSettings: ChristmasTreeSettings { controller.settings.tree }

    var body: some View {
        let size = treeSettings.size.canvasSize
        TimelineView(.animation(minimumInterval: controller.settings.lowPowerMode ? 0.6 : 0.35, paused: !treeSettings.twinklingLights)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas { ctx, canvasSize in
                drawTree(ctx: &ctx, size: canvasSize, time: t)
            }
            .frame(width: size.width, height: size.height)
            .overlay(alignment: .top) {
                if controller.isRepositionMode {
                    Text("Drag Tree")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.black.opacity(0.65))
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                        .padding(.top, 4)
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 14)
                .stroke(controller.isRepositionMode ? Color.yellow.opacity(0.8) : .clear, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
        )
    }

    private func drawTree(ctx: inout GraphicsContext, size: CGSize, time: Double) {
        let w = size.width
        let h = size.height
        let cx = w / 2.0

        let foliageColors: (Color, Color, Color)
        switch treeSettings.design {
        case .classicEvergreen:
            foliageColors = (
                Color(red: 0.08, green: 0.34, blue: 0.20),
                Color(red: 0.11, green: 0.42, blue: 0.24),
                Color(red: 0.14, green: 0.49, blue: 0.29)
            )
        case .frostedPine:
            foliageColors = (
                Color(red: 0.16, green: 0.38, blue: 0.36),
                Color(red: 0.24, green: 0.48, blue: 0.46),
                Color(red: 0.68, green: 0.84, blue: 0.88)
            )
        case .goldenSpruce:
            foliageColors = (
                Color(red: 0.10, green: 0.30, blue: 0.22),
                Color(red: 0.18, green: 0.42, blue: 0.28),
                Color(red: 0.78, green: 0.62, blue: 0.22)
            )
        }

        // Trunk
        let trunkRect = CGRect(x: cx - w * 0.07, y: h * 0.79, width: w * 0.14, height: h * 0.13)
        ctx.fill(Path(roundedRect: trunkRect, cornerRadius: 4), with: .color(Color(red: 0.42, green: 0.25, blue: 0.14)))

        // 3 Tiered foliage triangles
        let tiers: [(topY: CGFloat, botY: CGFloat, halfW: CGFloat, col: Color)] = [
            (h * 0.43, h * 0.82, w * 0.40, foliageColors.0),
            (h * 0.26, h * 0.62, w * 0.32, foliageColors.1),
            (h * 0.12, h * 0.42, w * 0.22, foliageColors.2)
        ]

        for tier in tiers {
            var p = Path()
            p.move(to: CGPoint(x: cx, y: tier.topY))
            p.addLine(to: CGPoint(x: cx + tier.halfW, y: tier.botY))
            p.addQuadCurve(to: CGPoint(x: cx - tier.halfW, y: tier.botY), control: CGPoint(x: cx, y: tier.botY + 10))
            p.closeSubpath()
            ctx.fill(p, with: .color(tier.col))
        }

        // Gift boxes under tree
        if treeSettings.showGiftBoxes {
            let box1 = CGRect(x: cx - w * 0.30, y: h * 0.83, width: w * 0.18, height: h * 0.11)
            ctx.fill(Path(roundedRect: box1, cornerRadius: 3), with: .color(Color(red: 0.80, green: 0.16, blue: 0.20)))
            ctx.fill(Path(CGRect(x: box1.midX - 2, y: box1.minY, width: 4, height: box1.height)), with: .color(.yellow))

            let box2 = CGRect(x: cx + w * 0.12, y: h * 0.85, width: w * 0.16, height: h * 0.09)
            ctx.fill(Path(roundedRect: box2, cornerRadius: 3), with: .color(Color(red: 0.18, green: 0.45, blue: 0.78)))
            ctx.fill(Path(CGRect(x: box2.midX - 2, y: box2.minY, width: 4, height: box2.height)), with: .color(.white))
        }

        // Ornaments & twinkling lights
        let lightPoints: [(CGFloat, CGFloat, Color)] = [
            (0.50, 0.24, .red), (0.43, 0.32, .yellow), (0.58, 0.34, .cyan),
            (0.38, 0.46, .orange), (0.50, 0.48, .red), (0.62, 0.49, .yellow),
            (0.30, 0.64, .cyan), (0.44, 0.66, .yellow), (0.58, 0.65, .red),
            (0.70, 0.68, .orange), (0.36, 0.75, .red), (0.52, 0.77, .cyan), (0.65, 0.76, .yellow)
        ]

        for (idx, pt) in lightPoints.enumerated() {
            let lx = w * pt.0
            let ly = h * pt.1
            if treeSettings.showOrnaments {
                ctx.fill(Path(ellipseIn: CGRect(x: lx - 4, y: ly - 4, width: 8, height: 8)), with: .color(pt.2.opacity(0.9)))
            }
            if treeSettings.twinklingLights {
                let pulse = 0.45 + 0.55 * sin(time * 2.8 + Double(idx) * 1.1)
                ctx.fill(
                    Path(ellipseIn: CGRect(x: lx - 7, y: ly - 7, width: 14, height: 14)),
                    with: .color(pt.2.opacity(pulse * 0.35))
                )
            }
        }

        // Glowing Star on top
        if treeSettings.showStar {
            let starCenter = CGPoint(x: cx, y: h * 0.10)
            let glow = 0.5 + 0.5 * sin(time * 2.0)
            ctx.fill(
                Path(ellipseIn: CGRect(x: starCenter.x - 16, y: starCenter.y - 16, width: 32, height: 32)),
                with: .color(Color.yellow.opacity(0.22 + glow * 0.20))
            )
            let starPath = makeStarPath(center: starCenter, points: 5, outerRadius: 11, innerRadius: 5)
            ctx.fill(starPath, with: .color(Color(red: 1.0, green: 0.85, blue: 0.25)))
        }
    }

    private func makeStarPath(center: CGPoint, points: Int, outerRadius: CGFloat, innerRadius: CGFloat) -> Path {
        var path = Path()
        let angleIncrement = .pi / CGFloat(points)
        var angle = -CGFloat.pi / 2
        for i in 0..<(points * 2) {
            let r = (i % 2 == 0) ? outerRadius : innerRadius
            let pt = CGPoint(x: center.x + cos(angle) * r, y: center.y + sin(angle) * r)
            if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
            angle += angleIncrement
        }
        path.closeSubpath()
        return path
    }
}
