import AppKit
import JingleBellCore
import QuartzCore

@MainActor
final class SnowfallOverlayView: NSView {
    private let bgEmitter = CAEmitterLayer()
    private let fgEmitter = CAEmitterLayer()

    private let desktopDriftLayer = CAShapeLayer()
    private let desktopCrestLayer = CAShapeLayer()
    private let dockDriftLayer = CAShapeLayer()
    private let dockCrestLayer = CAShapeLayer()

    private var sim = SnowSimulationEngine()
    private var currentSettings = JingleBellSettings()
    private var currentDockSpan: DockSurfaceSpan?
    private var driftTimer: Timer?
    private var lastTickDate = Date()
    private var lastEmitterSignature: String = ""

    private let flakeImage = SnowfallOverlayView.makeSnowflakeImage(size: 28)

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        setupLayers()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    var hasAccumulatedSnow: Bool {
        sim.hasAccumulatedSnow
    }

    override func layout() {
        super.layout()
        let w = bounds.width
        let h = bounds.height

        for emitter in [bgEmitter, fgEmitter] {
            emitter.frame = bounds
            let windShift = CGFloat(currentSettings.snowfall.windDirection) * 220.0
            emitter.emitterPosition = CGPoint(x: w * 0.5 - windShift, y: h + 16)
            emitter.emitterSize = CGSize(width: w + 640, height: 1)
        }
        for shape in [desktopDriftLayer, desktopCrestLayer, dockDriftLayer, dockCrestLayer] {
            shape.frame = bounds
        }

        sim.configure(bounds: bounds.size, dockSpan: currentDockSpan, settings: currentSettings)
        lastEmitterSignature = ""
        updateEmitters()
        renderDriftPaths()
    }

    private func setupLayers() {
        guard let root = layer else { return }

        for emitter in [bgEmitter, fgEmitter] {
            emitter.emitterShape = .line
            emitter.emitterMode = .surface
            emitter.birthRate = 0
            root.addSublayer(emitter)
        }

        for drift in [desktopDriftLayer, dockDriftLayer] {
            drift.fillColor = NSColor(calibratedRed: 0.94, green: 0.97, blue: 1.0, alpha: 0.92).cgColor
            drift.strokeColor = nil
            drift.shadowColor = NSColor(calibratedRed: 0.55, green: 0.70, blue: 0.88, alpha: 0.45).cgColor
            drift.shadowOpacity = 0.7
            drift.shadowRadius = 4
            drift.shadowOffset = CGSize(width: 0, height: 1)
            root.addSublayer(drift)
        }

        for crest in [desktopCrestLayer, dockCrestLayer] {
            crest.fillColor = nil
            crest.strokeColor = NSColor(white: 1.0, alpha: 0.85).cgColor
            crest.lineWidth = 1.4
            root.addSublayer(crest)
        }
    }

    func update(settings: JingleBellSettings, dockSpan: DockSurfaceSpan?) {
        currentSettings = settings
        currentDockSpan = dockSpan
        sim.configure(bounds: bounds.size, dockSpan: dockSpan, settings: settings)

        if !settings.masterOverlayEnabled {
            stopDriftTimer()
            bgEmitter.birthRate = 0
            fgEmitter.birthRate = 0
            lastEmitterSignature = "off"
            desktopDriftLayer.isHidden = true
            desktopCrestLayer.isHidden = true
            dockDriftLayer.isHidden = true
            dockCrestLayer.isHidden = true
            return
        }

        desktopDriftLayer.isHidden = false
        desktopCrestLayer.isHidden = false
        dockDriftLayer.isHidden = false
        dockCrestLayer.isHidden = false

        updateEmitters()
        syncDriftTimer()
        renderDriftPaths()
    }

    func meltSnow() {
        guard sim.hasAccumulatedSnow else { return }
        sim.startMelting()
        syncDriftTimer()
    }

    func clearSnow() {
        sim.clearAccumulatedSnow()
        syncDriftTimer()
        renderDriftPaths()
    }

