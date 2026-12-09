import AppKit
import JingleBellCore

@MainActor
final class SnowfallOverlayView: NSView {
    private var sim = SnowSimulationEngine()
    private var currentSettings = JingleBellSettings()
    private var currentDockSpan: DockSurfaceSpan?
    private var timer: Timer?
    private var lastTickDate = Date()

    private let farFlakeImage = SnowfallOverlayView.makeSnowflakeImage(size: 16)
    private let nearFlakeImage = SnowfallOverlayView.makeSnowflakeImage(size: 28)

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    var hasAccumulatedSnow: Bool {
        sim.hasAccumulatedSnow
    }

    override func layout() {
        super.layout()
        sim.configure(bounds: bounds.size, dockSpan: currentDockSpan, settings: currentSettings)
        needsDisplay = true
    }

    func update(settings: JingleBellSettings, dockSpan: DockSurfaceSpan?) {
        currentSettings = settings
        currentDockSpan = dockSpan
        sim.configure(bounds: bounds.size, dockSpan: dockSpan, settings: settings)

        if !settings.masterOverlayEnabled {
            stopTimer()
            sim.clearFallingFlakes()
            needsDisplay = true
            return
        }

        if !settings.effectiveSnowEnabled && !sim.isMeltingOut && !settings.snowfall.autoMeltGradually && !settings.effectiveRainEnabled {
            // Stop falling flakes when paused, while preserving settled snowdrifts on screen at 0% CPU
            sim.clearFallingFlakes()
            stopTimer()
            needsDisplay = true
            return
        }

        syncTimer()
        needsDisplay = true
    }

    func meltSnow() {
        guard sim.hasAccumulatedSnow else { return }
        sim.startMelting()
        syncTimer()
    }

    func clearSnow() {
        sim.clearAccumulatedSnow()
        if !currentSettings.effectiveSnowEnabled {
            stopTimer()
        }
        needsDisplay = true
    }

