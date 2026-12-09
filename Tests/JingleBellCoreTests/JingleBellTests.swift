import AppKit
import AVFoundation
import Foundation
import SwiftUI
import Testing
@testable import JingleBellCore

@MainActor
private final class MockChristmasSoundPlayer: ChristmasSoundPlaying {
    var isAmbientWindPlaying: Bool = false
    var isPreviewPlaying: Bool = false
    var syncedSettings: [SoundSettings] = []
    var playedEffects: [ChristmasSoundKind] = []
    var stopAllCount: Int = 0

    func soundURL(for kind: ChristmasSoundKind) -> URL? { nil }

    func sync(with settings: SoundSettings) {
        syncedSettings.append(settings)
        isAmbientWindPlaying = !settings.mutedAll && settings.windEnabled && settings.masterVolume > 0
    }

    func playEffect(_ kind: ChristmasSoundKind, settings: SoundSettings) {
        guard !settings.mutedAll else { return }
        playedEffects.append(kind)
    }

    func preview(_ kind: ChristmasSoundKind, volume: Double) {
        isPreviewPlaying = true
        playedEffects.append(kind)
    }

    func stopAll() {
        isAmbientWindPlaying = false
        isPreviewPlaying = false
        stopAllCount += 1
    }
}

@MainActor
private final class MockLaunchAtLogin: LaunchAtLoginManaging {
    var isEnabled: Bool = false
    func setEnabled(_ enabled: Bool) -> Result<Bool, Error> {
        isEnabled = enabled
        return .success(enabled)
    }
}

