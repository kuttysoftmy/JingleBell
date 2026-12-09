import AppKit
import JingleBellCore
import SwiftUI

@MainActor
final class OverlayManager: NSObject, NSWindowDelegate {
    private let controller: JingleBellController
    private let geometry = DisplayGeometryHelper()

    private var snowWindows: [UInt32: (window: OverlayWindow, view: SnowfallOverlayView)] = [:]
    private var weatherWindows: [UInt32: (window: OverlayWindow, view: WeatherOverlayView)] = [:]
    private var animalWindows: [UInt32: OverlayWindow] = [:]
    private var santaWindows: [UInt32: OverlayWindow] = [:]

    private var treeWindow: OverlayWindow?
    private var countdownWindow: OverlayWindow?
    private var activeTargetDisplayFrame: CGRect = .zero

    init(controller: JingleBellController) {
        self.controller = controller
        super.init()
        self.controller.onOverlaysNeedSync = { [weak self] in
            self?.syncAllOverlays()
        }
        self.controller.onMeltSnowRequested = { [weak self] in
            guard let self else { return }
            for (_, pair) in self.snowWindows {
                pair.view.meltSnow()
            }
        }
        self.controller.onClearSnowRequested = { [weak self] in
            guard let self else { return }
            for (_, pair) in self.snowWindows {
                pair.view.clearSnow()
            }
            self.syncAllOverlays()
        }
    }

