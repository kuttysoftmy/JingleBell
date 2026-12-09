import AppKit
import JingleBellCore
import QuartzCore

final class SnowfallOverlayView: NSView {
    private let bgEmitter = CAEmitterLayer()
    private let fgEmitter = CAEmitterLayer()
    private var lastConfig: SnowEmitterConfig?
    private var isActive = false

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
        for emitter in [bgEmitter, fgEmitter] {
            emitter.frame = bounds
            emitter.emitterPosition = CGPoint(x: w * 0.5, y: h + 12)
            emitter.emitterSize = CGSize(width: w + 160, height: 1)
        }
    }

    private func setupEmitters() {
        guard let rootLayer = layer else { return }

        bgEmitter.emitterShape = .line
        bgEmitter.emitterMode = .surface
        bgEmitter.birthRate = 0
        rootLayer.addSublayer(bgEmitter)

        fgEmitter.emitterShape = .line
        fgEmitter.emitterMode = .surface
        fgEmitter.birthRate = 0
        rootLayer.addSublayer(fgEmitter)
    }

    func update(settings: JingleBellSettings) {
        let shouldRun = settings.effectiveSnowEnabled
        guard shouldRun else {
            if isActive {
                bgEmitter.birthRate = 0
                fgEmitter.birthRate = 0
                isActive = false
            }
            return
        }

        let cfg = SnowEmitterConfig(settings: settings)
        if isActive && cfg == lastConfig {
            return
        }
        lastConfig = cfg
        isActive = true

        let flakeImg = Self.makeSnowflakeImage(size: 28)

        let bgCell = CAEmitterCell()
        bgCell.contents = flakeImg
        bgCell.birthRate = cfg.backgroundBirthRate
        bgCell.lifetime = Float(max(8.0, bounds.height / max(20.0, cfg.baseVelocity * 0.55) + 4.0))
        bgCell.velocity = cfg.baseVelocity * 0.62
        bgCell.velocityRange = cfg.baseVelocity * 0.22
        bgCell.emissionLongitude = -.pi / 2
        bgCell.emissionRange = .pi / 9
        bgCell.xAcceleration = cfg.windAccelerationX * 0.65
        bgCell.scale = 0.24
        bgCell.scaleRange = 0.12
        bgCell.alphaSpeed = -0.02
        bgCell.color = NSColor(white: 1.0, alpha: 0.58).cgColor

        let fgCell = CAEmitterCell()
        fgCell.contents = flakeImg
        fgCell.birthRate = cfg.foregroundBirthRate
        fgCell.lifetime = Float(max(6.0, bounds.height / max(25.0, cfg.baseVelocity) + 3.0))
        fgCell.velocity = cfg.baseVelocity
        fgCell.velocityRange = cfg.baseVelocity * 0.30
        fgCell.emissionLongitude = -.pi / 2
        fgCell.emissionRange = .pi / 7
        fgCell.xAcceleration = cfg.windAccelerationX
        fgCell.spin = 0.4
        fgCell.spinRange = 0.9
        fgCell.scale = 0.52
        fgCell.scaleRange = 0.24
        fgCell.alphaSpeed = -0.015
        fgCell.color = NSColor(white: 1.0, alpha: 0.92).cgColor

        bgEmitter.emitterCells = settings.snowfall.depthLayersEnabled ? [bgCell] : []
        bgEmitter.birthRate = settings.snowfall.depthLayersEnabled ? 1.0 : 0.0
        fgEmitter.emitterCells = [fgCell]
        fgEmitter.birthRate = 1.0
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
            NSColor(white: 0.95, alpha: 0.72).cgColor,
            NSColor(white: 0.90, alpha: 0.0).cgColor
        ] as CFArray
        let locations: [CGFloat] = [0.0, 0.45, 1.0]
        if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locations) {
            ctx.drawRadialGradient(grad, startCenter: center, startRadius: 0, endCenter: center, endRadius: s / 2, options: [])
        }
        return ctx.makeImage()
    }
}
