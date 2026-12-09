import JingleBellCore
import SwiftUI

struct AnimalsOverlayView: View {
    @ObservedObject var controller: JingleBellController
    @State private var sim = AnimalSimulationEngine()
    @State private var lastTick: Date = .now

    var body: some View {
        let active = controller.settings.masterOverlayEnabled
            && controller.settings.animals.isEnabled
            && !controller.settings.animals.enabledAnimals.isEmpty

        if active {
            GeometryReader { geo in
                TimelineView(.animation(minimumInterval: controller.settings.effectiveQuality.frameInterval, paused: !active)) { timeline in
                    Canvas { ctx, size in
                        for actor in sim.actors {
                            drawAnimal(ctx: &ctx, actor: actor, groundY: size.height - 14)
                        }
                    }
                    .onChange(of: timeline.date) { newDate in
                        let dt = newDate.timeIntervalSince(lastTick)
                        lastTick = newDate
                        let hopped = sim.step(dt: dt, boundsWidth: geo.size.width, settings: controller.settings.animals)
                        if hopped {
                            controller.soundEngine.playEffect(.snowFootsteps, settings: controller.settings.sounds)
                        }
                    }
                    .onAppear {
                        lastTick = Date()
                        sim.syncRoster(with: controller.settings.animals, boundsWidth: geo.size.width)
                    }
                    .onChange(of: controller.settings.animals) { newVal in
                        sim.syncRoster(with: newVal, boundsWidth: geo.size.width)
                    }
                }
            }
            .allowsHitTesting(false)
        }
    }

    private func drawAnimal(ctx: inout GraphicsContext, actor: AnimalActor, groundY: CGFloat) {
        var c = ctx
        let y = groundY - actor.yJumpOffset
        c.translateBy(x: actor.x, y: y)
        if !actor.facingRight {
            c.scaleBy(x: -1, y: 1)
        }

        // Subtle soft shadow on ground
        let shadowWidth: CGFloat = actor.kind == .polarBear ? 44 : 30
        c.fill(
            Path(ellipseIn: CGRect(x: -shadowWidth / 2, y: actor.yJumpOffset - 3, width: shadowWidth, height: 6)),
            with: .color(.black.opacity(0.22))
        )

        let legSwing = actor.state == .idle ? 0.0 : sin(actor.phase) * 5.0

        switch actor.kind {
        case .deer:
            drawDeer(ctx: &c, legSwing: legSwing, bob: actor.state == .idle ? sin(actor.phase) * 1.2 : 0)
        case .rabbit:
            drawRabbit(ctx: &c, phase: actor.phase, isIdle: actor.state == .idle)
        case .fox:
            drawFox(ctx: &c, legSwing: legSwing, phase: actor.phase)
        case .penguin:
            drawPenguin(ctx: &c, waddle: actor.state == .idle ? 0 : sin(actor.phase) * 0.14)
        case .polarBear:
            drawPolarBear(ctx: &c, legSwing: legSwing * 0.7)
        }
    }

    private func drawDeer(ctx: inout GraphicsContext, legSwing: CGFloat, bob: CGFloat) {
        let coat = Color(red: 0.62, green: 0.40, blue: 0.24)
        let belly = Color(red: 0.88, green: 0.78, blue: 0.66)
        // Legs
        for (lx, dir) in [(-10.0, 1.0), (-5.0, -1.0), (8.0, -1.0), (12.0, 1.0)] {
            var leg = Path()
            leg.move(to: CGPoint(x: lx, y: -16))
            leg.addLine(to: CGPoint(x: lx + legSwing * dir, y: 0))
            ctx.stroke(leg, with: .color(coat), lineWidth: 3.2)
        }
        // Body
        ctx.fill(Path(roundedRect: CGRect(x: -16, y: -28, width: 32, height: 15), cornerRadius: 7), with: .color(coat))
        ctx.fill(Path(ellipseIn: CGRect(x: -10, y: -21, width: 20, height: 7)), with: .color(belly))
        // White tail
        ctx.fill(Path(ellipseIn: CGRect(x: -19, y: -28, width: 6, height: 6)), with: .color(.white))
        // Neck & head
        ctx.fill(Path(roundedRect: CGRect(x: 10, y: -38 + bob, width: 8, height: 16), cornerRadius: 4), with: .color(coat))
        ctx.fill(Path(ellipseIn: CGRect(x: 11, y: -44 + bob, width: 14, height: 10)), with: .color(coat))
        // Cute Rudolph red nose & eye
        ctx.fill(Path(ellipseIn: CGRect(x: 23, y: -41 + bob, width: 4, height: 4)), with: .color(Color(red: 0.85, green: 0.18, blue: 0.18)))
        ctx.fill(Path(ellipseIn: CGRect(x: 18, y: -42 + bob, width: 2.3, height: 2.3)), with: .color(.black))
        // Antlers
        var antlers = Path()
        antlers.move(to: CGPoint(x: 14, y: -44 + bob))
        antlers.addLine(to: CGPoint(x: 11, y: -55 + bob))
        antlers.move(to: CGPoint(x: 12.5, y: -50 + bob))
        antlers.addLine(to: CGPoint(x: 16, y: -53 + bob))
        ctx.stroke(antlers, with: .color(Color(red: 0.42, green: 0.28, blue: 0.16)), lineWidth: 2)
    }