    func syncAllOverlays() {
        let settings = controller.settings
        let allDisplays = controller.displayManager.displays
        let targets = geometry.targetDisplays(mode: settings.multiMonitorMode, from: allDisplays)
        let targetIDs = Set(targets.map(\.id))

        let desktopAboveLevel = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        let decoAboveLevel = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 2)
        let atmosphereLevel: NSWindow.Level = settings.overlayPlacement == .aboveWallpaper ? desktopAboveLevel : .floating
        let foregroundLevel: NSWindow.Level = settings.overlayPlacement == .aboveWallpaper ? decoAboveLevel : .floating
        let dockHatLevel = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)) + 1)

        // Clean up windows for disconnected / untargeted displays
        cleanupRemoved(from: &snowWindows, keeping: targetIDs) { $0.window }
        cleanupRemoved(from: &weatherWindows, keeping: targetIDs) { $0.window }
        cleanupRemoved(from: &animalWindows, keeping: targetIDs) { $0 }
        cleanupRemoved(from: &santaWindows, keeping: targetIDs) { $0 }

        guard settings.masterOverlayEnabled else {
            hideAll()
            SantaHatDockIconComposer.apply(enabled: false)
            return
        }

        // 1. Snowfall & Dock/desktop accumulation per display
        for display in targets {
            let entry = snowWindows[display.id] ?? {
                let win = OverlayWindow(contentRect: display.frame, level: atmosphereLevel, clickThrough: true)
                let view = SnowfallOverlayView(frame: CGRect(origin: .zero, size: display.frame.size))
                win.contentView = view
                let pair = (win, view)
                snowWindows[display.id] = pair
                return pair
            }()
            let dockSpan = geometry.dockSurfaceSpan(for: display)
            // Use Dock-above level only if user chose floatingClickThrough OR stay at atmosphereLevel so clicks never block
            entry.window.level = settings.overlayPlacement == .floatingClickThrough ? dockHatLevel : atmosphereLevel
            entry.window.setFrame(display.frame, display: true)
            entry.view.frame = CGRect(origin: .zero, size: display.frame.size)
            entry.view.update(settings: settings, dockSpan: dockSpan)
            if settings.effectiveSnowEnabled || entry.view.hasAccumulatedSnow {
                entry.window.orderFrontRegardless()
            } else {
                entry.window.orderOut(nil)
            }
        }

        // 2. Weather effects per display
        let hasWeather = settings.weather.activeEffect != .none && settings.weather.activeEffect != .snow && settings.weather.activeEffect != .lightSnow && settings.weather.activeEffect != .heavySnow
        for display in targets {
            let entry = weatherWindows[display.id] ?? {
                let win = OverlayWindow(contentRect: display.frame, level: atmosphereLevel, clickThrough: true)
                let view = WeatherOverlayView(frame: CGRect(origin: .zero, size: display.frame.size))
                win.contentView = view
                let pair = (win, view)
                weatherWindows[display.id] = pair
                return pair
            }()
            entry.window.level = atmosphereLevel
            entry.window.setFrame(display.frame, display: true)
            entry.view.frame = CGRect(origin: .zero, size: display.frame.size)
            entry.view.update(settings: settings)
            if hasWeather {
                entry.window.orderFrontRegardless()
            } else {
                entry.window.orderOut(nil)
            }
        }

        // 3. Winter animals band along bottom/Dock top edge per display
        let animalsActive = settings.animals.isEnabled && !settings.animals.enabledAnimals.isEmpty
        for display in targets {
            let bandY = display.bottomDockInset > 8 ? (display.frame.minY + display.bottomDockInset - 4) : display.visibleFrame.minY
            let bandRect = CGRect(x: display.frame.minX, y: bandY, width: display.frame.width, height: 78)
            let win = animalWindows[display.id] ?? {
                let w = OverlayWindow(contentRect: bandRect, level: foregroundLevel, clickThrough: true)
                w.contentView = NSHostingView(rootView: AnimalsOverlayView(controller: controller))
                animalWindows[display.id] = w
                return w
            }()
            win.level = foregroundLevel
            win.setFrame(bandRect, display: true)
            if animalsActive {
                win.orderFrontRegardless()
            } else {
                win.orderOut(nil)
            }
        }

        // 4. Santa Hats Dock Overlay Strip + JingleBell Dock Icon
        SantaHatDockIconComposer.apply(enabled: settings.santaHats.isEnabled && settings.santaHats.decorateJingleBellDockIcon)
        for display in targets {
            let stripRect = geometry.santaHatStripFrame(for: display, settings: settings.santaHats)
            let win = santaWindows[display.id] ?? {
                let w = OverlayWindow(contentRect: stripRect, level: dockHatLevel, clickThrough: true)
                w.contentView = NSHostingView(rootView: SantaHatOverlayView(settings: settings.santaHats))
                santaWindows[display.id] = w
                return w
            }()
            win.level = dockHatLevel
            win.setFrame(stripRect, display: true)
            if let host = win.contentView as? NSHostingView<SantaHatOverlayView> {
                host.rootView = SantaHatOverlayView(settings: settings.santaHats)
            }
            if settings.santaHats.isEnabled {
                win.orderFrontRegardless()
            } else {
                win.orderOut(nil)
            }
        }

        // 5. Christmas Tree & Countdown Widget on Primary Display
        guard let primary = targets.first(where: \.isPrimary) ?? targets.first else { return }
        activeTargetDisplayFrame = primary.visibleFrame

        let repositionable = controller.isRepositionMode
        let treeSize = settings.tree.size.canvasSize
        let treeOrigin = geometry.origin(
            normalizedX: settings.tree.normalizedX,
            normalizedY: settings.tree.normalizedY,
            widgetSize: treeSize,
            within: primary.visibleFrame
        )
        let treeRect = CGRect(origin: treeOrigin, size: treeSize)
        if treeWindow == nil {
            let w = OverlayWindow(contentRect: treeRect, level: foregroundLevel, clickThrough: !repositionable)
            w.delegate = self
            w.contentView = NSHostingView(rootView: ChristmasTreeOverlayView(controller: controller))
            treeWindow = w
        }
        if let tw = treeWindow {
            tw.level = repositionable ? .floating : foregroundLevel
            tw.ignoresMouseEvents = !repositionable
            tw.isMovableByWindowBackground = repositionable
            tw.setFrame(treeRect, display: true)
            if settings.tree.isEnabled {
                tw.orderFrontRegardless()
            } else {
                tw.orderOut(nil)
            }
        }

        let cdSize = CGSize(width: 248, height: 96)
        let cdOrigin = geometry.origin(
            normalizedX: settings.countdown.normalizedX,
            normalizedY: settings.countdown.normalizedY,
            widgetSize: cdSize,
            within: primary.visibleFrame
        )
        let cdRect = CGRect(origin: cdOrigin, size: cdSize)
        if countdownWindow == nil {
            let w = OverlayWindow(contentRect: cdRect, level: foregroundLevel, clickThrough: !repositionable)
            w.delegate = self
            w.contentView = NSHostingView(rootView: CountdownOverlayView(controller: controller))
            countdownWindow = w
        }
        if let cw = countdownWindow {
            cw.level = repositionable ? .floating : foregroundLevel
            cw.ignoresMouseEvents = !repositionable
            cw.isMovableByWindowBackground = repositionable
            cw.setFrame(cdRect, display: true)
            if settings.countdown.showDesktopWidget {
                cw.orderFrontRegardless()
            } else {
                cw.orderOut(nil)
            }
        }
    }

    func hideAll() {
        for (_, pair) in snowWindows {
            var disabled = controller.settings
            disabled.masterOverlayEnabled = false
            pair.view.update(settings: disabled, dockSpan: nil)
            pair.window.orderOut(nil)
        }
        for (_, pair) in weatherWindows {
            pair.view.update(settings: {
                var s = controller.settings
                s.masterOverlayEnabled = false
                return s
            }())
            pair.window.orderOut(nil)
        }
        for (_, w) in animalWindows { w.orderOut(nil) }
        for (_, w) in santaWindows { w.orderOut(nil) }
        treeWindow?.orderOut(nil)
        countdownWindow?.orderOut(nil)
    }

    func windowDidMove(_ notification: Notification) {
        guard controller.isRepositionMode, activeTargetDisplayFrame.width > 0 else { return }
        guard let moved = notification.object as? NSWindow else { return }
        if moved === treeWindow {
            let norm = geometry.normalized(
                from: moved.frame.origin,
                widgetSize: moved.frame.size,
                within: activeTargetDisplayFrame
            )
            controller.settings.tree.normalizedX = norm.x
            controller.settings.tree.normalizedY = norm.y
            controller.commitSettings()
        } else if moved === countdownWindow {
            let norm = geometry.normalized(
                from: moved.frame.origin,
                widgetSize: moved.frame.size,
                within: activeTargetDisplayFrame
            )
            controller.settings.countdown.normalizedX = norm.x
            controller.settings.countdown.normalizedY = norm.y
            controller.commitSettings()
        }
    }

    private func cleanupRemoved<T>(from map: inout [UInt32: T], keeping ids: Set<UInt32>, windowOf: (T) -> NSWindow) {
        for key in Array(map.keys) where !ids.contains(key) {
            if let item = map.removeValue(forKey: key) {
                windowOf(item).orderOut(nil)
                windowOf(item).close()
            }
        }
    }
}
