import CoreGraphics
import Foundation

public struct SnowFlake: Equatable, Sendable {
    public var x: CGFloat
    public var y: CGFloat
    public var radius: CGFloat
    public var speedY: CGFloat
    public var depth: Int // 0 = far, 1 = mid, 2 = near
    public var alpha: CGFloat
    public var phase: Double
    public var flutterAmp: CGFloat
    public var flutterFreq: Double

    public init(
        x: CGFloat,
        y: CGFloat,
        radius: CGFloat,
        speedY: CGFloat,
        depth: Int,
        alpha: CGFloat,
        phase: Double,
        flutterAmp: CGFloat,
        flutterFreq: Double
    ) {
        self.x = x
        self.y = y
        self.radius = radius
        self.speedY = speedY
        self.depth = depth
        self.alpha = alpha
        self.phase = phase
        self.flutterAmp = flutterAmp
        self.flutterFreq = flutterFreq
    }
}

public struct DockSurfaceSpan: Equatable, Sendable {
    public let minX: CGFloat
    public let maxX: CGFloat
    public let topY: CGFloat // AppKit bottom-up coordinate relative to display frame minY

    public init(minX: CGFloat, maxX: CGFloat, topY: CGFloat) {
        self.minX = minX
        self.maxX = maxX
        self.topY = topY
    }

    public func contains(x: CGFloat) -> Bool {
        x >= minX && x <= maxX
    }
}

/// Simulates full-screen snowfall with wind drift, depth planes, and realistic
/// height-mapped snow accumulation on both the macOS Dock top edge and desktop bottom edge.
public struct SnowSimulationEngine: Sendable {
    public private(set) var flakes: [SnowFlake] = []
    public private(set) var desktopHeights: [CGFloat] = []
    public private(set) var dockHeights: [CGFloat] = []
    public private(set) var boundsSize: CGSize = .zero
    public private(set) var dockSpan: DockSurfaceSpan?
    public private(set) var isMeltingOut: Bool = false

    public let columnWidth: CGFloat = 4.0
    private var elapsed: Double = 0
    private var rng: UInt64 = 0xCAFE_F00D_1225_2026

    public init() {}

    public var hasAccumulatedSnow: Bool {
        desktopHeights.contains(where: { $0 > 0.01 }) || dockHeights.contains(where: { $0 > 0.01 })
    }

    public var maxDesktopAccumulation: CGFloat {
        desktopHeights.max() ?? 0
    }

    public var maxDockAccumulation: CGFloat {
        dockHeights.max() ?? 0
    }

    public mutating func configure(bounds: CGSize, dockSpan: DockSurfaceSpan?, settings: JingleBellSettings) {
        let sizeChanged = abs(bounds.width - boundsSize.width) > 2 || abs(bounds.height - boundsSize.height) > 2
        self.dockSpan = dockSpan

        if sizeChanged || desktopHeights.isEmpty {
            let newCount = max(1, Int(ceil(max(1, bounds.width) / columnWidth)))
            desktopHeights = resample(desktopHeights, toCount: newCount)
            dockHeights = resample(dockHeights, toCount: newCount)
            boundsSize = bounds

            if settings.effectiveSnowEnabled && bounds.width > 10 && bounds.height > 10 {
                seedInitialFlakes(targetCount: desiredFlakeCount(settings: settings))
            }
        }
    }

    public mutating func startMelting() {
        isMeltingOut = true
    }

    public mutating func clearAccumulatedSnow() {
        isMeltingOut = false
        for i in desktopHeights.indices { desktopHeights[i] = 0 }
        for i in dockHeights.indices { dockHeights[i] = 0 }
    }

    public mutating func clearFallingFlakes() {
        flakes.removeAll()
    }

