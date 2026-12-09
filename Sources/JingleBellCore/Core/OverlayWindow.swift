import AppKit
import SwiftUI

public final class OverlayWindow: NSWindow {
    public init(contentRect: CGRect, level: NSWindow.Level, clickThrough: Bool = true) {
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
        self.isMovableByWindowBackground = false
    }

    public override var canBecomeKey: Bool { false }
    public override var canBecomeMain: Bool { false }
}

/// Hosting view enabling smooth direct mouse dragging for standalone desktop widgets
/// (Christmas Tree & Countdown) without stealing focus from user applications.
@MainActor
public final class DraggableWidgetHostingView<Content: View>: NSHostingView<Content> {
    public var onDragMoved: ((CGPoint) -> Void)?
    public var onDragEnded: ((CGPoint) -> Void)?
    public var onHideRequested: (() -> Void)?
    public var onResetPositionRequested: (() -> Void)?

    private var initialMouseScreenLocation: CGPoint?
    private var initialWindowOrigin: CGPoint?
    private var isDragging = false

    public override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    public override func hitTest(_ point: NSPoint) -> NSView? {
        let localPoint = convert(point, from: superview)
        return bounds.contains(localPoint) ? self : nil
    }

    public override func resetCursorRects() {
        super.resetCursorRects()
        addCursorRect(bounds, cursor: .openHand)
    }

    public override func mouseDown(with event: NSEvent) {
        guard let window else {
            super.mouseDown(with: event)
            return
        }
        let screenPoint = window.convertPoint(toScreen: event.locationInWindow)
        beginDrag(atScreenPoint: screenPoint)
    }

    public override func mouseDragged(with event: NSEvent) {
        guard isDragging, let window else {
            super.mouseDragged(with: event)
            return
        }
        let screenPoint = window.convertPoint(toScreen: event.locationInWindow)
        updateDrag(toScreenPoint: screenPoint)
    }

    public override func mouseUp(with event: NSEvent) {
        if isDragging {
            endDrag()
        } else {
            super.mouseUp(with: event)
        }
    }

    public func beginDrag(atScreenPoint screenPoint: CGPoint) {
        guard let window else { return }
        initialMouseScreenLocation = screenPoint
        initialWindowOrigin = window.frame.origin
        isDragging = true
        NSCursor.closedHand.push()
    }

    public func updateDrag(toScreenPoint screenPoint: CGPoint) {
        guard isDragging,
              let window,
              let startMouse = initialMouseScreenLocation,
              let startOrigin = initialWindowOrigin else {
            return
        }

        let dx = screenPoint.x - startMouse.x
        let dy = screenPoint.y - startMouse.y
        var nextOrigin = CGPoint(x: startOrigin.x + dx, y: startOrigin.y + dy)

        if let screenBounds = window.screen?.visibleFrame ?? NSScreen.main?.visibleFrame {
            nextOrigin.x = max(screenBounds.minX, min(screenBounds.maxX - window.frame.width, nextOrigin.x))
            nextOrigin.y = max(screenBounds.minY, min(screenBounds.maxY - window.frame.height, nextOrigin.y))
        }

        window.setFrameOrigin(nextOrigin)
        onDragMoved?(nextOrigin)
    }

    public func endDrag() {
        guard isDragging, let window else { return }
        isDragging = false
        initialMouseScreenLocation = nil
        initialWindowOrigin = nil
        NSCursor.pop()
        onDragEnded?(window.frame.origin)
    }

    public override func menu(for event: NSEvent) -> NSMenu? {
        let m = NSMenu()
        let resetItem = NSMenuItem(title: "Reset Position", action: #selector(handleResetPosition), keyEquivalent: "")
        resetItem.target = self
        m.addItem(resetItem)

        let hideItem = NSMenuItem(title: "Hide Widget", action: #selector(handleHide), keyEquivalent: "")
        hideItem.target = self
        m.addItem(hideItem)
        return m
    }

    @objc private func handleHide() {
        onHideRequested?()
    }

    @objc private func handleResetPosition() {
        onResetPositionRequested?()
    }
}
