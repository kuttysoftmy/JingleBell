import Foundation

public enum AnimationQuality: String, Codable, CaseIterable, Identifiable, Sendable {
    case low
    case medium
    case high

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .low: return "Low (Battery Saver)"
        case .medium: return "Balanced"
        case .high: return "High (Fluid)"
        }
    }

    public var particleMultiplier: Double {
        switch self {
        case .low: return 0.40
        case .medium: return 0.72
        case .high: return 1.0
        }
    }

    public var frameInterval: TimeInterval {
        switch self {
        case .low: return 1.0 / 20.0
        case .medium: return 1.0 / 30.0
        case .high: return 1.0 / 45.0
        }
    }
}

public enum MultiMonitorMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case allDisplays
    case primaryOnly

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .allDisplays: return "All Displays"
        case .primaryOnly: return "Primary Display Only"
        }
    }
}

public enum OverlayWindowPlacement: String, Codable, CaseIterable, Identifiable, Sendable {
    case aboveWallpaper
    case floatingClickThrough

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .aboveWallpaper: return "Over Wallpaper (Behind Apps)"
        case .floatingClickThrough: return "Floating Over Windows (Click-Through)"
        }
    }
}

public enum AppearancePreference: String, Codable, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

public enum AnimalKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case deer
    case rabbit
    case fox
    case penguin
    case polarBear

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .deer: return "Reindeer"
        case .rabbit: return "Snow Rabbit"
        case .fox: return "Arctic Fox"
        case .penguin: return "Penguin"
        case .polarBear: return "Polar Bear"
        }
    }
}

public enum TreeDesign: String, Codable, CaseIterable, Identifiable, Sendable {
    case classicEvergreen
    case frostedPine
    case goldenSpruce

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .classicEvergreen: return "Classic Evergreen"
        case .frostedPine: return "Frosted Alpine Pine"
        case .goldenSpruce: return "Golden Royal Spruce"
        }
    }
}

public enum TreeSize: String, Codable, CaseIterable, Identifiable, Sendable {
    case small
    case medium
    case large

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .small: return "Small"
        case .medium: return "Medium"
        case .large: return "Large"
        }
    }

    public var canvasSize: CGSize {
        switch self {
        case .small: return CGSize(width: 170, height: 220)
        case .medium: return CGSize(width: 230, height: 295)
        case .large: return CGSize(width: 300, height: 380)
        }
    }
}

public enum WeatherEffectKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case none
    case snow
    case lightSnow
    case heavySnow
    case gentleRain
    case winterWind
    case ambientSparkle
    case mixedSnowAndRain

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .none: return "Clear Sky (Off)"
        case .snow: return "Classic Snow"
        case .lightSnow: return "Light Snow"
        case .heavySnow: return "Heavy Snow"
        case .gentleRain: return "Gentle Rain"
        case .winterWind: return "Winter Wind"
        case .ambientSparkle: return "Ambient Sparkles"
        case .mixedSnowAndRain: return "Mixed Snow & Rain (Explicit)"
        }
    }

    public var includesSnow: Bool {
        switch self {
        case .snow, .lightSnow, .heavySnow, .mixedSnowAndRain: return true
        default: return false
        }
    }

    public var includesRain: Bool {
        switch self {
        case .gentleRain, .mixedSnowAndRain: return true
        default: return false
        }
    }
}

public enum ChristmasSoundKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case christmasBells = "christmas_bells"
    case winterWind = "winter_wind"
    case snowFootsteps = "snow_footsteps"
    case festiveChime = "festive_chime"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .christmasBells: return "Gentle Christmas Bells"
        case .winterWind: return "Winter Wind Ambience"
        case .snowFootsteps: return "Snow Footsteps"
        case .festiveChime: return "Festive Notification Chime"
        }
    }

    public var fileName: String { "\(rawValue).wav" }
}

public struct SnowfallSettings: Codable, Equatable, Sendable {
    public var isEnabled: Bool
    public var intensity: Double
    public var speed: Double
    public var windDirection: Double
    public var depthLayersEnabled: Bool
    public var accumulateOnDesktopAndDock: Bool
    public var maxAccumulationDepth: Double
    public var autoMeltGradually: Bool

    public init(
        isEnabled: Bool = true,
        intensity: Double = 0.65,
        speed: Double = 1.0,
        windDirection: Double = 0.25,
        depthLayersEnabled: Bool = true,
        accumulateOnDesktopAndDock: Bool = true,
        maxAccumulationDepth: Double = 28.0,
        autoMeltGradually: Bool = false
    ) {
        self.isEnabled = isEnabled
        self.intensity = max(0.05, min(1.0, intensity))
        self.speed = max(0.2, min(2.5, speed))
        self.windDirection = max(-1.0, min(1.0, windDirection))
        self.depthLayersEnabled = depthLayersEnabled
        self.accumulateOnDesktopAndDock = accumulateOnDesktopAndDock
        self.maxAccumulationDepth = max(8.0, min(56.0, maxAccumulationDepth))
        self.autoMeltGradually = autoMeltGradually
    }
}