    public mutating func step(dt: TimeInterval, settings: JingleBellSettings) {
        guard boundsSize.width > 10, boundsSize.height > 10 else { return }

        let clampedDt = min(0.1, max(0.001, dt))
        elapsed += clampedDt

        let snowing = settings.effectiveSnowEnabled
        let targetCount = snowing ? desiredFlakeCount(settings: settings) : 0

        if snowing {
            if flakes.isEmpty && targetCount > 0 {
                seedInitialFlakes(targetCount: targetCount)
            } else if flakes.count < targetCount {
                let toAdd = min(4, targetCount - flakes.count)
                for _ in 0..<toAdd {
                    flakes.append(spawnFlake(randomY: false, settings: settings))
                }
            } else if flakes.count > targetCount {
                flakes.removeLast(flakes.count - targetCount)
            }
        }

        let windVelX = CGFloat(settings.snowfall.windDirection) * 75.0 * CGFloat(settings.snowfall.speed)
        let speedScale = CGFloat(settings.snowfall.speed)
        let maxDepth = CGFloat(settings.snowfall.maxAccumulationDepth)
        let canAccumulate = snowing && settings.snowfall.accumulateOnDesktopAndDock && !isMeltingOut

        var idx = flakes.count - 1
        while idx >= 0 {
            var f = flakes[idx]
            let flutter = sin(elapsed * f.flutterFreq + f.phase) * f.flutterAmp
            let prevY = f.y
            f.x += (windVelX * depthWindFactor(f.depth) + flutter) * CGFloat(clampedDt)
            f.y -= f.speedY * speedScale * CGFloat(clampedDt)

            // Horizontal wrap so wind-blown flakes stay continuous across the screen
            if f.x < -12 {
                f.x = boundsSize.width + 10
            } else if f.x > boundsSize.width + 12 {
                f.x = -10
            }

            // Check collision with Dock top surface or Desktop bottom surface
            let col = columnIndex(forX: f.x)
            var landed = false

            if let dock = dockSpan, dock.contains(x: f.x), col < dockHeights.count {
                let surfaceY = dock.topY + dockHeights[col]
                if prevY >= surfaceY - 4 && f.y <= surfaceY {
                    landed = true
                    if canAccumulate {
                        depositSnow(into: &dockHeights, at: col, amount: f.radius * 0.42, maxHeight: min(maxDepth * 0.65, 22))
                    }
                }
            }

            if !landed && col < desktopHeights.count {
                let desktopSurfaceY = desktopHeights[col]
                if f.y <= desktopSurfaceY {
                    landed = true
                    if canAccumulate {
                        depositSnow(into: &desktopHeights, at: col, amount: f.radius * 0.48, maxHeight: maxDepth)
                    }
                }
            }

            if landed || f.y < -10 {
                if snowing {
                    flakes[idx] = spawnFlake(randomY: false, settings: settings)
                } else {
                    flakes.remove(at: idx)
                }
            } else {
                flakes[idx] = f
            }
            idx -= 1
        }

        // Smooth snowdrifts naturally
        if canAccumulate && snowing {
            relaxDrifts(&desktopHeights)
            relaxDrifts(&dockHeights)
        }

        // Handle gradual melting (when explicitly melting or auto-melt is enabled while not snowing)
        if isMeltingOut || (settings.snowfall.autoMeltGradually && !snowing) || settings.effectiveRainEnabled {
            let meltRate: CGFloat = isMeltingOut ? 7.5 : (settings.effectiveRainEnabled ? 4.5 : 1.2)
            let delta = meltRate * CGFloat(clampedDt)
            meltArray(&desktopHeights, by: delta)
            meltArray(&dockHeights, by: delta)
            if isMeltingOut && !hasAccumulatedSnow {
                isMeltingOut = false
            }
        }
    }

    public func desiredFlakeCount(settings: JingleBellSettings) -> Int {
        let areaFactor = max(0.5, min(2.2, Double(boundsSize.width * boundsSize.height) / (1440.0 * 900.0)))
        let base = 180.0 * settings.effectiveSnowIntensity * settings.effectiveQuality.particleMultiplier * areaFactor
        return max(18, min(360, Int(base)))
    }

    private mutating func seedInitialFlakes(targetCount: Int) {
        flakes.removeAll(keepingCapacity: true)
        let dummy = JingleBellSettings()
        for _ in 0..<targetCount {
            flakes.append(spawnFlake(randomY: true, settings: dummy))
        }
    }