    private func updateEmitters() {
        guard currentSettings.effectiveSnowEnabled, bounds.height > 20, bounds.width > 20 else {
            bgEmitter.birthRate = 0
            fgEmitter.birthRate = 0
            lastEmitterSignature = "snow-off"
            return
        }

        let cfg = SnowEmitterConfig(settings: currentSettings)
        let sig = "\(Int(bounds.width))x\(Int(bounds.height))-\(cfg.foregroundBirthRate)-\(cfg.backgroundBirthRate)-\(cfg.baseVelocity)-\(cfg.windAccelerationX)-\(currentSettings.snowfall.depthLayersEnabled)"
        if sig == lastEmitterSignature { return }
        lastEmitterSignature = sig

        let windShift = CGFloat(currentSettings.snowfall.windDirection) * 220.0
        for emitter in [bgEmitter, fgEmitter] {
            emitter.emitterPosition = CGPoint(x: bounds.width * 0.5 - windShift, y: bounds.height + 16)
            emitter.emitterSize = CGSize(width: bounds.width + 640, height: 1)
        }

        let bgSpeed = max(38.0, cfg.baseVelocity * 1.15)
        let fgSpeed = max(62.0, cfg.baseVelocity * 1.85)
        let bgLifetime = Float((bounds.height + 80.0) / (bgSpeed * 0.72))
        let fgLifetime = Float((bounds.height + 80.0) / (fgSpeed * 0.72))

        let bgCell = CAEmitterCell()
        bgCell.contents = flakeImage
        bgCell.birthRate = cfg.backgroundBirthRate * 1.15
        bgCell.lifetime = bgLifetime
        bgCell.velocity = bgSpeed
        bgCell.velocityRange = bgSpeed * 0.22
        bgCell.emissionLongitude = -.pi / 2
        bgCell.emissionRange = .pi / 10
        bgCell.xAcceleration = cfg.windAccelerationX * 0.7
        bgCell.scale = 0.22
        bgCell.scaleRange = 0.10
        bgCell.alphaSpeed = 0
        bgCell.color = NSColor(white: 1.0, alpha: 0.62).cgColor

        let fgCell = CAEmitterCell()
        fgCell.contents = flakeImage
        fgCell.birthRate = cfg.foregroundBirthRate * 1.1
        fgCell.lifetime = fgLifetime
        fgCell.velocity = fgSpeed
        fgCell.velocityRange = fgSpeed * 0.28
        fgCell.emissionLongitude = -.pi / 2
        fgCell.emissionRange = .pi / 8
        fgCell.xAcceleration = cfg.windAccelerationX
        fgCell.spin = 0.35
        fgCell.spinRange = 0.7
        fgCell.scale = 0.44
        fgCell.scaleRange = 0.20
        fgCell.alphaSpeed = 0
        fgCell.color = NSColor(white: 1.0, alpha: 0.92).cgColor

        // Pre-warm emitters so snowflakes span the full screen immediately instead of only near the top
        let now = CACurrentMediaTime()
        if currentSettings.snowfall.depthLayersEnabled {
            bgEmitter.emitterCells = [bgCell]
            bgEmitter.beginTime = now - Double(bgLifetime * 0.85)
            bgEmitter.birthRate = 1.0
        } else {
            bgEmitter.emitterCells = []
            bgEmitter.birthRate = 0
        }

        fgEmitter.emitterCells = [fgCell]
        fgEmitter.beginTime = now - Double(fgLifetime * 0.85)
        fgEmitter.birthRate = 1.0
    }