    private func syncTimer() {
        let shouldTick = currentSettings.masterOverlayEnabled && (
            currentSettings.effectiveSnowEnabled
            || !sim.flakes.isEmpty
            || sim.isMeltingOut
            || ((currentSettings.snowfall.autoMeltGradually || currentSettings.effectiveRainEnabled) && sim.hasAccumulatedSnow)
        )

        guard shouldTick else {
            stopTimer()
            return
        }

        let interval = currentSettings.effectiveQuality.frameInterval
        if let existing = timer, abs(existing.timeInterval - interval) < 0.002 {
            return
        }

        stopTimer()
        lastTickDate = Date()
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.tickFrame()
            }
        }
        if let timer {
            RunLoop.main.add(timer, forMode: .common)
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func tickFrame() {
        let now = Date()
        let dt = now.timeIntervalSince(lastTickDate)
        lastTickDate = now

        sim.step(dt: dt, settings: currentSettings)

        if !currentSettings.effectiveSnowEnabled
            && sim.flakes.isEmpty
            && !sim.isMeltingOut
            && (!(currentSettings.snowfall.autoMeltGradually || currentSettings.effectiveRainEnabled) || !sim.hasAccumulatedSnow) {
            stopTimer()
        }
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard currentSettings.masterOverlayEnabled,
              let ctx = NSGraphicsContext.current?.cgContext else {
            return
        }

        // 1. Draw accumulated snowdrifts on Desktop bottom edge
        if sim.maxDesktopAccumulation > 0.25 {
            drawSnowDrift(
                in: ctx,
                heights: sim.desktopHeights,
                baselineY: 0,
                startX: 0,
                endX: bounds.width,
                columnWidth: sim.columnWidth
            )
        }

        // 2. Draw accumulated snowdrifts on macOS Dock top ledge
        if let dock = sim.dockSpan, sim.maxDockAccumulation > 0.25 {
            drawSnowDrift(
                in: ctx,
                heights: sim.dockHeights,
                baselineY: dock.topY,
                startX: dock.minX,
                endX: dock.maxX,
                columnWidth: sim.columnWidth,
                clipToPillEnds: true
            )
        }

        // 3. Draw falling snowflakes across the entire screen
        for flake in sim.flakes {
            let d = flake.radius * 2.0
            let rect = CGRect(x: flake.x - flake.radius, y: flake.y - flake.radius, width: d, height: d)
            guard dirtyRect.intersects(rect) else { continue }
            ctx.saveGState()
            ctx.setAlpha(flake.alpha)
            if let img = flake.depth == 0 ? farFlakeImage : nearFlakeImage {
                ctx.draw(img, in: rect)
            } else {
                ctx.setFillColor(NSColor.white.cgColor)
                ctx.fillEllipse(in: rect)
            }
            ctx.restoreGState()
        }
    }

    private func drawSnowDrift(
        in ctx: CGContext,
        heights: [CGFloat],
        baselineY: CGFloat,
        startX: CGFloat,
        endX: CGFloat,
        columnWidth: CGFloat,
        clipToPillEnds: Bool = false
    ) {
        guard !heights.isEmpty, endX > startX else { return }

        let startCol = max(0, Int(floor(startX / columnWidth)))
        let endCol = min(heights.count - 1, Int(ceil(endX / columnWidth)))
        guard endCol > startCol else { return }

        var points: [CGPoint] = []
        points.reserveCapacity(endCol - startCol + 2)
        for col in startCol...endCol {
            let x = max(startX, min(endX, CGFloat(col) * columnWidth))
            var h = heights[col]
            if clipToPillEnds {
                let distFromEdge = min(x - startX, endX - x)
                let taper = min(1.0, max(0.0, distFromEdge / 18.0))
                h *= taper
            }
            points.append(CGPoint(x: x, y: baselineY + h))
        }

        guard let first = points.first, let last = points.last else { return }
        let path = CGMutablePath()
        path.move(to: CGPoint(x: first.x, y: baselineY))
        path.addLine(to: first)

        for i in 0..<(points.count - 1) {
            let p0 = points[i]
            let p1 = points[i + 1]
            let mid = CGPoint(x: (p0.x + p1.x) * 0.5, y: (p0.y + p1.y) * 0.5)
            path.addQuadCurve(to: mid, control: p0)
        }
        path.addLine(to: last)
        path.addLine(to: CGPoint(x: last.x, y: baselineY))
        path.closeSubpath()

        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()

        let topY = baselineY + (heights.max() ?? 12.0) + 2.0
        let colors = [
            NSColor(white: 1.0, alpha: 0.96).cgColor,
            NSColor(calibratedRed: 0.91, green: 0.95, blue: 0.99, alpha: 0.90).cgColor,
            NSColor(calibratedRed: 0.82, green: 0.89, blue: 0.96, alpha: 0.86).cgColor
        ] as CFArray
        if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 0.65, 1.0]) {
            ctx.drawLinearGradient(
                grad,
                start: CGPoint(x: 0, y: topY),
                end: CGPoint(x: 0, y: baselineY),
                options: []
            )
        }
        ctx.restoreGState()

        // Crisp subtle frosty crest line
        let crest = CGMutablePath()
        crest.move(to: first)
        for i in 0..<(points.count - 1) {
            let p0 = points[i]
            let p1 = points[i + 1]
            let mid = CGPoint(x: (p0.x + p1.x) * 0.5, y: (p0.y + p1.y) * 0.5)
            crest.addQuadCurve(to: mid, control: p0)
        }
        crest.addLine(to: last)
        ctx.saveGState()
        ctx.setStrokeColor(NSColor(white: 1.0, alpha: 0.75).cgColor)
        ctx.setLineWidth(1.2)
        ctx.addPath(crest)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func makeSnowflakeImage(size: Int) -> CGImage? {
        let s = CGFloat(size)
        guard let ctx = CGContext(
            data: nil,
            width: size,
            height: size,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        let center = CGPoint(x: s / 2, y: s / 2)
        let colors = [
            NSColor(white: 1.0, alpha: 1.0).cgColor,
            NSColor(white: 0.96, alpha: 0.78).cgColor,
            NSColor(white: 0.92, alpha: 0.0).cgColor
        ] as CFArray
        if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 0.45, 1.0]) {
            ctx.drawRadialGradient(grad, startCenter: center, startRadius: 0, endCenter: center, endRadius: s / 2, options: [])
        }
        return ctx.makeImage()
    }
}