    private func drawRabbit(ctx: inout GraphicsContext, phase: Double, isIdle: Bool) {
        let fur = Color(red: 0.96, green: 0.96, blue: 0.98)
        let earTilt = isIdle ? sin(phase * 1.8) * 1.5 : 0
        // Fluffy tail
        ctx.fill(Path(ellipseIn: CGRect(x: -14, y: -12, width: 7, height: 7)), with: .color(.white))
        // Body
        ctx.fill(Path(ellipseIn: CGRect(x: -11, y: -17, width: 20, height: 16)), with: .color(fur))
        // Head
        ctx.fill(Path(ellipseIn: CGRect(x: 2, y: -23, width: 13, height: 12)), with: .color(fur))
        // Long ears
        ctx.fill(Path(ellipseIn: CGRect(x: 4, y: -35 + earTilt, width: 4.5, height: 14)), with: .color(fur))
        ctx.fill(Path(ellipseIn: CGRect(x: 9, y: -34 - earTilt, width: 4.5, height: 13)), with: .color(fur))
        // Eye & pink nose
        ctx.fill(Path(ellipseIn: CGRect(x: 10, y: -19, width: 2.2, height: 2.2)), with: .color(.black))
        ctx.fill(Path(ellipseIn: CGRect(x: 13.5, y: -17, width: 2.5, height: 2.2)), with: .color(.pink))
    }

    private func drawFox(ctx: inout GraphicsContext, legSwing: CGFloat, phase: Double) {
        let rust = Color(red: 0.87, green: 0.41, blue: 0.17)
        let wag = sin(phase * 1.5) * 2.5
        for (lx, dir) in [(-9.0, 1.0), (-4.0, -1.0), (7.0, -1.0), (11.0, 1.0)] {
            var leg = Path()
            leg.move(to: CGPoint(x: lx, y: -12))
            leg.addLine(to: CGPoint(x: lx + legSwing * dir, y: 0))
            ctx.stroke(leg, with: .color(Color(red: 0.22, green: 0.16, blue: 0.14)), lineWidth: 2.8)
        }
        // Fluffy tail
        ctx.fill(Path(ellipseIn: CGRect(x: -24, y: -22 + wag, width: 16, height: 9)), with: .color(rust))
        ctx.fill(Path(ellipseIn: CGRect(x: -25, y: -21 + wag, width: 6, height: 6)), with: .color(.white))
        // Body & head
        ctx.fill(Path(roundedRect: CGRect(x: -12, y: -21, width: 24, height: 12), cornerRadius: 6), with: .color(rust))
        ctx.fill(Path(ellipseIn: CGRect(x: 7, y: -28, width: 13, height: 11)), with: .color(rust))
        ctx.fill(Path(ellipseIn: CGRect(x: 11, y: -23, width: 8, height: 5)), with: .color(.white))
        // Ears
        var ear = Path()
        ear.move(to: CGPoint(x: 9, y: -27))
        ear.addLine(to: CGPoint(x: 11, y: -34))
        ear.addLine(to: CGPoint(x: 15, y: -27))
        ctx.fill(ear, with: .color(rust))
        ctx.fill(Path(ellipseIn: CGRect(x: 15, y: -25, width: 2, height: 2)), with: .color(.black))
    }

    private func drawPenguin(ctx: inout GraphicsContext, waddle: Double) {
        ctx.rotate(by: .radians(waddle))
        // Feet
        ctx.fill(Path(ellipseIn: CGRect(x: -8, y: -4, width: 7, height: 4)), with: .color(.orange))
        ctx.fill(Path(ellipseIn: CGRect(x: 1, y: -4, width: 7, height: 4)), with: .color(.orange))
        // Body
        ctx.fill(Path(ellipseIn: CGRect(x: -11, y: -28, width: 22, height: 26)), with: .color(Color(red: 0.12, green: 0.15, blue: 0.20)))
        ctx.fill(Path(ellipseIn: CGRect(x: -7, y: -23, width: 14, height: 19)), with: .color(.white))
        // Red festive scarf!
        ctx.fill(Path(roundedRect: CGRect(x: -9, y: -22, width: 18, height: 4), cornerRadius: 2), with: .color(.red))
        // Beak & eye
        var beak = Path()
        beak.move(to: CGPoint(x: 9, y: -25))
        beak.addLine(to: CGPoint(x: 15, y: -23))
        beak.addLine(to: CGPoint(x: 9, y: -21))
        ctx.fill(beak, with: .color(.orange))
        ctx.fill(Path(ellipseIn: CGRect(x: 4, y: -26, width: 2.3, height: 2.3)), with: .color(.black))
    }

    private func drawPolarBear(ctx: inout GraphicsContext, legSwing: CGFloat) {
        let cream = Color(red: 0.96, green: 0.95, blue: 0.92)
        for (lx, dir) in [(-14.0, 1.0), (-7.0, -1.0), (8.0, -1.0), (14.0, 1.0)] {
            var leg = Path()
            leg.move(to: CGPoint(x: lx, y: -15))
            leg.addLine(to: CGPoint(x: lx + legSwing * dir, y: 0))
            ctx.stroke(leg, with: .color(cream), lineWidth: 5.5)
        }
        ctx.fill(Path(roundedRect: CGRect(x: -19, y: -32, width: 38, height: 20), cornerRadius: 10), with: .color(cream))
        ctx.fill(Path(ellipseIn: CGRect(x: 12, y: -33, width: 15, height: 13)), with: .color(cream))
        ctx.fill(Path(ellipseIn: CGRect(x: 13, y: -36, width: 5, height: 5)), with: .color(cream))
        ctx.fill(Path(ellipseIn: CGRect(x: 25, y: -28, width: 3, height: 3)), with: .color(.black))
        ctx.fill(Path(ellipseIn: CGRect(x: 20, y: -29, width: 2.2, height: 2.2)), with: .color(.black))
    }
}