    private func syncDriftTimer() {
        let needsDriftUpdates = currentSettings.masterOverlayEnabled && (
            (currentSettings.effectiveSnowEnabled && currentSettings.snowfall.accumulateOnDesktopAndDock)
            || sim.isMeltingOut
            || ((currentSettings.snowfall.autoMeltGradually || currentSettings.effectiveRainEnabled) && sim.hasAccumulatedSnow)
        )

        guard needsDriftUpdates else {
            stopDriftTimer()
            return
        }

        if driftTimer != nil { return }
        lastTickDate = Date()
        let interval = currentSettings.lowPowerMode ? 0.45 : 0.25
        driftTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.stepDrifts()
            }
        }
        if let driftTimer {
            RunLoop.main.add(driftTimer, forMode: .common)
        }
    }

    private func stopDriftTimer() {
        driftTimer?.invalidate()
        driftTimer = nil
    }

    private func stepDrifts() {
        let now = Date()
        let dt = now.timeIntervalSince(lastTickDate)
        lastTickDate = now

        sim.step(dt: dt, settings: currentSettings)
        renderDriftPaths()

        if !currentSettings.effectiveSnowEnabled
            && !sim.isMeltingOut
            && (!(currentSettings.snowfall.autoMeltGradually || currentSettings.effectiveRainEnabled) || !sim.hasAccumulatedSnow) {
            stopDriftTimer()
        }
    }

    private func renderDriftPaths() {
        guard currentSettings.masterOverlayEnabled else { return }

        if sim.maxDesktopAccumulation > 0.15 {
            let (fill, crest) = buildDriftPaths(
                heights: sim.desktopHeights,
                baselineY: 0,
                startX: 0,
                endX: bounds.width,
                columnWidth: sim.columnWidth,
                taperEnds: false
            )
            desktopDriftLayer.path = fill
            desktopCrestLayer.path = crest
        } else {
            desktopDriftLayer.path = nil
            desktopCrestLayer.path = nil
        }

        if let dock = sim.dockSpan, sim.maxDockAccumulation > 0.15 {
            let (fill, crest) = buildDriftPaths(
                heights: sim.dockHeights,
                baselineY: dock.topY,
                startX: dock.minX,
                endX: dock.maxX,
                columnWidth: sim.columnWidth,
                taperEnds: true
            )
            dockDriftLayer.path = fill
            dockCrestLayer.path = crest
        } else {
            dockDriftLayer.path = nil
            dockCrestLayer.path = nil
        }
    }

    private func buildDriftPaths(
        heights: [CGFloat],
        baselineY: CGFloat,
        startX: CGFloat,
        endX: CGFloat,
        columnWidth: CGFloat,
        taperEnds: Bool
    ) -> (CGPath?, CGPath?) {
        guard !heights.isEmpty, endX > startX else { return (nil, nil) }

        let startCol = max(0, Int(floor(startX / columnWidth)))
        let endCol = min(heights.count - 1, Int(ceil(endX / columnWidth)))
        guard endCol > startCol else { return (nil, nil) }

        var points: [CGPoint] = []
        points.reserveCapacity(endCol - startCol + 2)
        for col in startCol...endCol {
            let x = max(startX, min(endX, CGFloat(col) * columnWidth))
            var h = heights[col]
            if taperEnds {
                let dist = min(x - startX, endX - x)
                h *= min(1.0, max(0.0, dist / 20.0))
            }
            points.append(CGPoint(x: x, y: baselineY + h))
        }

        guard let first = points.first, let last = points.last else { return (nil, nil) }

        let fill = CGMutablePath()
        fill.move(to: CGPoint(x: first.x, y: baselineY))
        fill.addLine(to: first)

        let crest = CGMutablePath()
        crest.move(to: first)

        for i in 0..<(points.count - 1) {
            let p0 = points[i]
            let p1 = points[i + 1]
            let mid = CGPoint(x: (p0.x + p1.x) * 0.5, y: (p0.y + p1.y) * 0.5)
            fill.addQuadCurve(to: mid, control: p0)
            crest.addQuadCurve(to: mid, control: p0)
        }

        fill.addLine(to: last)
        fill.addLine(to: CGPoint(x: last.x, y: baselineY))
        fill.closeSubpath()

        crest.addLine(to: last)
        return (fill, crest)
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
