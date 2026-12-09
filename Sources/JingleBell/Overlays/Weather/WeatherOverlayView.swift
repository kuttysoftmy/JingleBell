import AppKit
import JingleBellCore
import QuartzCore

final class WeatherOverlayView: NSView {
    private let rainEmitter = CAEmitterLayer()
    private let windEmitter = CAEmitterLayer()
    private let sparkleEmitter = CAEmitterLayer()
    private var lastSignature: String = ""

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        setupEmitters()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        let w = bounds.width
        let h = bounds.height

        rainEmitter.frame = bounds
        rainEmitter.emitterPosition = CGPoint(x: w * 0.5, y: h + 15)
        rainEmitter.emitterSize = CGSize(width: w + 240, height: 1)

        windEmitter.frame = bounds
        windEmitter.emitterPosition = CGPoint(x: -40, y: h * 0.5)
        windEmitter.emitterSize = CGSize(width: 1, height: h)

        sparkleEmitter.frame = bounds
        sparkleEmitter.emitterPosition = CGPoint(x: w * 0.5, y: h * 0.5)
        sparkleEmitter.emitterSize = CGSize(width: w, height: h)
    }

    private func setupEmitters() {
        guard let root = layer else { return }

        for e in [rainEmitter, windEmitter, sparkleEmitter] {
            e.birthRate = 0
            root.addSublayer(e)
        }
        rainEmitter.emitterShape = .line
        windEmitter.emitterShape = .line
        sparkleEmitter.emitterShape = .rectangle
    }

    func update(settings: JingleBellSettings) {
        guard settings.masterOverlayEnabled else {
            disableAll()
            return
        }

        let effect = settings.weather.activeEffect
        let q = settings.effectiveQuality.particleMultiplier
        let sig = "\(effect.rawValue)-\(q)-\(settings.weather.rainIntensity)-\(settings.weather.windIntensity)-\(settings.weather.sparkleIntensity)-\(settings.snowfall.windDirection)"
        if sig == lastSignature { return }
        lastSignature = sig

        // Rain (only when gentleRain or explicitly mixedSnowAndRain)
        if settings.effectiveRainEnabled {
            let drop = Self.makeRainDropImage()
            let cell = CAEmitterCell()
            cell.contents = drop
            cell.birthRate = Float(85.0 * settings.weather.rainIntensity * q)
            cell.lifetime = Float(max(1.5, bounds.height / 520.0 + 0.5))
            cell.velocity = 540
            cell.velocityRange = 140
            cell.emissionLongitude = -.pi / 2 + CGFloat(settings.snowfall.windDirection * 0.14)
            cell.scale = 0.65
            cell.scaleRange = 0.25
            cell.color = NSColor(calibratedRed: 0.78, green: 0.88, blue: 1.0, alpha: 0.45).cgColor
            rainEmitter.emitterCells = [cell]
            rainEmitter.birthRate = 1.0
        } else {
            rainEmitter.birthRate = 0
        }

        // Winter wind streaks
        if effect == .winterWind {
            let streak = Self.makeWindStreakImage()
            let cell = CAEmitterCell()
            cell.contents = streak
            cell.birthRate = Float(18.0 * settings.weather.windIntensity * q)
            cell.lifetime = 3.2
            cell.velocity = 260
            cell.velocityRange = 90
            cell.emissionLongitude = settings.snowfall.windDirection >= 0 ? 0 : .pi
            cell.emissionRange = 0.12
            cell.scale = 0.7
            cell.scaleRange = 0.35
            cell.alphaSpeed = -0.25
            cell.color = NSColor(white: 0.94, alpha: 0.28).cgColor
            windEmitter.emitterPosition = CGPoint(
                x: settings.snowfall.windDirection >= 0 ? -40 : bounds.width + 40,
                y: bounds.height * 0.5
            )
            windEmitter.emitterCells = [cell]
            windEmitter.birthRate = 1.0
        } else {
            windEmitter.birthRate = 0
        }

        // Ambient golden & frost sparkles
        if effect == .ambientSparkle || effect == .mixedSnowAndRain {
            let star = Self.makeSparkleImage()
            let cell = CAEmitterCell()
            cell.contents = star
            cell.birthRate = Float(22.0 * settings.weather.sparkleIntensity * q)
            cell.lifetime = 2.6
            cell.velocity = 8
            cell.velocityRange = 6
            cell.emissionRange = .pi * 2
            cell.scale = 0.36
            cell.scaleRange = 0.22
            cell.scaleSpeed = 0.08
            cell.alphaSpeed = -0.35
            cell.color = NSColor(calibratedRed: 1.0, green: 0.89, blue: 0.56, alpha: 0.85).cgColor
            sparkleEmitter.emitterCells = [cell]
            sparkleEmitter.birthRate = 1.0
        } else {
            sparkleEmitter.birthRate = 0
        }
    }

    private func disableAll() {
        lastSignature = "off"
        rainEmitter.birthRate = 0
        windEmitter.birthRate = 0
        sparkleEmitter.birthRate = 0
    }

    private static func makeRainDropImage() -> CGImage? {
        let w = 4, h = 26
        guard let ctx = CGContext(
            data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fill(CGRect(x: 1, y: 0, width: 2, height: h))
        return ctx.makeImage()
    }

    private static func makeWindStreakImage() -> CGImage? {
        let w = 96, h = 6
        guard let ctx = CGContext(
            data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        let colors = [
            NSColor(white: 1.0, alpha: 0.0).cgColor,
            NSColor(white: 1.0, alpha: 0.9).cgColor,
            NSColor(white: 1.0, alpha: 0.0).cgColor
        ] as CFArray
        if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.5, 1]) {
            ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: 3), end: CGPoint(x: w, y: 3), options: [])
        }
        return ctx.makeImage()
    }

    private static func makeSparkleImage() -> CGImage? {
        let s = 28
        guard let ctx = CGContext(
            data: nil, width: s, height: s, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        let c = CGFloat(s) / 2
        ctx.setFillColor(NSColor.white.cgColor)
        let path = CGMutablePath()
        path.move(to: CGPoint(x: c, y: 2))
        path.addLine(to: CGPoint(x: c + 3, y: c - 3))
        path.addLine(to: CGPoint(x: CGFloat(s) - 2, y: c))
        path.addLine(to: CGPoint(x: c + 3, y: c + 3))
        path.addLine(to: CGPoint(x: c, y: CGFloat(s) - 2))
        path.addLine(to: CGPoint(x: c - 3, y: c + 3))
        path.addLine(to: CGPoint(x: 2, y: c))
        path.addLine(to: CGPoint(x: c - 3, y: c - 3))
        path.closeSubpath()
        ctx.addPath(path)
        ctx.fillPath()
        return ctx.makeImage()
    }
}
