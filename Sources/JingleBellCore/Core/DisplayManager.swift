import AppKit
import Foundation

public struct DisplayDescriptor: Equatable, Identifiable, Sendable {
    public let id: UInt32
    public let frame: CGRect
    public let visibleFrame: CGRect
    public let scaleFactor: CGFloat
    public let isPrimary: Bool

    public init(id: UInt32, frame: CGRect, visibleFrame: CGRect, scaleFactor: CGFloat = 2.0, isPrimary: Bool) {
        self.id = id
        self.frame = frame
        self.visibleFrame = visibleFrame
        self.scaleFactor = scaleFactor
        self.isPrimary = isPrimary
    }

    public var bottomDockInset: CGFloat {
        max(0, visibleFrame.minY - frame.minY)
    }

    public var leftDockInset: CGFloat {
        max(0, visibleFrame.minX - frame.minX)
    }

    public var rightDockInset: CGFloat {
        max(0, frame.maxX - visibleFrame.maxX)
    }
}

public struct DisplayGeometryHelper: Sendable {
    public init() {}

    public func targetDisplays(mode: MultiMonitorMode, from all: [DisplayDescriptor]) -> [DisplayDescriptor] {
        guard !all.isEmpty else { return [] }
        switch mode {
        case .allDisplays:
            return all
        case .primaryOnly:
            if let primary = all.first(where: \.isPrimary) {
                return [primary]
            }
            return [all[0]]
        }
    }

    public func origin(
        normalizedX: Double,
        normalizedY: Double,
        widgetSize: CGSize,
        within frame: CGRect
    ) -> CGPoint {
        let usableW = max(0, frame.width - widgetSize.width)
        let usableH = max(0, frame.height - widgetSize.height)
        let nx = max(0.0, min(1.0, normalizedX))
        let ny = max(0.0, min(1.0, normalizedY))
        return CGPoint(
            x: frame.minX + usableW * nx,
            y: frame.minY + usableH * ny
        )
    }

    public func normalized(
        from origin: CGPoint,
        widgetSize: CGSize,
        within frame: CGRect
    ) -> (x: Double, y: Double) {
        let usableW = max(1, frame.width - widgetSize.width)
        let usableH = max(1, frame.height - widgetSize.height)
        let nx = max(0.0, min(1.0, (origin.x - frame.minX) / usableW))
        let ny = max(0.0, min(1.0, (origin.y - frame.minY) / usableH))
        return (Double(nx), Double(ny))
    }

    /// Clamps `candidate` inside `bounds` and nudges it clear of `obstacle` if overlapping.
    public func resolveNonOverlappingOrigin(
        candidate: CGPoint,
        widgetSize: CGSize,
        avoiding obstacle: CGRect?,
        within bounds: CGRect,
        padding: CGFloat = 16.0
    ) -> CGPoint {
        resolveNonOverlappingOrigin(
            candidate: candidate,
            widgetSize: widgetSize,
            avoiding: obstacle.map { [$0] } ?? [],
            within: bounds,
            padding: padding
        )
    }

    /// Clamps `candidate` inside `bounds` and nudges it clear of every rectangle in `obstacles`.
    public func resolveNonOverlappingOrigin(
        candidate: CGPoint,
        widgetSize: CGSize,
        avoiding obstacles: [CGRect],
        within bounds: CGRect,
        padding: CGFloat = 16.0
    ) -> CGPoint {
        let clampedX = max(bounds.minX, min(bounds.maxX - widgetSize.width, candidate.x))
        let clampedY = max(bounds.minY, min(bounds.maxY - widgetSize.height, candidate.y))
        let rect = CGRect(x: clampedX, y: clampedY, width: widgetSize.width, height: widgetSize.height)

        let paddedObstacles = obstacles
            .filter { $0.width > 0 && $0.height > 0 }
            .map { $0.insetBy(dx: -padding, dy: -padding) }

        guard !paddedObstacles.isEmpty else {
            return rect.origin
        }

        let hitsAny: (CGRect) -> Bool = { testRect in
            paddedObstacles.contains { testRect.intersects($0) }
        }

        if !hitsAny(rect) {
            return rect.origin
        }

        var candidates: [CGPoint] = [
            CGPoint(x: bounds.maxX - widgetSize.width - padding, y: bounds.maxY - widgetSize.height - padding),
            CGPoint(x: bounds.minX + padding, y: bounds.maxY - widgetSize.height - padding),
            CGPoint(x: bounds.maxX - widgetSize.width - padding, y: bounds.minY + padding),
            CGPoint(x: bounds.minX + padding, y: bounds.minY + padding)
        ]

        for padded in paddedObstacles {
            candidates.append(CGPoint(x: padded.minX - widgetSize.width, y: rect.minY))
            candidates.append(CGPoint(x: padded.maxX, y: rect.minY))
            candidates.append(CGPoint(x: rect.minX, y: padded.maxY))
            candidates.append(CGPoint(x: rect.minX, y: padded.minY - widgetSize.height))
            candidates.append(CGPoint(x: padded.maxX, y: bounds.maxY - widgetSize.height - padding))
            candidates.append(CGPoint(x: padded.minX - widgetSize.width, y: bounds.maxY - widgetSize.height - padding))
        }

        var bestOrigin = rect.origin
        var bestDist = CGFloat.greatestFiniteMagnitude
        for pt in candidates {
            let cx = max(bounds.minX, min(bounds.maxX - widgetSize.width, pt.x))
            let cy = max(bounds.minY, min(bounds.maxY - widgetSize.height, pt.y))
            let testRect = CGRect(x: cx, y: cy, width: widgetSize.width, height: widgetSize.height)
            if !hitsAny(testRect) {
                let d = hypot(cx - rect.minX, cy - rect.minY)
                if d < bestDist {
                    bestDist = d
                    bestOrigin = testRect.origin
                }
            }
        }
        return bestOrigin
    }