    private mutating func spawnFlake(randomY: Bool, settings: JingleBellSettings) -> SnowFlake {
        let depthRoll = nextUnit()
        let depth: Int
        if settings.snowfall.depthLayersEnabled {
            depth = depthRoll < 0.42 ? 0 : (depthRoll < 0.78 ? 1 : 2)
        } else {
            depth = 1
        }

        let radius: CGFloat
        let speedY: CGFloat
        let alpha: CGFloat
        switch depth {
        case 0:
            radius = 1.4 + CGFloat(nextUnit()) * 1.1
            speedY = 48 + CGFloat(nextUnit()) * 24
            alpha = 0.45 + CGFloat(nextUnit()) * 0.25
        case 1:
            radius = 2.2 + CGFloat(nextUnit()) * 1.3
            speedY = 74 + CGFloat(nextUnit()) * 32
            alpha = 0.68 + CGFloat(nextUnit()) * 0.22
        default:
            radius = 3.2 + CGFloat(nextUnit()) * 1.7
            speedY = 104 + CGFloat(nextUnit()) * 42
            alpha = 0.82 + CGFloat(nextUnit()) * 0.16
        }

        let x = CGFloat(nextUnit()) * boundsSize.width
        let y = randomY
            ? CGFloat(nextUnit()) * boundsSize.height
            : boundsSize.height + CGFloat(nextUnit()) * 24.0

        return SnowFlake(
            x: x,
            y: y,
            radius: radius,
            speedY: speedY,
            depth: depth,
            alpha: alpha,
            phase: nextUnit() * .pi * 2.0,
            flutterAmp: 10.0 + CGFloat(nextUnit()) * 16.0,
            flutterFreq: 1.2 + nextUnit() * 1.8
        )
    }

    private func depthWindFactor(_ depth: Int) -> CGFloat {
        switch depth {
        case 0: return 0.55
        case 1: return 0.85
        default: return 1.15
        }
    }

    private func columnIndex(forX x: CGFloat) -> Int {
        guard !desktopHeights.isEmpty else { return 0 }
        let raw = Int(floor(x / columnWidth))
        return max(0, min(desktopHeights.count - 1, raw))
    }

    private func depositSnow(into heights: inout [CGFloat], at col: Int, amount: CGFloat, maxHeight: CGFloat) {
        guard col >= 0, col < heights.count else { return }
        // Spread deposit across center & immediate neighbors for organic rounded growth
        heights[col] = min(maxHeight, heights[col] + amount * 0.55)
        if col > 0 {
            heights[col - 1] = min(maxHeight, heights[col - 1] + amount * 0.225)
        }
        if col + 1 < heights.count {
            heights[col + 1] = min(maxHeight, heights[col + 1] + amount * 0.225)
        }
    }

    private func relaxDrifts(_ heights: inout [CGFloat]) {
        guard heights.count > 2 else { return }
        let threshold: CGFloat = 1.8
        for i in 0..<(heights.count - 1) {
            let diff = heights[i] - heights[i + 1]
            if diff > threshold {
                let flow = (diff - threshold) * 0.25
                heights[i] -= flow
                heights[i + 1] += flow
            } else if diff < -threshold {
                let flow = (-diff - threshold) * 0.25
                heights[i] += flow
                heights[i + 1] -= flow
            }
        }
    }

    private func meltArray(_ heights: inout [CGFloat], by delta: CGFloat) {
        for i in heights.indices where heights[i] > 0 {
            heights[i] = max(0, heights[i] - delta)
        }
    }

    private func resample(_ old: [CGFloat], toCount count: Int) -> [CGFloat] {
        guard count > 0 else { return [] }
        guard !old.isEmpty else { return [CGFloat](repeating: 0, count: count) }
        var out = [CGFloat](repeating: 0, count: count)
        for i in 0..<count {
            let src = min(old.count - 1, (i * old.count) / count)
            out[i] = old[src]
        }
        return out
    }

    private mutating func nextUnit() -> Double {
        rng = rng &* 6364136223846793005 &+ 1442695040888963407
        return Double((rng >> 33) & 0x7FFF_FFFF) / Double(0x7FFF_FFFF)
    }
}
