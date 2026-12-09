import AppKit
import JingleBellCore
import QuartzCore

@MainActor
final class SnowfallOverlayView: NSView {
    private let flakeContainerLayer = CALayer()
    private var flakePool: [CALayer] = []

    private let desktopGradientLayer = CAGradientLayer()
    private let desktopDriftMask = CAShapeLayer()
    private let desktopCrestLayer = CAShapeLayer()

    private let dockGradientLayer = CAGradientLayer()
    private let dockDriftMask = CAShapeLayer()
    private let dockCrestLayer = CAShapeLayer()

    private var sim = SnowSimulationEngine()
    private var currentSettings = JingleBellSettings()
    private var currentDockSpan: DockSurfaceSpan?
    private var animationTimer: Timer?
    private var lastTickDate = Date()
    private var lastDriftRenderDate = Date.distantPast
    private var lastConfiguredSize: CGSize = .zero
    private var timerInterval: TimeInterval = 1.0 / 36.0

    private let farFlakeImage = SnowfallOverlayView.makeSoftSnowflakeImage(size: 16)
    private let nearFlakeImage = SnowfallOverlayView.makeSoftSnowflakeImage(size: 28)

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

    var hasActiveVisuals: Bool {
        !sim.flakes.isEmpty || sim.hasAccumulatedSnow
    }

    override func layout() {
        super.layout()
        let sizeChanged = abs(bounds.width - lastConfiguredSize.width) > 2
            || abs(bounds.height - lastConfiguredSize.height) > 2
        guard sizeChanged || flakeContainerLayer.frame != bounds else { return }

        lastConfiguredSize = bounds.size
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        flakeContainerLayer.frame = bounds
        desktopGradientLayer.frame = bounds
        desktopDriftMask.frame = bounds
        desktopCrestLayer.frame = bounds
        dockGradientLayer.frame = bounds
        dockDriftMask.frame = bounds
        dockCrestLayer.frame = bounds
        CATransaction.commit()

        sim.configure(bounds: bounds.size, dockSpan: currentDockSpan, settings: currentSettings)
        renderFlakeSprites()
        renderDriftPaths()
    }

    private func setupLayers() {
        guard let root = layer else { return }

        flakeContainerLayer.frame = bounds
        flakeContainerLayer.backgroundColor = NSColor.clear.cgColor
        root.addSublayer(flakeContainerLayer)

        let driftColors: [CGColor] = [
            NSColor(white: 1.0, alpha: 0.96).cgColor,
            NSColor(calibratedRed: 0.91, green: 0.95, blue: 0.99, alpha: 0.90).cgColor,
            NSColor(calibratedRed: 0.82, green: 0.89, blue: 0.96, alpha: 0.86).cgColor
        ]

        // Bottom-up AppKit coordinate layer: startPoint (0.5, 1) is top crest, (0.5, 0) is bottom edge
        for (gradient, mask) in [(desktopGradientLayer, desktopDriftMask), (dockGradientLayer, dockDriftMask)] {
            gradient.colors = driftColors
            gradient.locations = [0.0, 0.65, 1.0]
            gradient.startPoint = CGPoint(x: 0.5, y: 1.0)
            gradient.endPoint = CGPoint(x: 0.5, y: 0.0)
            mask.fillColor = NSColor.white.cgColor
            gradient.mask = mask
            root.addSublayer(gradient)
        }

        for crest in [desktopCrestLayer, dockCrestLayer] {
            crest.fillColor = nil
            crest.strokeColor = NSColor(white: 1.0, alpha: 0.78).cgColor
            crest.lineWidth = 1.2
            root.addSublayer(crest)
        }
    }

    func update(settings: JingleBellSettings, dockSpan: DockSurfaceSpan?) {
        currentSettings = settings
        currentDockSpan = dockSpan
        sim.configure(bounds: bounds.size, dockSpan: dockSpan, settings: settings)

        if !settings.masterOverlayEnabled {
            stopAnimationTimer()
            sim.clearFallingFlakes()
            renderFlakeSprites()
            flakeContainerLayer.isHidden = true
            desktopGradientLayer.isHidden = true
            desktopCrestLayer.isHidden = true
            dockGradientLayer.isHidden = true
            dockCrestLayer.isHidden = true
            return
        }

        flakeContainerLayer.isHidden = false
        desktopGradientLayer.isHidden = false
        desktopCrestLayer.isHidden = false
        dockGradientLayer.isHidden = false
        dockCrestLayer.isHidden = false

        syncAnimationTimer()
        renderFlakeSprites()
        renderDriftPaths()
    }

    func meltSnow() {
        guard sim.hasAccumulatedSnow else { return }
        sim.startMelting()
        syncAnimationTimer()
    }

    func clearSnow() {
        sim.clearAccumulatedSnow()
        syncAnimationTimer()
        renderDriftPaths()
    }

    private func desiredTimerInterval() -> TimeInterval {
        if currentSettings.lowPowerMode {
            return 1.0 / 15.0
        }
        switch currentSettings.effectiveQuality {
        case .low: return 1.0 / 20.0
        case .medium: return 1.0 / 28.0
        case .high: return 1.0 / 36.0
        }
    }

