import AppKit

final class OverlayWindow: NSWindow {
    init(contentRect: CGRect, level: NSWindow.Level, clickThrough: Bool = true) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        self.isOpaque = false
        self.backgroundColor = .clear
        self.hasShadow = false
        self.level = level
        self.ignoresMouseEvents = clickThrough
        self.isReleasedWhenClosed = false
        self.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        self.isMovableByWindowBackground = !clickThrough
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}
