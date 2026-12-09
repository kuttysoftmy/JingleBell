import JingleBellCore
import SwiftUI

struct ChristmasTreeOverlayView: View {
    @ObservedObject var controller: JingleBellController

    private var treeSettings: ChristmasTreeSettings { controller.settings.tree }

    var body: some View {
        let size = treeSettings.size.canvasSize
        TimelineView(.animation(minimumInterval: controller.settings.lowPowerMode ? 0.55 : 0.25, paused: !treeSettings.twinklingLights)) { timeline in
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

        let palette: (dark: Color, mid: Color, bright: Color, garland: Color)
        switch treeSettings.design {
        case .classicEvergreen:
            palette = (
                Color(red: 0.05, green: 0.27, blue: 0.15),
                Color(red: 0.09, green: 0.37, blue: 0.21),
                Color(red: 0.13, green: 0.46, blue: 0.26),
                Color(red: 0.96, green: 0.79, blue: 0.30)
            )
        case .frostedPine:
            palette = (
                Color(red: 0.12, green: 0.31, blue: 0.30),
                Color(red: 0.20, green: 0.44, blue: 0.43),
                Color(red: 0.74, green: 0.89, blue: 0.93),
                Color(red: 0.92, green: 0.97, blue: 1.00)
            )
        case .goldenSpruce:
            palette = (
                Color(red: 0.08, green: 0.25, blue: 0.17),
                Color(red: 0.15, green: 0.38, blue: 0.24),
                Color(red: 0.82, green: 0.65, blue: 0.22),
                Color(red: 0.90, green: 0.22, blue: 0.26)
            )
        }

        // Snowy base / skirt under tree
        ctx.fill(
            Path(ellipseIn: CGRect(x: cx - w * 0.42, y: h * 0.87, width: w * 0.84, height: h * 0.10)),
            with: .color(Color.white.opacity(0.28))
        )

        // Trunk with subtle bark highlight
        let trunkRect = CGRect(x: cx - w * 0.075, y: h * 0.78, width: w * 0.15, height: h * 0.14)
        ctx.fill(Path(roundedRect: trunkRect, cornerRadius: 4), with: .color(Color(red: 0.38, green: 0.22, blue: 0.12)))
        ctx.fill(
            Path(roundedRect: CGRect(x: cx - w * 0.03, y: h * 0.79, width: w * 0.035, height: h * 0.12), cornerRadius: 2),
            with: .color(Color(red: 0.50, green: 0.31, blue: 0.18).opacity(0.6))
        )

        // 4 Layered Pine Tiers for fuller silhouette
        let tiers: [(topY: CGFloat, botY: CGFloat, halfW: CGFloat, col: Color)] = [
            (h * 0.52, h * 0.82, w * 0.43, palette.dark),
            (h * 0.37, h * 0.65, w * 0.36, palette.mid),
            (h * 0.23, h * 0.49, w * 0.28, palette.mid),
            (h * 0.11, h * 0.33, w * 0.20, palette.bright)
        ]

        for tier in tiers {
            var p = Path()
            p.move(to: CGPoint(x: cx, y: tier.topY))
            p.addLine(to: CGPoint(x: cx + tier.halfW, y: tier.botY))
            p.addQuadCurve(to: CGPoint(x: cx - tier.halfW, y: tier.botY), control: CGPoint(x: cx, y: tier.botY + 11))
            p.closeSubpath()
            ctx.fill(p, with: .color(tier.col))

            // Subtle frosted branch trim at bottom edge of each tier
            var trim = Path()
            trim.move(to: CGPoint(x: cx - tier.halfW * 0.92, y: tier.botY - 1))
            trim.addQuadCurve(to: CGPoint(x: cx + tier.halfW * 0.92, y: tier.botY - 1), control: CGPoint(x: cx, y: tier.botY + 9))
            ctx.stroke(trim, with: .color(Color.white.opacity(treeSettings.design == .frostedPine ? 0.55 : 0.22)), lineWidth: 2.2)
        }

        // Draping Tinsel Garlands across tiers
        if treeSettings.showOrnaments {
            let garlands: [(left: CGPoint, right: CGPoint, sag: CGFloat)] = [
                (CGPoint(x: cx - w * 0.14, y: h * 0.27), CGPoint(x: cx + w * 0.16, y: h * 0.30), 10),
                (CGPoint(x: cx - w * 0.22, y: h * 0.42), CGPoint(x: cx + w * 0.24, y: h * 0.46), 14),
                (CGPoint(x: cx - w * 0.30, y: h * 0.58), CGPoint(x: cx + w * 0.31, y: h * 0.62), 16),
                (CGPoint(x: cx - w * 0.36, y: h * 0.74), CGPoint(x: cx + w * 0.37, y: h * 0.77), 18)
            ]
            for g in garlands {
                var gp = Path()
                gp.move(to: g.left)
                gp.addQuadCurve(to: g.right, control: CGPoint(x: (g.left.x + g.right.x) * 0.5, y: max(g.left.y, g.right.y) + g.sag))
                ctx.stroke(gp, with: .color(palette.garland.opacity(0.75)), lineWidth: 2.4)
            }
        }

        // Rich Metallic Ornaments (with cap & specular highlight)
        if treeSettings.showOrnaments {
            let baubles: [(x: CGFloat, y: CGFloat, r: CGFloat, col: Color)] = [
                (0.50, 0.24, 4.8, Color(red: 0.86, green: 0.16, blue: 0.22)),
                (0.41, 0.33, 4.4, Color(red: 0.96, green: 0.76, blue: 0.22)),
                (0.59, 0.35, 4.6, Color(red: 0.18, green: 0.52, blue: 0.88)),
                (0.35, 0.46, 5.2, Color(red: 0.92, green: 0.94, blue: 0.98)),
                (0.51, 0.49, 5.4, Color(red: 0.86, green: 0.16, blue: 0.22)),
                (0.64, 0.48, 4.8, Color(red: 0.96, green: 0.76, blue: 0.22)),
                (0.28, 0.62, 5.6, Color(red: 0.96, green: 0.76, blue: 0.22)),
                (0.43, 0.64, 5.2, Color(red: 0.18, green: 0.52, blue: 0.88)),
                (0.57, 0.63, 5.5, Color(red: 0.86, green: 0.16, blue: 0.22)),
                (0.71, 0.65, 5.0, Color(red: 0.92, green: 0.94, blue: 0.98)),
                (0.24, 0.76, 5.4, Color(red: 0.86, green: 0.16, blue: 0.22)),
                (0.39, 0.77, 5.6, Color(red: 0.96, green: 0.76, blue: 0.22)),
                (0.54, 0.78, 5.2, Color(red: 0.92, green: 0.94, blue: 0.98)),
                (0.69, 0.77, 5.5, Color(red: 0.18, green: 0.52, blue: 0.88))
            ]

            for b in baubles {
                let bx = w * b.x
                let by = h * b.y
                // Tiny gold hanger cap
                ctx.fill(Path(CGRect(x: bx - 1.5, y: by - b.r - 2.0, width: 3, height: 2.5)), with: .color(Color(red: 0.94, green: 0.78, blue: 0.28)))
                // Bauble sphere
                ctx.fill(Path(ellipseIn: CGRect(x: bx - b.r, y: by - b.r, width: b.r * 2, height: b.r * 2)), with: .color(b.col))
                // Glossy specular shine
                ctx.fill(
                    Path(ellipseIn: CGRect(x: bx - b.r * 0.45, y: by - b.r * 0.50, width: b.r * 0.52, height: b.r * 0.42)),
                    with: .color(Color.white.opacity(0.65))
                )
            }
        }

        // Twinkling Fairy Bulbs
        if treeSettings.twinklingLights {
            let bulbs: [(CGFloat, CGFloat, Color)] = [
                (0.46, 0.21, .yellow), (0.55, 0.27, .red),
                (0.38, 0.36, .cyan), (0.50, 0.39, .yellow), (0.61, 0.41, .orange),
                (0.32, 0.52, .yellow), (0.45, 0.55, .red), (0.59, 0.54, .cyan), (0.68, 0.57, .yellow),
                (0.26, 0.69, .cyan), (0.37, 0.71, .yellow), (0.49, 0.70, .orange), (0.63, 0.72, .red), (0.75, 0.71, .yellow)
            ]

            for (idx, pt) in bulbs.enumerated() {
                let lx = w * pt.0
                let ly = h * pt.1
                let pulse = 0.40 + 0.60 * sin(time * 3.1 + Double(idx) * 1.15)
                ctx.fill(
                    Path(ellipseIn: CGRect(x: lx - 8, y: ly - 8, width: 16, height: 16)),
                    with: .color(pt.2.opacity(pulse * 0.42))
                )
                ctx.fill(
                    Path(ellipseIn: CGRect(x: lx - 2.6, y: ly - 2.6, width: 5.2, height: 5.2)),
                    with: .color(Color.white.opacity(0.65 + pulse * 0.35))
                )
            }
        }

        // Rich Wrapped Gift Boxes Underneath
        if treeSettings.showGiftBoxes {
            // Gift 1 (Crimson + Gold bow)
            drawGiftBox(
                ctx: &ctx,
                rect: CGRect(x: cx - w * 0.33, y: h * 0.82, width: w * 0.19, height: h * 0.12),
                boxColor: Color(red: 0.78, green: 0.14, blue: 0.18),
                ribbonColor: Color(red: 0.96, green: 0.80, blue: 0.28)
            )
            // Gift 2 (Ivory/Cream + Festive Red bow)
            drawGiftBox(
                ctx: &ctx,
                rect: CGRect(x: cx - w * 0.11, y: h * 0.85, width: w * 0.16, height: h * 0.10),
                boxColor: Color(red: 0.96, green: 0.93, blue: 0.85),
                ribbonColor: Color(red: 0.78, green: 0.16, blue: 0.22)
            )
            // Gift 3 (Royal Blue + Silver bow)
            drawGiftBox(
                ctx: &ctx,
                rect: CGRect(x: cx + w * 0.12, y: h * 0.83, width: w * 0.19, height: h * 0.11),
                boxColor: Color(red: 0.14, green: 0.40, blue: 0.74),
                ribbonColor: Color(red: 0.92, green: 0.95, blue: 0.99)
            )
        }

        // Glowing Star Topper
        if treeSettings.showStar {
            let starCenter = CGPoint(x: cx, y: h * 0.095)
            let glow = 0.5 + 0.5 * sin(time * 2.2)
            ctx.fill(
                Path(ellipseIn: CGRect(x: starCenter.x - 19, y: starCenter.y - 19, width: 38, height: 38)),
                with: .color(Color.yellow.opacity(0.20 + glow * 0.22))
            )
            let outerStar = makeStarPath(center: starCenter, points: 5, outerRadius: 12.5, innerRadius: 5.5)
            ctx.fill(outerStar, with: .color(Color(red: 1.0, green: 0.82, blue: 0.20)))
            let innerStar = makeStarPath(center: starCenter, points: 5, outerRadius: 6.5, innerRadius: 3.0)
            ctx.fill(innerStar, with: .color(Color(red: 1.0, green: 0.96, blue: 0.75)))
        }
    }

    private func drawGiftBox(ctx: inout GraphicsContext, rect: CGRect, boxColor: Color, ribbonColor: Color) {
        // Soft ground shadow
        ctx.fill(
            Path(ellipseIn: CGRect(x: rect.minX - 2, y: rect.maxY - 2, width: rect.width + 4, height: 5)),
            with: .color(.black.opacity(0.24))
        )
        // Box body
        ctx.fill(Path(roundedRect: rect, cornerRadius: 3), with: .color(boxColor))
        // Lid overhang
        let lid = CGRect(x: rect.minX - 1.5, y: rect.minY, width: rect.width + 3, height: max(4, rect.height * 0.26))
        ctx.fill(Path(roundedRect: lid, cornerRadius: 2), with: .color(boxColor.opacity(0.95)))
        ctx.stroke(Path(roundedRect: lid, cornerRadius: 2), with: .color(.black.opacity(0.14)), lineWidth: 0.8)

        // Vertical & horizontal ribbons
        ctx.fill(Path(CGRect(x: rect.midX - 2.2, y: rect.minY, width: 4.4, height: rect.height)), with: .color(ribbonColor))
        ctx.fill(Path(CGRect(x: rect.minX, y: rect.midY - 1.6, width: rect.width, height: 3.2)), with: .color(ribbonColor))

        // Ribbon bow loops
        ctx.stroke(
            Path(ellipseIn: CGRect(x: rect.midX - 7.5, y: rect.minY - 5, width: 7, height: 5)),
            with: .color(ribbonColor),
            lineWidth: 2
        )
        ctx.stroke(
            Path(ellipseIn: CGRect(x: rect.midX + 0.5, y: rect.minY - 5, width: 7, height: 5)),
            with: .color(ribbonColor),
            lineWidth: 2
        )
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
