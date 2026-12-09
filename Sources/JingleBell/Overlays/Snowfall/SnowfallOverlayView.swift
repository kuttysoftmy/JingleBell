import AppKit
import JingleBellCore
import QuartzCore

@MainActor
final class SnowfallOverlayView: NSView {
    private let flakeContainerLayer = CALayer()
    private var flakePool: [CALayer] = []

    private let desktopDriftLayer = CAShapeLayer()
    private let desktopCrestLayer = CAShapeLayer()
    private let dockDriftLayer = CAShapeLayer()
    private let dockCrestLayer = CAShapeLayer()

    private var sim = SnowSimulationEngine()
    private var currentSettings = JingleBellSettings()
    private var currentDockSpan: DockSurfaceSpan?
    private var animationTimer: Timer?
    private var lastTickDate = Date()
    private var lastDriftRenderDate = Date.distantPast
    private var lastConfiguredSize: CGSize = .zero
    private var timerInterval: TimeInterval = 1.0 / 60.0

    private let softFlakeImage = SnowfallOverlayView.makeSoftSnowflakeImage(size: 28)
    private let crystalFlakeImage = SnowfallOverlayView.makeCrystalSnowflakeImage(size: 36)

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
        for shape in [desktopDriftLayer, desktopCrestLayer, dockDriftLayer, dockCrestLayer] {
            shape.frame = bounds
        }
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

        for drift in [desktopDriftLayer, dockDriftLayer] {
            drift.fillColor = NSColor(calibratedRed: 0.94, green: 0.97, blue: 1.0, alpha: 0.92).cgColor
            drift.strokeColor = nil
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
            stopAnimationTimer()
            sim.clearFallingFlakes()
            renderFlakeSprites()
            flakeContainerLayer.isHidden = true
            desktopDriftLayer.isHidden = true
            desktopCrestLayer.isHidden = true
            dockDriftLayer.isHidden = true
            dockCrestLayer.isHidden = true
            return
        }

        flakeContainerLayer.isHidden = false
        desktopDriftLayer.isHidden = false
        desktopCrestLayer.isHidden = false
        dockDriftLayer.isHidden = false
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
            let diameter = f.radius * (f.depth == 2 ? 3.2 : 2.5)
            let desiredContents: Any? = f.depth >= 1 ? crystalFlakeImage : softFlakeImage
            if layer.contents == nil || (f.depth >= 1) != (layer.name == "crystal") {
                layer.contents = desiredContents
                layer.name = f.depth >= 1 ? "crystal" : "soft"
            }
            layer.bounds = CGRect(x: 0, y: 0, width: diameter, height: diameter)
            layer.position = CGPoint(x: f.x, y: f.y)
            layer.opacity = Float(f.alpha)
            if f.depth >= 1 {
                layer.transform = CATransform3DMakeRotation(f.angle, 0, 0, 1)
            } else {
                layer.transform = CATransform3DIdentity
            }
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
            NSColor(white: 0.96, alpha: 0.80).cgColor,
            NSColor(white: 0.92, alpha: 0.0).cgColor
        ] as CFArray
        if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 0.45, 1.0]) {
            ctx.drawRadialGradient(grad, startCenter: center, startRadius: 0, endCenter: center, endRadius: s / 2, options: [])
        }
        return ctx.makeImage()
    }

    private static func makeCrystalSnowflakeImage(size: Int) -> CGImage? {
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
        let r = s * 0.40

        // Soft outer glow
        let glowColors = [
            NSColor(white: 1.0, alpha: 0.75).cgColor,
            NSColor(white: 0.96, alpha: 0.28).cgColor,
            NSColor(white: 0.92, alpha: 0.0).cgColor
        ] as CFArray
        if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: glowColors, locations: [0.0, 0.42, 1.0]) {
            ctx.drawRadialGradient(grad, startCenter: center, startRadius: 0, endCenter: center, endRadius: s * 0.48, options: [])
        }

        // Crisp 6-arm crystal star
        ctx.setStrokeColor(NSColor(white: 1.0, alpha: 0.98).cgColor)
        ctx.setLineCap(.round)
        ctx.setLineWidth(max(1.5, s * 0.065))

        for k in 0..<6 {
            let theta = CGFloat(k) * (.pi / 3.0)
            let dx = cos(theta)
            let dy = sin(theta)
            let tip = CGPoint(x: center.x + dx * r, y: center.y + dy * r)
            ctx.move(to: center)
            ctx.addLine(to: tip)

            // Side crystal chevrons
            let mid = CGPoint(x: center.x + dx * r * 0.62, y: center.y + dy * r * 0.62)
            let branchLen = r * 0.28
            for sign in [-1.0, 1.0] {
                let bAngle = theta + CGFloat(sign) * (.pi / 3.5)
                ctx.move(to: mid)
                ctx.addLine(to: CGPoint(x: mid.x + cos(bAngle) * branchLen, y: mid.y + sin(bAngle) * branchLen))
            }
        }
        ctx.strokePath()
        return ctx.makeImage()
    }
}