    private func syncAnimationTimer() {
        let needsTicks = currentSettings.masterOverlayEnabled && (
            currentSettings.effectiveSnowEnabled
            || !sim.flakes.isEmpty
            || sim.isMeltingOut
            || ((currentSettings.snowfall.autoMeltGradually || currentSettings.effectiveRainEnabled) && sim.hasAccumulatedSnow)
        )

        guard needsTicks else {
            stopAnimationTimer()
            return
        }

        let targetInterval = desiredTimerInterval()
        if animationTimer != nil && abs(targetInterval - timerInterval) < 0.002 {
            return
        }

        stopAnimationTimer()
        timerInterval = targetInterval
        lastTickDate = Date()

        let timer = Timer(timeInterval: targetInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.stepFrame()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        animationTimer = timer
    }

    private func stopAnimationTimer() {
        animationTimer?.invalidate()
        animationTimer = nil
    }

    private func stepFrame() {
        let now = Date()
        let dt = now.timeIntervalSince(lastTickDate)
        lastTickDate = now

        let heightsChanged = sim.step(dt: dt, settings: currentSettings)
        renderFlakeSprites()

        if heightsChanged || now.timeIntervalSince(lastDriftRenderDate) > 0.14 {
            if heightsChanged {
                renderDriftPaths()
                lastDriftRenderDate = now
            }
        }

        let stillNeedsTicks = currentSettings.masterOverlayEnabled && (
            currentSettings.effectiveSnowEnabled
            || !sim.flakes.isEmpty
            || sim.isMeltingOut
            || ((currentSettings.snowfall.autoMeltGradually || currentSettings.effectiveRainEnabled) && sim.hasAccumulatedSnow)
        )
        if !stillNeedsTicks {
            stopAnimationTimer()
        }
    }

    private func ensureFlakePool(count: Int) {
        guard flakePool.count < count else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        while flakePool.count < count {
            let layer = CALayer()
            layer.anchorPoint = CGPoint(x: 0.5, y: 0.5)
            layer.contentsGravity = .resizeAspect
            layer.contentsScale = window?.backingScaleFactor ?? 2.0
            layer.isHidden = true
            flakeContainerLayer.addSublayer(layer)
            flakePool.append(layer)
        }
        CATransaction.commit()
    }

    private func renderFlakeSprites() {
        let flakes = sim.flakes
        ensureFlakePool(count: flakes.count)

        CATransaction.begin()
        CATransaction.setDisableActions(true)

        for i in 0..<flakes.count {
            let f = flakes[i]
            let layer = flakePool[i]
            let diameter = f.radius * 2.0
            let isFar = f.depth == 0
            if layer.contents == nil || isFar != (layer.name == "far") {
                layer.contents = isFar ? farFlakeImage : nearFlakeImage
                layer.name = isFar ? "far" : "near"
            }
            layer.bounds = CGRect(x: 0, y: 0, width: diameter, height: diameter)
            layer.position = CGPoint(x: f.x, y: f.y)
            layer.opacity = Float(f.alpha)
            layer.isHidden = false
        }

        for i in flakes.count..<flakePool.count {
            if !flakePool[i].isHidden {
                flakePool[i].isHidden = true
            }
        }

        CATransaction.commit()
    }

    private func renderDriftPaths() {
        guard currentSettings.masterOverlayEnabled else { return }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let hTotal = max(1, bounds.height)

        if sim.maxDesktopAccumulation > 0.25 {
            let (fill, crest) = buildDriftPaths(
                heights: sim.desktopHeights,
                baselineY: 0,
                startX: 0,
                endX: bounds.width,
                columnWidth: sim.columnWidth,
                taperEnds: false
            )
            desktopDriftMask.path = fill
            desktopCrestLayer.path = crest
            desktopGradientLayer.startPoint = CGPoint(x: 0.5, y: (sim.maxDesktopAccumulation + 2.0) / hTotal)
            desktopGradientLayer.endPoint = CGPoint(x: 0.5, y: 0.0)
        } else {
            desktopDriftMask.path = nil
            desktopCrestLayer.path = nil
        }

        if let dock = sim.dockSpan, sim.maxDockAccumulation > 0.25 {
            let (fill, crest) = buildDriftPaths(
                heights: sim.dockHeights,
                baselineY: dock.topY,
                startX: dock.minX,
                endX: dock.maxX,
                columnWidth: sim.columnWidth,
                taperEnds: true
            )
            dockDriftMask.path = fill
            dockCrestLayer.path = crest
            dockGradientLayer.startPoint = CGPoint(x: 0.5, y: (dock.topY + sim.maxDockAccumulation + 2.0) / hTotal)
            dockGradientLayer.endPoint = CGPoint(x: 0.5, y: dock.topY / hTotal)
        } else {
            dockDriftMask.path = nil
            dockCrestLayer.path = nil
        }
        CATransaction.commit()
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
                h *= min(1.0, max(0.0, dist / 18.0))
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

    private static func makeSoftSnowflakeImage(size: Int) -> CGImage? {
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