@Suite("JingleBell Core Tests")
struct JingleBellTests {
    private func makeDate(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int, _ sec: Int, tz: TimeZone = TimeZone(secondsFromGMT: 0)!) -> (Date, Calendar) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        return (cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min, second: sec))!, cal)
    }

    @Test("Countdown accuracy before, on, and after Christmas Day")
    func countdownAccuracyAndRollover() {
        let calc = CountdownCalculator()

        let (dec20, cal) = makeDate(2026, 12, 20, 12, 30, 15)
        let cd1 = calc.calculate(from: dec20, calendar: cal)
        #expect(!cd1.isChristmasDay)
        #expect(cd1.targetYear == 2026)
        #expect(cd1.days == 4)
        #expect(cd1.hours == 11)
        #expect(cd1.minutes == 29)
        #expect(cd1.seconds == 45)

        let (dec25, _) = makeDate(2026, 12, 25, 9, 0, 0)
        let cd2 = calc.calculate(from: dec25, calendar: cal)
        #expect(cd2.isChristmasDay)
        #expect(cd2.days == 0)

        let (dec26, _) = makeDate(2026, 12, 26, 0, 0, 1)
        let cd3 = calc.calculate(from: dec26, calendar: cal)
        #expect(!cd3.isChristmasDay)
        #expect(cd3.targetYear == 2027)
    }

    @Test("Weather mutual exclusivity prevents rain and snow simultaneously unless mixed")
    func weatherRainSnowExclusivity() {
        var s = JingleBellSettings()
        s.masterOverlayEnabled = true
        s.snowfall.isEnabled = true
        s.weather.activeEffect = .gentleRain
        #expect(!s.effectiveSnowEnabled)
        #expect(s.effectiveRainEnabled)

        s.weather.activeEffect = .mixedSnowAndRain
        #expect(s.effectiveSnowEnabled)
        #expect(s.effectiveRainEnabled)

        s.masterOverlayEnabled = false
        #expect(!s.effectiveSnowEnabled)
        #expect(!s.effectiveRainEnabled)
    }

    @Test("Snow emitter physics respects low-power mode and wind direction")
    func snowEmitterPhysicsAndLowPowerMode() {
        var high = JingleBellSettings()
        high.animationQuality = .high
        high.lowPowerMode = false
        high.snowfall.windDirection = 0.8

        var lowPower = high
        lowPower.lowPowerMode = true

        let cfgHigh = SnowEmitterConfig(settings: high)
        let cfgLow = SnowEmitterConfig(settings: lowPower)

        #expect(cfgHigh.foregroundBirthRate > cfgLow.foregroundBirthRate)
        #expect(cfgHigh.windAccelerationX > 0)
    }

    @Test("Animal simulation lifecycle handles walking, edge turns, and playful hops")
    func animalSimulationLifecycle() {
        var sim = AnimalSimulationEngine()
        var settings = AnimalsSettings(
            isEnabled: true,
            enabledAnimals: [.deer, .rabbit, .penguin],
            frequency: 1.0,
            maxSimultaneous: 3
        )
        sim.syncRoster(with: settings, boundsWidth: 1200)
        #expect(sim.actors.count == 3)

        for _ in 0..<25 {
            _ = sim.step(dt: 0.05, boundsWidth: 1200, settings: settings)
        }
        #expect(sim.actors.allSatisfy { $0.x >= 40 && $0.x <= 1160 })

        settings.isEnabled = false
        _ = sim.step(dt: 0.05, boundsWidth: 1200, settings: settings)
        #expect(sim.actors.isEmpty)
    }

    @Test("Multi-display targeting, normalized placement, and Santa hat Dock strip geometry")
    func displayGeometryAndMultiMonitor() {
        let helper = DisplayGeometryHelper()
        let d1 = DisplayDescriptor(id: 1, frame: CGRect(x: 0, y: 0, width: 1440, height: 900), visibleFrame: CGRect(x: 0, y: 64, width: 1440, height: 811), isPrimary: true)
        let d2 = DisplayDescriptor(id: 2, frame: CGRect(x: 1440, y: 0, width: 1920, height: 1080), visibleFrame: CGRect(x: 1440, y: 0, width: 1920, height: 1055), isPrimary: false)

        #expect(helper.targetDisplays(mode: .allDisplays, from: [d1, d2]).count == 2)
        #expect(helper.targetDisplays(mode: .primaryOnly, from: [d1, d2]).map(\.id) == [1])

        let widgetSize = CGSize(width: 230, height: 295)
        let origin = helper.origin(normalizedX: 0.8, normalizedY: 0.2, widgetSize: widgetSize, within: d1.visibleFrame)
        let back = helper.normalized(from: origin, widgetSize: widgetSize, within: d1.visibleFrame)
        #expect(abs(back.x - 0.8) < 0.01)
        #expect(abs(back.y - 0.2) < 0.01)

        let strip = helper.santaHatStripFrame(for: d1, settings: SantaHatSettings())
        #expect(strip.minY >= d1.frame.minY)
        #expect(strip.width > 100)

        // Default Dock Santa hats disabled to keep Dock clean
        let defaults = JingleBellSettings()
        #expect(defaults.santaHats.isEnabled == false)

        // Overlap prevention nudges Countdown clear of Christmas Tree & macOS Desktop Widgets
        let treeRect = CGRect(x: 1100, y: 120, width: 230, height: 295)
        let desktopWidget1 = CGRect(x: 8, y: 678, width: 180, height: 180)
        let desktopWidget2 = CGRect(x: 188, y: 678, width: 180, height: 180)
        let cdSize = CGSize(width: 248, height: 102)
        let resolvedOrigin = helper.resolveNonOverlappingOrigin(
            candidate: CGPoint(x: 1120, y: 200),
            widgetSize: cdSize,
            avoiding: treeRect,
            within: d1.visibleFrame,
            padding: 16
        )
        let resolvedRect = CGRect(origin: resolvedOrigin, size: cdSize)
        #expect(!resolvedRect.intersects(treeRect))

        let resolvedMultiOrigin = helper.resolveNonOverlappingOrigin(
            candidate: CGPoint(x: 175, y: 700),
            widgetSize: cdSize,
            avoiding: [desktopWidget1, desktopWidget2, treeRect],
            within: d1.visibleFrame,
            padding: 16
        )
        let resolvedMultiRect = CGRect(origin: resolvedMultiOrigin, size: cdSize)
        #expect(!resolvedMultiRect.intersects(desktopWidget1))
        #expect(!resolvedMultiRect.intersects(desktopWidget2))
        #expect(!resolvedMultiRect.intersects(treeRect))

        // Default countdown placement avoids top-left macOS desktop widgets
        let defaultCdOrigin = helper.origin(
            normalizedX: defaults.countdown.normalizedX,
            normalizedY: defaults.countdown.normalizedY,
            widgetSize: cdSize,
            within: d1.visibleFrame
        )
        let defaultCdRect = CGRect(origin: defaultCdOrigin, size: cdSize)
        #expect(!defaultCdRect.intersects(desktopWidget1))
        #expect(!defaultCdRect.intersects(desktopWidget2))
    }

    @Test("Sound defaults are muted and bundled WAV assets load in AVAudioPlayer")
    @MainActor
    func soundsDefaultMutedAndAssetsLoad() throws {
        let defaults = JingleBellSettings()
        #expect(defaults.sounds.mutedAll == true)
        #expect(defaults.sounds.bellsEnabled == false)
        #expect(defaults.sounds.windEnabled == false)
        #expect(defaults.sounds.footstepsEnabled == false)
        #expect(defaults.sounds.notificationChimeEnabled == false)

        let engine = SoundEngine()
        for kind in ChristmasSoundKind.allCases {
            let url = engine.soundURL(for: kind)
            #expect(url != nil)
            if let url {
                let player = try AVAudioPlayer(contentsOf: url)
                #expect(player.duration > 0.5)
            }
        }
    }

    @Test("Settings persistence, sanitization, and controller reset")
    @MainActor
    func settingsPersistenceAndController() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("jinglebell-test-\(UUID().uuidString)")
        let fileURL = tempDir.appendingPathComponent("settings.json")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = SettingsStore(fileURL: fileURL)
        var dirty = JingleBellSettings()
        dirty.snowfall.intensity = 99.0
        dirty.snowfall.speed = -5.0
        dirty.sounds.masterVolume = 4.0
        try store.save(dirty)

        let loaded = store.load()
        #expect(loaded.snowfall.intensity == 1.0)
        #expect(loaded.snowfall.speed == 0.2)
        #expect(loaded.sounds.masterVolume == 1.0)

        let soundMock = MockChristmasSoundPlayer()
        let controller = JingleBellController(
            store: store,
            soundEngine: soundMock,
            launchManager: MockLaunchAtLogin(),
            startClock: false
        )
        controller.selectWeatherEffect(.gentleRain)
        #expect(!controller.settings.snowfall.isEnabled)

        controller.resetToDefaults()
        #expect(controller.settings.weather.activeEffect == .none)
        #expect(controller.settings.sounds.mutedAll == true)
    }

    @Test("Full-screen snowfall distributes across entire screen height and settles on Dock and desktop edges")
    func fullScreenSnowAccumulationMeltAndClear() {
        let helper = DisplayGeometryHelper()
        let display = DisplayDescriptor(
            id: 1,
            frame: CGRect(x: 0, y: 0, width: 1440, height: 900),
            visibleFrame: CGRect(x: 0, y: 72, width: 1440, height: 803),
            isPrimary: true
        )
        let dockSpan = helper.dockSurfaceSpan(for: display, estimatedDockWidth: 640)
        #expect(dockSpan != nil)

        var settings = JingleBellSettings()
        settings.snowfall.isEnabled = true
        settings.snowfall.intensity = 1.0
        settings.snowfall.speed = 2.0
        settings.snowfall.windDirection = 0.4
        settings.snowfall.accumulateOnDesktopAndDock = true
        settings.snowfall.autoMeltGradually = false

        var sim = SnowSimulationEngine()
        sim.configure(bounds: display.frame.size, dockSpan: dockSpan, settings: settings)

        // Step 1 frame: newly spawned flakes must appear at the TOP edge (y >= bounds.height)
        sim.step(dt: 0.05, settings: settings)
        #expect(!sim.flakes.isEmpty)
        let firstFlakeInitialY = sim.flakes[0].y
        let firstFlakeInitialAngle = sim.flakes[0].angle
        #expect(firstFlakeInitialY > display.frame.height - 10)

        // Step multiple frames and track flake #0 moving strictly downward (gravity fall) and rotating
        var prevY = firstFlakeInitialY
        for _ in 0..<15 {
            sim.step(dt: 0.04, settings: settings)
            if sim.flakes[0].y > prevY - 1 {
                // Only allowed if flake already hit bottom and respawned at top
                #expect(sim.flakes[0].y >= display.frame.height)
            }
            prevY = sim.flakes[0].y
        }
        #expect(sim.flakes[0].y < firstFlakeInitialY - 40)
        #expect(sim.flakes[0].angle != firstFlakeInitialAngle)

        // Advance long enough for continuous top-to-bottom snow to span screen height and settle on Dock & desktop bottom
        for _ in 0..<320 {
            sim.step(dt: 0.05, settings: settings)
        }
        let minY = sim.flakes.map(\.y).min() ?? 900
        let maxY = sim.flakes.map(\.y).max() ?? 0
        #expect(minY < 250)
        #expect(maxY > 650)
        #expect(sim.hasAccumulatedSnow)
        #expect(sim.maxDesktopAccumulation > 0.5)
        #expect(sim.maxDockAccumulation > 0.5)

        // With accumulation disabled, snowflakes vanish at bottom and keep respawning at top with zero drift deposit
        var noAccumSim = SnowSimulationEngine()
        var noAccumSettings = settings
        noAccumSettings.snowfall.accumulateOnDesktopAndDock = false
        noAccumSim.configure(bounds: display.frame.size, dockSpan: dockSpan, settings: noAccumSettings)
        for _ in 0..<240 {
            noAccumSim.step(dt: 0.05, settings: noAccumSettings)
        }
        #expect(!noAccumSim.hasAccumulatedSnow)
        #expect(!noAccumSim.flakes.isEmpty)

        // Stopping snowfall preserves settled snow when autoMeltGradually == false
        settings.snowfall.isEnabled = false
        sim.clearFallingFlakes()
        let desktopBeforePause = sim.maxDesktopAccumulation
        for _ in 0..<40 {
            sim.step(dt: 0.05, settings: settings)
        }
        #expect(sim.maxDesktopAccumulation == desktopBeforePause)

        // Gradual melt reduces snow down to zero
        sim.startMelting()
        for _ in 0..<160 {
            sim.step(dt: 0.05, settings: settings)
        }
        #expect(!sim.hasAccumulatedSnow)

        // Clear immediately zeroes both layers
        settings.snowfall.isEnabled = true
        for _ in 0..<260 {
            sim.step(dt: 0.05, settings: settings)
        }
        #expect(sim.hasAccumulatedSnow)
        sim.clearAccumulatedSnow()
        #expect(!sim.hasAccumulatedSnow)
    }

    @Test("Draggable desktop widget handles AppKit hitTest, left-mouse dragging, and context menu actions")
    @MainActor
    func draggableDesktopWidgetDraggingAndMenu() {
        _ = NSApplication.shared
        let initialRect = CGRect(x: 200, y: 300, width: 248, height: 102)
        let window = OverlayWindow(contentRect: initialRect, level: .floating, clickThrough: false)
        let host = DraggableWidgetHostingView(
            rootView: VStack {
                Text("Christmas Countdown")
                Text("15d 04h")
            }
            .frame(width: 248, height: 102)
        )
        window.contentView = host
        window.layoutIfNeeded()

        var dragMoveCount = 0
        var finalEndedOrigin: CGPoint?
        host.onDragMoved = { _ in dragMoveCount += 1 }
        host.onDragEnded = { origin in finalEndedOrigin = origin }

        #expect(window.ignoresMouseEvents == false)
        #expect(window.canBecomeKey == false)
        #expect(host.acceptsFirstMouse(for: nil) == true)

        // Hit-test inside widget must return the hosting view itself so child SwiftUI views don't swallow drags
        let pointInSuperview = host.convert(CGPoint(x: 120, y: 50), to: host.superview)
        #expect(host.hitTest(pointInSuperview) === host)

        let downEvent = NSEvent.mouseEvent(
            with: .leftMouseDown,
            location: CGPoint(x: 120, y: 50),
            modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber,
            context: nil,
            eventNumber: 1,
            clickCount: 1,
            pressure: 1.0
        )!
        host.mouseDown(with: downEvent)

        // Simulate dragging pointer +140pt right and +80pt up relative to current window frame
        let dragEvent = NSEvent.mouseEvent(
            with: .leftMouseDragged,
            location: CGPoint(x: 260, y: 130),
            modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber,
            context: nil,
            eventNumber: 2,
            clickCount: 1,
            pressure: 1.0
        )!
        host.mouseDragged(with: dragEvent)

        let upEvent = NSEvent.mouseEvent(
            with: .leftMouseUp,
            location: CGPoint(x: 120, y: 50),
            modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber,
            context: nil,
            eventNumber: 3,
            clickCount: 1,
            pressure: 0.0
        )!
        host.mouseUp(with: upEvent)

        #expect(dragMoveCount == 1)
        #expect(finalEndedOrigin != nil)
        #expect(window.frame.origin != initialRect.origin)

        let menu = host.menu(for: downEvent)
        #expect(menu?.items.map(\.title) == ["Reset Position", "Hide Widget"])
        window.close()
    }
}