public struct AnimalsSettings: Codable, Equatable, Sendable {
    public var isEnabled: Bool
    public var enabledAnimals: Set<AnimalKind>
    public var frequency: Double
    public var maxSimultaneous: Int

    public init(
        isEnabled: Bool = true,
        enabledAnimals: Set<AnimalKind> = Set(AnimalKind.allCases),
        frequency: Double = 1.0,
        maxSimultaneous: Int = 3
    ) {
        self.isEnabled = isEnabled
        self.enabledAnimals = enabledAnimals
        self.frequency = max(0.2, min(2.0, frequency))
        self.maxSimultaneous = max(1, min(6, maxSimultaneous))
    }
}

public struct ChristmasTreeSettings: Codable, Equatable, Sendable {
    public var isEnabled: Bool
    public var design: TreeDesign
    public var size: TreeSize
    public var twinklingLights: Bool
    public var showStar: Bool
    public var showOrnaments: Bool
    public var showGiftBoxes: Bool
    public var normalizedX: Double
    public var normalizedY: Double

    public init(
        isEnabled: Bool = true,
        design: TreeDesign = .classicEvergreen,
        size: TreeSize = .medium,
        twinklingLights: Bool = true,
        showStar: Bool = true,
        showOrnaments: Bool = true,
        showGiftBoxes: Bool = true,
        normalizedX: Double = 0.88,
        normalizedY: Double = 0.14
    ) {
        self.isEnabled = isEnabled
        self.design = design
        self.size = size
        self.twinklingLights = twinklingLights
        self.showStar = showStar
        self.showOrnaments = showOrnaments
        self.showGiftBoxes = showGiftBoxes
        self.normalizedX = max(0.05, min(0.95, normalizedX))
        self.normalizedY = max(0.05, min(0.95, normalizedY))
    }
}

public struct SantaHatSettings: Codable, Equatable, Sendable {
    public var isEnabled: Bool
    public var hatScale: Double
    public var offsetX: Double
    public var offsetY: Double
    public var hatCountAlongDock: Int
    public var decorateJingleBellDockIcon: Bool

    public init(
        isEnabled: Bool = true,
        hatScale: Double = 1.0,
        offsetX: Double = 0.0,
        offsetY: Double = 0.0,
        hatCountAlongDock: Int = 7,
        decorateJingleBellDockIcon: Bool = true
    ) {
        self.isEnabled = isEnabled
        self.hatScale = max(0.5, min(2.0, hatScale))
        self.offsetX = max(-60.0, min(60.0, offsetX))
        self.offsetY = max(-40.0, min(80.0, offsetY))
        self.hatCountAlongDock = max(1, min(14, hatCountAlongDock))
        self.decorateJingleBellDockIcon = decorateJingleBellDockIcon
    }
}

public struct CountdownSettings: Codable, Equatable, Sendable {
    public var showDesktopWidget: Bool
    public var showMenuBarCountdown: Bool
    public var normalizedX: Double
    public var normalizedY: Double

    public init(
        showDesktopWidget: Bool = true,
        showMenuBarCountdown: Bool = true,
        normalizedX: Double = 0.12,
        normalizedY: Double = 0.84
    ) {
        self.showDesktopWidget = showDesktopWidget
        self.showMenuBarCountdown = showMenuBarCountdown
        self.normalizedX = max(0.05, min(0.95, normalizedX))
        self.normalizedY = max(0.05, min(0.95, normalizedY))
    }
}

public struct WeatherSettings: Codable, Equatable, Sendable {
    public var activeEffect: WeatherEffectKind
    public var rainIntensity: Double
    public var windIntensity: Double
    public var sparkleIntensity: Double

    public init(
        activeEffect: WeatherEffectKind = .none,
        rainIntensity: Double = 0.55,
        windIntensity: Double = 0.50,
        sparkleIntensity: Double = 0.60
    ) {
        self.activeEffect = activeEffect
        self.rainIntensity = max(0.1, min(1.0, rainIntensity))
        self.windIntensity = max(0.1, min(1.0, windIntensity))
        self.sparkleIntensity = max(0.1, min(1.0, sparkleIntensity))
    }
}

public struct SoundSettings: Codable, Equatable, Sendable {
    public var mutedAll: Bool
    public var masterVolume: Double
    public var bellsEnabled: Bool
    public var windEnabled: Bool
    public var footstepsEnabled: Bool
    public var notificationChimeEnabled: Bool

    public init(
        mutedAll: Bool = true,
        masterVolume: Double = 0.45,
        bellsEnabled: Bool = false,
        windEnabled: Bool = false,
        footstepsEnabled: Bool = false,
        notificationChimeEnabled: Bool = false
    ) {
        self.mutedAll = mutedAll
        self.masterVolume = max(0.0, min(1.0, masterVolume))
        self.bellsEnabled = bellsEnabled
        self.windEnabled = windEnabled
        self.footstepsEnabled = footstepsEnabled
        self.notificationChimeEnabled = notificationChimeEnabled
    }
}

