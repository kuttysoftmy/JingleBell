import Combine
import Foundation

@MainActor
public final class JingleBellController: ObservableObject {
    @Published public var settings: JingleBellSettings
    @Published public private(set) var countdown: ChristmasCountdown
    @Published public private(set) var launchAtLoginError: String?
    @Published public var isRepositionMode: Bool = false

    private let store: JingleBellSettingsPersisting
    private let countdownCalc: CountdownCalculator
    public let soundEngine: ChristmasSoundPlaying
    public let displayManager: DisplayManager
    private let launchManager: LaunchAtLoginManaging
    private var dateProvider: @Sendable () -> Date
    private var calendarProvider: @Sendable () -> Calendar

    private nonisolated(unsafe) var countdownTimer: Timer?
    public var onOverlaysNeedSync: (() -> Void)?
    public var onMeltSnowRequested: (() -> Void)?
    public var onClearSnowRequested: (() -> Void)?

    public init(
        store: JingleBellSettingsPersisting = SettingsStore(),
        countdownCalc: CountdownCalculator = CountdownCalculator(),
        soundEngine: ChristmasSoundPlaying? = nil,
        displayManager: DisplayManager? = nil,
        launchManager: LaunchAtLoginManaging? = nil,
        calendarProvider: @escaping @Sendable () -> Calendar = { Calendar.current },
        dateProvider: @escaping @Sendable () -> Date = { Date() },
        startClock: Bool = true
    ) {
        self.store = store
        self.countdownCalc = countdownCalc
        self.soundEngine = soundEngine ?? SoundEngine()
        self.displayManager = displayManager ?? DisplayManager()
        self.launchManager = launchManager ?? LaunchAtLoginManager()
        self.calendarProvider = calendarProvider
        self.dateProvider = dateProvider

        var loaded = store.load()
        loaded.sanitize()
        self.settings = loaded
        self.countdown = countdownCalc.calculate(from: dateProvider(), calendar: calendarProvider())

        self.displayManager.onDisplaysChanged = { [weak self] in
            self?.onOverlaysNeedSync?()
        }

        if startClock {
            startCountdownClock()
        }
    }

    deinit {
        countdownTimer?.invalidate()
    }

    public func refreshCountdown(now: Date? = nil) {
        countdown = countdownCalc.calculate(from: now ?? dateProvider(), calendar: calendarProvider())
    }

    public func commitSettings(playChime: Bool = false) {
        settings.sanitize()
        try? store.save(settings)
        soundEngine.sync(with: settings.sounds)
        if playChime {
            soundEngine.playEffect(.festiveChime, settings: settings.sounds)
        }
        onOverlaysNeedSync?()
    }

    public func toggleMasterOverlay() {
        settings.masterOverlayEnabled.toggle()
        commitSettings(playChime: settings.masterOverlayEnabled)
    }

    public func setLaunchAtLogin(_ enabled: Bool) {
        switch launchManager.setEnabled(enabled) {
        case .success(let actual):
            settings.launchAtLogin = actual
            launchAtLoginError = nil
        case .failure(let err):
            settings.launchAtLogin = false
            launchAtLoginError = err.localizedDescription
        }
        commitSettings()
    }

    public func toggleAnimal(_ kind: AnimalKind) {
        if settings.animals.enabledAnimals.contains(kind) {
            settings.animals.enabledAnimals.remove(kind)
        } else {
            settings.animals.enabledAnimals.insert(kind)
        }
        commitSettings()
    }

    public func selectWeatherEffect(_ effect: WeatherEffectKind) {
        settings.weather.activeEffect = effect
        // Enforce mutual exclusivity rule unless explicitly mixed:
        if effect == .gentleRain {
            settings.snowfall.isEnabled = false
        } else if effect.includesSnow {
            settings.snowfall.isEnabled = true
        }
        commitSettings()
    }

    public func muteAllSounds() {
        settings.sounds.mutedAll = true
        soundEngine.stopAll()
        commitSettings()
    }

    public func previewSound(_ kind: ChristmasSoundKind) {
        soundEngine.preview(kind, volume: max(0.25, settings.sounds.masterVolume))
    }

    public func meltAccumulatedSnow() {
        onMeltSnowRequested?()
    }

    public func clearAccumulatedSnow() {
        onClearSnowRequested?()
    }

    public func resetToDefaults() {
        soundEngine.stopAll()
        if let fresh = try? store.reset() {
            settings = fresh
        } else {
            settings = JingleBellSettings()
        }
        launchAtLoginError = nil
        isRepositionMode = false
        onOverlaysNeedSync?()
    }

    private func startCountdownClock() {
        countdownTimer?.invalidate()
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshCountdown()
            }
        }
    }
}
