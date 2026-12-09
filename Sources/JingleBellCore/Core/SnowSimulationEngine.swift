import CoreGraphics
import Foundation

public struct SnowFlake: Equatable, Sendable {
    public var x: CGFloat
    public var y: CGFloat
    public var radius: CGFloat
    public var speedY: CGFloat
    public var maxSpeedY: CGFloat
    public var gravityAccel: CGFloat
    public var depth: Int // 0 = far, 1 = mid, 2 = near
    public var alpha: CGFloat
    public var phase: Double
    public var flutterAmp: CGFloat
    public var flutterFreq: Double
    public var angle: CGFloat
    public var spinSpeed: CGFloat

    public init(
        x: CGFloat,
        y: CGFloat,
        radius: CGFloat,
        speedY: CGFloat,
        maxSpeedY: CGFloat = 220,
        gravityAccel: CGFloat = 12,
        depth: Int,
        alpha: CGFloat,
        phase: Double,
        flutterAmp: CGFloat,
        flutterFreq: Double,
        angle: CGFloat = 0,
        spinSpeed: CGFloat = 0.5
    ) {
        self.x = x
        self.y = y
        self.radius = radius
        self.speedY = speedY
        self.maxSpeedY = maxSpeedY
        self.gravityAccel = gravityAccel
        self.depth = depth
        self.alpha = alpha
        self.phase = phase
        self.flutterAmp = flutterAmp
        self.flutterFreq = flutterFreq
        self.angle = angle
        self.spinSpeed = spinSpeed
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

/// Simulates realistic continuous top-to-bottom snowfall with gravity-driven fall,
/// gentle horizontal wind drift & rotation, and height-mapped snow accumulation on
/// the macOS Dock top edge and desktop bottom edge.
public struct SnowSimulationEngine: Sendable {
    public private(set) var flakes: [SnowFlake] = []
    public private(set) var desktopHeights: [CGFloat] = []
    public private(set) var dockHeights: [CGFloat] = []
    public private(set) var boundsSize: CGSize = .zero
    public private(set) var dockSpan: DockSurfaceSpan?
    public private(set) var isMeltingOut: Bool = false

    public let columnWidth: CGFloat = 4.0
    private var elapsed: Double = 0
    private var spawnAccumulator: Double = 0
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

            if sizeChanged {
                // Clamp existing flakes cleanly into new horizontal bounds without erasing active snowfall
                flakes = flakes.compactMap { flake in
                    guard flake.y <= bounds.height + 60, flake.y >= -20 else { return nil }
                    var updated = flake
                    if updated.x > bounds.width + 16 {
                        updated.x = updated.x.truncatingRemainder(dividingBy: max(1, bounds.width))
                    }
                    return updated
                }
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
        spawnAccumulator = 0
    }

    /// Advances falling snowflakes & accumulation by `dt` seconds.
    /// Returns `true` if any snow drift height changed (requiring path redraw).
    @discardableResult
    public mutating func step(dt: TimeInterval, settings: JingleBellSettings) -> Bool {
        guard boundsSize.width > 10, boundsSize.height > 10 else { return false }

        let clampedDt = min(0.05, max(0.001, dt))
        elapsed += clampedDt

        let snowing = settings.effectiveSnowEnabled
        let targetCount = snowing ? desiredFlakeCount(settings: settings) : 0
        var heightsChanged = false

        // Continuously spawn new snowflakes along the TOP edge (never mid-screen)
        if snowing && targetCount > 0 {
            if flakes.count < targetCount {
                let speedScale = max(0.35, settings.snowfall.speed)
                // Steady stream filling the screen over ~5 seconds as flakes descend
                let flakesPerSecond = max(8.0, Double(targetCount) / (5.0 / speedScale))
                spawnAccumulator += flakesPerSecond * clampedDt
                let toSpawn = min(6, min(targetCount - flakes.count, Int(spawnAccumulator)))
                if toSpawn > 0 {
                    spawnAccumulator -= Double(toSpawn)
                    for _ in 0..<toSpawn {
                        flakes.append(spawnTopFlake(settings: settings))
                    }
                }
            } else if flakes.count > targetCount {
                flakes.removeLast(flakes.count - targetCount)
            }
        } else if !snowing {
            spawnAccumulator = 0
        }

        let windVelX = CGFloat(settings.snowfall.windDirection) * 58.0 * CGFloat(settings.snowfall.speed)
        let speedScale = CGFloat(settings.snowfall.speed)
        let maxDepth = CGFloat(settings.snowfall.maxAccumulationDepth)
        let canAccumulate = snowing && settings.snowfall.accumulateOnDesktopAndDock && !isMeltingOut

        var deposited = false
        var idx = flakes.count - 1
        while idx >= 0 {
            var f = flakes[idx]
            let prevY = f.y

            // Gentle horizontal wind drift & sway; strictly downward gravity-driven Y fall
            let flutterX = CGFloat(sin(elapsed * f.flutterFreq + f.phase)) * f.flutterAmp
            f.speedY = min(f.maxSpeedY, f.speedY + f.gravityAccel * CGFloat(clampedDt))
            f.x += (windVelX * depthWindFactor(f.depth) + flutterX) * CGFloat(clampedDt)
            f.y -= f.speedY * speedScale * CGFloat(clampedDt)
            f.angle += f.spinSpeed * CGFloat(clampedDt)

            // Horizontal wrap so wind-blown snow stays continuous across the viewport
            if f.x < -16 {
                f.x = boundsSize.width + 12
            } else if f.x > boundsSize.width + 16 {
                f.x = -12
            }

            let col = columnIndex(forX: f.x)
            var landed = false

            if let dock = dockSpan, dock.contains(x: f.x), col < dockHeights.count {
                let surfaceY = dock.topY + dockHeights[col]
                if prevY >= surfaceY - 4 && f.y <= surfaceY {
                    landed = true
                    if canAccumulate {
                        depositSnow(into: &dockHeights, at: col, amount: f.radius * 0.42, maxHeight: min(maxDepth * 0.65, 22))
                        deposited = true
                        heightsChanged = true
                    }
                }
            }

            if !landed && col < desktopHeights.count {
                let desktopSurfaceY = canAccumulate ? desktopHeights[col] : 0
                if f.y <= desktopSurfaceY {
                    landed = true
                    if canAccumulate {
                        depositSnow(into: &desktopHeights, at: col, amount: f.radius * 0.48, maxHeight: maxDepth)
                        deposited = true
                        heightsChanged = true
                    }
                }
            }

            if landed || f.y < -f.radius - 4 {
                if snowing && flakes.count <= targetCount {
                    flakes[idx] = spawnTopFlake(settings: settings)
                } else {
                    flakes.remove(at: idx)
                }
            } else {
                flakes[idx] = f
            }
            idx -= 1
        }

        // Smooth drifts only when new snow lands so existing accumulation stays visually stationary
        if deposited {
            relaxDrifts(&desktopHeights)
            relaxDrifts(&dockHeights)
        }

        // Handle gradual melting when requested or auto-melt while stopped
        if isMeltingOut || (settings.snowfall.autoMeltGradually && !snowing && hasAccumulatedSnow) || (settings.effectiveRainEnabled && hasAccumulatedSnow) {
            let meltRate: CGFloat = isMeltingOut ? 7.5 : (settings.effectiveRainEnabled ? 4.5 : 1.2)
            let delta = meltRate * CGFloat(clampedDt)
            if meltArray(&desktopHeights, by: delta) { heightsChanged = true }
            if meltArray(&dockHeights, by: delta) { heightsChanged = true }
            if isMeltingOut && !hasAccumulatedSnow {
                isMeltingOut = false
            }
        }

        return heightsChanged
    }

    public func desiredFlakeCount(settings: JingleBellSettings) -> Int {
        let areaFactor = max(0.5, min(2.0, Double(boundsSize.width * boundsSize.height) / (1440.0 * 900.0)))
        let base = 155.0 * settings.effectiveSnowIntensity * settings.effectiveQuality.particleMultiplier * areaFactor
        return max(16, min(320, Int(base)))
    }

    private mutating func spawnTopFlake(settings: JingleBellSettings) -> SnowFlake {
        let depthRoll = nextUnit()
        let depth: Int
        if settings.snowfall.depthLayersEnabled {
            depth = depthRoll < 0.38 ? 0 : (depthRoll < 0.76 ? 1 : 2)
        } else {
            depth = 1
        }

        let radius: CGFloat
        let speedY: CGFloat
        let maxSpeedY: CGFloat
        let gravityAccel: CGFloat
        let alpha: CGFloat
        switch depth {
        case 0:
            radius = 1.6 + CGFloat(nextUnit()) * 1.1
            speedY = 72 + CGFloat(nextUnit()) * 28
            maxSpeedY = 128
            gravityAccel = 8
            alpha = 0.45 + CGFloat(nextUnit()) * 0.24
        case 1:
            radius = 2.6 + CGFloat(nextUnit()) * 1.4
            speedY = 112 + CGFloat(nextUnit()) * 36
            maxSpeedY = 185
            gravityAccel = 14
            alpha = 0.70 + CGFloat(nextUnit()) * 0.20
        default:
            radius = 4.0 + CGFloat(nextUnit()) * 2.1
            speedY = 154 + CGFloat(nextUnit()) * 46
            maxSpeedY = 250
            gravityAccel = 20
            alpha = 0.85 + CGFloat(nextUnit()) * 0.14
        }

        let x = CGFloat(nextUnit()) * boundsSize.width
        // Spawn strictly along the top edge of the screen
        let y = boundsSize.height + radius + CGFloat(nextUnit()) * 14.0
        let spinDir: CGFloat = nextUnit() < 0.5 ? -1 : 1

        return SnowFlake(
            x: x,
            y: y,
            radius: radius,
            speedY: speedY,
            maxSpeedY: maxSpeedY,
            gravityAccel: gravityAccel,
            depth: depth,
            alpha: alpha,
            phase: nextUnit() * .pi * 2.0,
            flutterAmp: 8.0 + CGFloat(nextUnit()) * 14.0,
            flutterFreq: 1.0 + nextUnit() * 1.4,
            angle: CGFloat(nextUnit() * .pi * 2.0),
            spinSpeed: spinDir * (0.35 + CGFloat(nextUnit()) * 0.95)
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

    @discardableResult
    private func meltArray(_ heights: inout [CGFloat], by delta: CGFloat) -> Bool {
        var changed = false
        for i in heights.indices where heights[i] > 0 {
            heights[i] = max(0, heights[i] - delta)
            changed = true
        }
        return changed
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
