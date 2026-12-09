import AppKit
import JingleBellCore
import SwiftUI

@MainActor
final class OverlayManager: NSObject {
    private let controller: JingleBellController
    private let geometry = DisplayGeometryHelper()

    private var snowWindows: [UInt32: (window: OverlayWindow, view: SnowfallOverlayView)] = [:]
    private var weatherWindows: [UInt32: (window: OverlayWindow, view: WeatherOverlayView)] = [:]
    private var animalWindows: [UInt32: OverlayWindow] = [:]

    private var treeWindow: OverlayWindow?
    private var countdownWindow: OverlayWindow?
    private var activeTargetDisplayFrame: CGRect = .zero
    private var isUserDraggingWidget = false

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
        let decoAboveLevel = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 3)
        let atmosphereLevel: NSWindow.Level = settings.overlayPlacement == .aboveWallpaper ? desktopAboveLevel : .floating
        let foregroundLevel: NSWindow.Level = settings.overlayPlacement == .aboveWallpaper ? decoAboveLevel : .floating
        let dockHatLevel = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)) + 1)

        cleanupRemoved(from: &snowWindows, keeping: targetIDs) { $0.window }
        cleanupRemoved(from: &weatherWindows, keeping: targetIDs) { $0.window }
        cleanupRemoved(from: &animalWindows, keeping: targetIDs) { $0 }

        guard settings.masterOverlayEnabled else {
            hideAll()
            SantaHatDockIconComposer.apply(enabled: false)
            return
        }

        // 1. Full-screen Snowfall & Dock/desktop accumulation per display (click-through)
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
            entry.window.level = settings.overlayPlacement == .floatingClickThrough ? dockHatLevel : atmosphereLevel
            if entry.window.frame != display.frame {
                entry.window.setFrame(display.frame, display: true)
                entry.view.frame = CGRect(origin: .zero, size: display.frame.size)
            }
            entry.view.update(settings: settings, dockSpan: dockSpan)
            if settings.effectiveSnowEnabled || entry.view.hasActiveVisuals {
                entry.window.orderFrontRegardless()
            } else {
                entry.window.orderOut(nil)
            }
        }

        // 2. Weather effects per display (click-through)
        let hasWeather = settings.weather.activeEffect != .none
            && settings.weather.activeEffect != .snow
            && settings.weather.activeEffect != .lightSnow
            && settings.weather.activeEffect != .heavySnow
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

        // 3. Winter animals band along bottom/Dock top edge per display (click-through)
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

        // Keep the macOS Dock completely clean (no hats across the Dock).
        SantaHatDockIconComposer.apply(enabled: settings.santaHats.isEnabled && settings.santaHats.decorateJingleBellDockIcon)

        // 4. Freely Draggable Christmas Tree & Countdown Widget with Non-Overlap Guarantee
        guard !isUserDraggingWidget else { return }
        guard let primary = targets.first(where: \.isPrimary) ?? targets.first else { return }
        activeTargetDisplayFrame = primary.visibleFrame
        let systemWidgets = currentDesktopObstacles(for: allDisplays, targetVisibleFrame: primary.visibleFrame)

        let treeSize = settings.tree.size.canvasSize
        let rawTreeOrigin = geometry.origin(
            normalizedX: settings.tree.normalizedX,
            normalizedY: settings.tree.normalizedY,
            widgetSize: treeSize,
            within: primary.visibleFrame
        )
        let safeTreeOrigin = geometry.resolveNonOverlappingOrigin(
            candidate: rawTreeOrigin,
            widgetSize: treeSize,
            avoiding: systemWidgets,
            within: primary.visibleFrame
        )
        let treeRect = CGRect(origin: safeTreeOrigin, size: treeSize)
        if treeWindow == nil {
            let w = OverlayWindow(contentRect: treeRect, level: foregroundLevel, clickThrough: false)
            let host = DraggableWidgetHostingView(rootView: ChristmasTreeOverlayView(controller: controller))
            host.onDragMoved = { [weak self] _ in
                self?.isUserDraggingWidget = true
            }
            host.onDragEnded = { [weak self] finalOrigin in
                self?.handleTreeDragEnded(finalOrigin: finalOrigin)
            }
            host.onHideRequested = { [weak self] in
                self?.controller.settings.tree.isEnabled = false
                self?.controller.commitSettings()
            }
            host.onResetPositionRequested = { [weak self] in
                self?.controller.settings.tree.normalizedX = 0.88
                self?.controller.settings.tree.normalizedY = 0.14
                self?.controller.commitSettings()
            }
            w.contentView = host
            treeWindow = w
        }
        if let tw = treeWindow {
            tw.level = foregroundLevel
            tw.ignoresMouseEvents = false
            tw.setFrame(treeRect, display: true)
            if settings.tree.isEnabled {
                tw.orderFrontRegardless()
            } else {
                tw.orderOut(nil)
            }
        }

        let cdSize = CGSize(width: 248, height: 102)
        let rawCdOrigin = geometry.origin(
            normalizedX: settings.countdown.normalizedX,
            normalizedY: settings.countdown.normalizedY,
            widgetSize: cdSize,
            within: primary.visibleFrame
        )
        var countdownObstacles = systemWidgets
        if settings.tree.isEnabled {
            countdownObstacles.append(treeRect)
        }
        let safeCdOrigin = geometry.resolveNonOverlappingOrigin(
            candidate: rawCdOrigin,
            widgetSize: cdSize,
            avoiding: countdownObstacles,
            within: primary.visibleFrame
        )
        let cdRect = CGRect(origin: safeCdOrigin, size: cdSize)
        if countdownWindow == nil {
            let w = OverlayWindow(contentRect: cdRect, level: foregroundLevel, clickThrough: false)
            let host = DraggableWidgetHostingView(rootView: CountdownOverlayView(controller: controller))
            host.onDragMoved = { [weak self] _ in
                self?.isUserDraggingWidget = true
            }
            host.onDragEnded = { [weak self] finalOrigin in
                self?.handleCountdownDragEnded(finalOrigin: finalOrigin)
            }
            host.onHideRequested = { [weak self] in
                self?.controller.settings.countdown.showDesktopWidget = false
                self?.controller.commitSettings()
            }
            host.onResetPositionRequested = { [weak self] in
                self?.controller.settings.countdown.normalizedX = 0.95
                self?.controller.settings.countdown.normalizedY = 0.90
                self?.controller.commitSettings()
            }
            w.contentView = host
            countdownWindow = w
        }
        if let cw = countdownWindow {
            cw.level = foregroundLevel
            cw.ignoresMouseEvents = false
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
            var disabled = controller.settings
            disabled.masterOverlayEnabled = false
            pair.view.update(settings: disabled)
            pair.window.orderOut(nil)
        }
        for (_, w) in animalWindows { w.orderOut(nil) }
        treeWindow?.orderOut(nil)
        countdownWindow?.orderOut(nil)
    }

    private func handleTreeDragEnded(finalOrigin: CGPoint) {
        isUserDraggingWidget = false
        guard activeTargetDisplayFrame.width > 0 else { return }
        let treeSize = controller.settings.tree.size.canvasSize
        var obstacles = currentDesktopObstacles(
            for: controller.displayManager.displays,
            targetVisibleFrame: activeTargetDisplayFrame
        )
        if controller.settings.countdown.showDesktopWidget, let cdFrame = countdownWindow?.frame {
            obstacles.append(cdFrame)
        }
        let safeOrigin = geometry.resolveNonOverlappingOrigin(
            candidate: finalOrigin,
            widgetSize: treeSize,
            avoiding: obstacles,
            within: activeTargetDisplayFrame
        )
        treeWindow?.setFrameOrigin(safeOrigin)
        let norm = geometry.normalized(from: safeOrigin, widgetSize: treeSize, within: activeTargetDisplayFrame)
        controller.settings.tree.normalizedX = norm.x
        controller.settings.tree.normalizedY = norm.y
        controller.commitSettings()
    }

    private func handleCountdownDragEnded(finalOrigin: CGPoint) {
        isUserDraggingWidget = false
        guard activeTargetDisplayFrame.width > 0 else { return }
        let cdSize = CGSize(width: 248, height: 102)
        var obstacles = currentDesktopObstacles(
            for: controller.displayManager.displays,
            targetVisibleFrame: activeTargetDisplayFrame
        )
        if controller.settings.tree.isEnabled, let treeFrame = treeWindow?.frame {
            obstacles.append(treeFrame)
        }
        let safeOrigin = geometry.resolveNonOverlappingOrigin(
            candidate: finalOrigin,
            widgetSize: cdSize,
            avoiding: obstacles,
            within: activeTargetDisplayFrame
        )
        countdownWindow?.setFrameOrigin(safeOrigin)
        let norm = geometry.normalized(from: safeOrigin, widgetSize: cdSize, within: activeTargetDisplayFrame)
        controller.settings.countdown.normalizedX = norm.x
        controller.settings.countdown.normalizedY = norm.y
        controller.commitSettings()
    }

    private func currentDesktopObstacles(
        for displays: [DisplayDescriptor],
        targetVisibleFrame: CGRect
    ) -> [CGRect] {
        let primaryHeight = displays.first(where: \.isPrimary)?.frame.height
            ?? displays.first?.frame.height
            ?? targetVisibleFrame.maxY
        return geometry.desktopWidgetRects(primaryScreenHeight: primaryHeight)
            .filter { $0.intersects(targetVisibleFrame) }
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
