import Foundation

public struct AnimalActor: Identifiable, Equatable, Sendable {
    public enum BehaviorState: String, Equatable, Sendable {
        case walking
        case idle
        case playfulHop
    }

    public let id: UUID
    public var kind: AnimalKind
    public var x: CGFloat
    public var yJumpOffset: CGFloat
    public var speed: CGFloat
    public var facingRight: Bool
    public var state: BehaviorState
    public var phase: Double
    public var stateTimeRemaining: TimeInterval

    public init(
        id: UUID = UUID(),
        kind: AnimalKind,
        x: CGFloat,
        yJumpOffset: CGFloat = 0,
        speed: CGFloat,
        facingRight: Bool,
        state: BehaviorState = .walking,
        phase: Double = 0,
        stateTimeRemaining: TimeInterval = 4.0
    ) {
        self.id = id
        self.kind = kind
        self.x = x
        self.yJumpOffset = yJumpOffset
        self.speed = speed
        self.facingRight = facingRight
        self.state = state
        self.phase = phase
        self.stateTimeRemaining = stateTimeRemaining
    }
}

public struct AnimalSimulationEngine: Sendable {
    public private(set) var actors: [AnimalActor] = []
    private var spawnCooldown: TimeInterval = 0

    public init() {}

    public mutating func syncRoster(with settings: AnimalsSettings, boundsWidth: CGFloat) {
        guard settings.isEnabled, !settings.enabledAnimals.isEmpty else {
            actors.removeAll()
            return
        }

        actors.removeAll { !settings.enabledAnimals.contains($0.kind) }

        let targetCount = min(settings.maxSimultaneous, settings.enabledAnimals.count)
        let orderedPool = AnimalKind.allCases.filter { settings.enabledAnimals.contains($0) }

        while actors.count < targetCount, !orderedPool.isEmpty {
            let nextKind = orderedPool.first(where: { k in !actors.contains(where: { $0.kind == k }) }) ?? orderedPool.randomElement()!
            actors.append(makeActor(kind: nextKind, boundsWidth: max(400, boundsWidth), index: actors.count))
        }
        if actors.count > targetCount {
            actors = Array(actors.prefix(targetCount))
        }
    }

    public mutating func step(dt: TimeInterval, boundsWidth: CGFloat, settings: AnimalsSettings) -> Bool {
        guard settings.isEnabled, !settings.enabledAnimals.isEmpty, boundsWidth > 120 else {
            if !actors.isEmpty { actors.removeAll() }
            return false
        }

        if actors.isEmpty {
            syncRoster(with: settings, boundsWidth: boundsWidth)
        }

        let clampedDt = min(0.1, max(0.001, dt))
        let margin: CGFloat = 48
        var triggeredHop = false

        for idx in actors.indices {
            actors[idx].stateTimeRemaining -= clampedDt
            actors[idx].phase += clampedDt * (actors[idx].state == .idle ? 2.2 : 5.4)

            switch actors[idx].state {
            case .walking:
                let dir: CGFloat = actors[idx].facingRight ? 1.0 : -1.0
                actors[idx].x += dir * actors[idx].speed * CGFloat(clampedDt) * CGFloat(settings.frequency)
                actors[idx].yJumpOffset = actors[idx].kind == .rabbit
                    ? abs(CGFloat(sin(actors[idx].phase * 1.4))) * 9.0
                    : 0

                if actors[idx].x >= boundsWidth - margin {
                    actors[idx].x = boundsWidth - margin
                    actors[idx].facingRight = false
                } else if actors[idx].x <= margin {
                    actors[idx].x = margin
                    actors[idx].facingRight = true
                }

                // Playful interaction if close to another animal
                if actors.count > 1 && actors[idx].stateTimeRemaining < 1.2 {
                    let nearAnother = actors.indices.contains { j in
                        j != idx && abs(actors[j].x - actors[idx].x) < 64
                    }
                    if nearAnother {
                        actors[idx].state = .playfulHop
                        actors[idx].stateTimeRemaining = 1.1
                        triggeredHop = true
                        continue
                    }
                }

                if actors[idx].stateTimeRemaining <= 0 {
                    actors[idx].state = .idle
                    actors[idx].yJumpOffset = 0
                    actors[idx].stateTimeRemaining = Double.random(in: 2.0...4.5)
                }

            case .idle:
                actors[idx].yJumpOffset = 0
                if actors[idx].stateTimeRemaining <= 0 {
                    if Bool.random() && Int.random(in: 0...4) == 0 {
                        actors[idx].state = .playfulHop
                        actors[idx].stateTimeRemaining = 1.0
                        triggeredHop = true
                    } else {
                        actors[idx].state = .walking
                        if Int.random(in: 0...3) == 0 {
                            actors[idx].facingRight.toggle()
                        }
                        actors[idx].stateTimeRemaining = Double.random(in: 4.5...9.0)
                    }
                }

            case .playfulHop:
                let progress = max(0.0, min(1.0, 1.0 - actors[idx].stateTimeRemaining / 1.1))
                actors[idx].yJumpOffset = CGFloat(sin(progress * .pi * 2.0)) * 18.0
                if actors[idx].yJumpOffset < 0 { actors[idx].yJumpOffset = -actors[idx].yJumpOffset }
                if actors[idx].stateTimeRemaining <= 0 {
                    actors[idx].yJumpOffset = 0
                    actors[idx].state = .walking
                    actors[idx].stateTimeRemaining = Double.random(in: 4.0...8.0)
                }
            }
        }

        spawnCooldown -= clampedDt
        if spawnCooldown <= 0 {
            spawnCooldown = 14.0 / max(0.4, settings.frequency)
        }
        return triggeredHop
    }

    private func makeActor(kind: AnimalKind, boundsWidth: CGFloat, index: Int) -> AnimalActor {
        let baseSpeed: CGFloat
        switch kind {
        case .deer: baseSpeed = 38
        case .rabbit: baseSpeed = 44
        case .fox: baseSpeed = 42
        case .penguin: baseSpeed = 28
        case .polarBear: baseSpeed = 24
        }
        let spacing = boundsWidth / CGFloat(max(2, 4))
        let startX = min(boundsWidth - 60, max(60, spacing * CGFloat(index + 1)))
        return AnimalActor(
            kind: kind,
            x: startX,
            speed: baseSpeed,
            facingRight: index % 2 == 0,
            state: .walking,
            phase: Double(index) * 0.9,
            stateTimeRemaining: Double.random(in: 3.5...7.5)
        )
    }
}

public struct SnowEmitterConfig: Equatable, Sendable {
    public let foregroundBirthRate: Float
    public let backgroundBirthRate: Float
    public let baseVelocity: CGFloat
    public let windAccelerationX: CGFloat

    public init(settings: JingleBellSettings) {
        let qualityScale = settings.effectiveQuality.particleMultiplier
        let intensity = settings.effectiveSnowIntensity
        self.foregroundBirthRate = Float(max(4.0, intensity * 48.0 * qualityScale))
        self.backgroundBirthRate = settings.snowfall.depthLayersEnabled
            ? Float(max(4.0, intensity * 72.0 * qualityScale))
            : 0.0
        self.baseVelocity = CGFloat(42.0 * settings.snowfall.speed)
        self.windAccelerationX = CGFloat(settings.snowfall.windDirection * 38.0)
    }
}
