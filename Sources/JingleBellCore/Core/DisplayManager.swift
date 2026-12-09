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
        let nx = max(0.05, min(0.95, (origin.x - frame.minX) / usableW))
        let ny = max(0.05, min(0.95, (origin.y - frame.minY) / usableH))
        return (Double(nx), Double(ny))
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