public struct JingleBellSettings: Codable, Equatable, Sendable {
    public var schemaVersion: Int
    public var masterOverlayEnabled: Bool
    public var overlayPlacement: OverlayWindowPlacement
    public var multiMonitorMode: MultiMonitorMode
    public var animationQuality: AnimationQuality
    public var lowPowerMode: Bool
    public var launchAtLogin: Bool
    public var startMinimizedToMenuBar: Bool
    public var appearance: AppearancePreference
    public var snowfall: SnowfallSettings
    public var animals: AnimalsSettings
    public var tree: ChristmasTreeSettings
    public var santaHats: SantaHatSettings
    public var countdown: CountdownSettings
    public var weather: WeatherSettings
    public var sounds: SoundSettings

    public init(
        schemaVersion: Int = 1,
        masterOverlayEnabled: Bool = true,
        overlayPlacement: OverlayWindowPlacement = .aboveWallpaper,
        multiMonitorMode: MultiMonitorMode = .allDisplays,
        animationQuality: AnimationQuality = .high,
        lowPowerMode: Bool = false,
        launchAtLogin: Bool = false,
        startMinimizedToMenuBar: Bool = false,
        appearance: AppearancePreference = .system,
        snowfall: SnowfallSettings = SnowfallSettings(),
        animals: AnimalsSettings = AnimalsSettings(),
        tree: ChristmasTreeSettings = ChristmasTreeSettings(),
        santaHats: SantaHatSettings = SantaHatSettings(),
        countdown: CountdownSettings = CountdownSettings(),
        weather: WeatherSettings = WeatherSettings(),
        sounds: SoundSettings = SoundSettings()
    ) {
        self.schemaVersion = schemaVersion
        self.masterOverlayEnabled = masterOverlayEnabled
        self.overlayPlacement = overlayPlacement
        self.multiMonitorMode = multiMonitorMode
        self.animationQuality = animationQuality
        self.lowPowerMode = lowPowerMode
        self.launchAtLogin = launchAtLogin
        self.startMinimizedToMenuBar = startMinimizedToMenuBar
        self.appearance = appearance
        self.snowfall = snowfall
        self.animals = animals
        self.tree = tree
        self.santaHats = santaHats
        self.countdown = countdown
        self.weather = weather
        self.sounds = sounds
    }

    public mutating func sanitize() {
        snowfall.intensity = max(0.05, min(1.0, snowfall.intensity))
        snowfall.speed = max(0.2, min(2.5, snowfall.speed))
        snowfall.windDirection = max(-1.0, min(1.0, snowfall.windDirection))
        snowfall.maxAccumulationDepth = max(8.0, min(56.0, snowfall.maxAccumulationDepth))
        animals.frequency = max(0.2, min(2.0, animals.frequency))
        animals.maxSimultaneous = max(1, min(6, animals.maxSimultaneous))
        tree.normalizedX = max(0.05, min(0.95, tree.normalizedX))
        tree.normalizedY = max(0.05, min(0.95, tree.normalizedY))
        santaHats.hatScale = max(0.5, min(2.0, santaHats.hatScale))
        santaHats.offsetX = max(-60.0, min(60.0, santaHats.offsetX))
        santaHats.offsetY = max(-40.0, min(80.0, santaHats.offsetY))
        santaHats.hatCountAlongDock = max(1, min(14, santaHats.hatCountAlongDock))
        countdown.normalizedX = max(0.05, min(0.95, countdown.normalizedX))
        countdown.normalizedY = max(0.05, min(0.95, countdown.normalizedY))
        weather.rainIntensity = max(0.1, min(1.0, weather.rainIntensity))
        weather.windIntensity = max(0.1, min(1.0, weather.windIntensity))
        weather.sparkleIntensity = max(0.1, min(1.0, weather.sparkleIntensity))
        sounds.masterVolume = max(0.0, min(1.0, sounds.masterVolume))
    }

    /// Resolves whether snow and rain should render without letting rain and snow run together
    /// unless the user explicitly selected `.mixedSnowAndRain`.
    public var effectiveSnowEnabled: Bool {
        guard masterOverlayEnabled else { return false }
        if weather.activeEffect == .gentleRain {
            return false
        }
        return snowfall.isEnabled || weather.activeEffect.includesSnow
    }

    public var effectiveRainEnabled: Bool {
        guard masterOverlayEnabled else { return false }
        return weather.activeEffect.includesRain
    }

    public var effectiveSnowIntensity: Double {
        switch weather.activeEffect {
        case .lightSnow: return min(snowfall.intensity, 0.35)
        case .heavySnow: return max(snowfall.intensity, 0.90)
        case .mixedSnowAndRain: return snowfall.intensity * 0.75
        default: return snowfall.intensity
        }
    }

    public var effectiveQuality: AnimationQuality {
        lowPowerMode ? .low : animationQuality
    }
}