    /// Queries macOS WindowServer for native Desktop Widgets (e.g. Notification Center widgets)
    /// and converts their top-left CGWindow bounds into AppKit bottom-left coordinates.
    public func desktopWidgetRects(primaryScreenHeight: CGFloat) -> [CGRect] {
        guard primaryScreenHeight > 0 else { return [] }
        let desktopLimit = Int(CGWindowLevelForKey(.desktopIconWindow)) + 5
        let options: CGWindowListOption = [.optionOnScreenOnly]
        guard let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return []
        }

        var rects: [CGRect] = []
        for entry in list {
            guard let owner = entry[kCGWindowOwnerName as String] as? String,
                  owner == "Notification Center",
                  let layer = entry[kCGWindowLayer as String] as? Int,
                  layer <= desktopLimit,
                  let bounds = entry[kCGWindowBounds as String] as? [String: Any],
                  let x = (bounds["X"] as? NSNumber)?.doubleValue,
                  let y = (bounds["Y"] as? NSNumber)?.doubleValue,
                  let w = (bounds["Width"] as? NSNumber)?.doubleValue,
                  let h = (bounds["Height"] as? NSNumber)?.doubleValue,
                  w > 10, h > 10, w < 1000, h < 1000 else {
                continue
            }
            let appKitY = primaryScreenHeight - CGFloat(y) - CGFloat(h)
            rects.append(CGRect(x: CGFloat(x), y: appKitY, width: CGFloat(w), height: CGFloat(h)))
        }
        return rects
    }

    /// Computes a non-intrusive floating festive hat strip right above the Dock (on bottom Dock)
    /// or along the bottom safe area if Dock is hidden/side-mounted.
    public func santaHatStripFrame(for display: DisplayDescriptor, settings: SantaHatSettings) -> CGRect {
        let hatW = 46.0 * settings.hatScale
        let hatH = 42.0 * settings.hatScale
        let count = CGFloat(settings.hatCountAlongDock)
        let spacing = 14.0 * settings.hatScale
        let stripWidth = min(display.visibleFrame.width - 40, count * hatW + max(0, count - 1) * spacing + 24)
        let x = display.frame.midX - stripWidth / 2.0 + settings.offsetX
        let baseY = display.bottomDockInset > 8 ? (display.frame.minY + display.bottomDockInset - 6) : (display.visibleFrame.minY + 10)
        let y = max(display.frame.minY, min(display.frame.maxY - hatH, baseY + settings.offsetY))
        return CGRect(x: x, y: y, width: stripWidth, height: hatH + 10)
    }

    public func dockSurfaceSpan(for display: DisplayDescriptor, estimatedDockWidth: CGFloat? = nil) -> DockSurfaceSpan? {
        guard display.bottomDockInset > 8 else { return nil }
        let width: CGFloat
        if let estimatedDockWidth {
            width = min(display.frame.width - 32, max(180, estimatedDockWidth))
        } else {
            width = Self.estimateBottomDockWidth(for: display)
        }
        let minX = (display.frame.width - width) / 2.0
        return DockSurfaceSpan(
            minX: minX,
            maxX: minX + width,
            topY: display.bottomDockInset - 2.0
        )
    }

    private static func estimateBottomDockWidth(for display: DisplayDescriptor) -> CGFloat {
        let dockDefaults = UserDefaults(suiteName: "com.apple.dock")
        let appsCount = (dockDefaults?.array(forKey: "persistent-apps")?.count ?? 10)
        let othersCount = (dockDefaults?.array(forKey: "persistent-others")?.count ?? 2)
        let totalItems = max(4, appsCount + othersCount + 2)
        let tileSize = CGFloat(dockDefaults?.double(forKey: "tilesize") ?? 52.0)
        let effectiveTile = max(28.0, min(display.bottomDockInset - 8.0, tileSize > 0 ? tileSize : 52.0))
        let est = CGFloat(totalItems) * (effectiveTile + 6.0) + 32.0
        return min(display.frame.width - 32.0, max(260.0, est))
    }
}

@MainActor
public final class DisplayManager: ObservableObject {
    @Published public private(set) var displays: [DisplayDescriptor] = []
    public var onDisplaysChanged: (() -> Void)?

    private nonisolated(unsafe) var observer: NSObjectProtocol?

    public init() {
        refreshDisplays()
        observer = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshDisplays()
                self?.onDisplaysChanged?()
            }
        }
    }

    deinit {
        if let observer {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    public func refreshDisplays() {
        let mainID = Self.screenID(for: NSScreen.main)
        displays = NSScreen.screens.enumerated().map { idx, screen in
            let sid = Self.screenID(for: screen) ?? UInt32(idx + 1)
            return DisplayDescriptor(
                id: sid,
                frame: screen.frame,
                visibleFrame: screen.visibleFrame,
                scaleFactor: screen.backingScaleFactor,
                isPrimary: (mainID != nil && sid == mainID) || idx == 0
            )
        }
    }

    public static func screenID(for screen: NSScreen?) -> UInt32? {
        guard let screen,
              let num = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
            return nil
        }
        return num.uint32Value
    }
}
