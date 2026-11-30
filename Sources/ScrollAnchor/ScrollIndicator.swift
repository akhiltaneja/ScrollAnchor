import AppKit
import CoreGraphics
import Preferences

/// Click-through panel that draws the autoscroll indicator at the anchor or pointer.
@MainActor
final class ScrollIndicatorWindow {
    private let window: NSPanel
    private let content = ScrollIndicatorView(frame: NSRect(x: 0, y: 0, width: 32, height: 32))
    private var anchor: CGPoint?
    private var placement: IndicatorPlacement = .anchor
    private var cursorHidden = false

    init() {
        window = NSPanel(
            contentRect: content.bounds,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        window.contentView = content
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.level = .statusBar
        window.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
    }

    func show(at point: CGPoint) {
        anchor = point
        applyPlacement()
    }

    func hide() {
        anchor = nil
        restoreCursor()
        window.orderOut(nil)
    }

    func configure(style: IndicatorStyle, placement: IndicatorPlacement, darkMode: Bool, size: CGFloat) {
        content.style = style
        content.isDarkMode = darkMode
        window.setContentSize(NSSize(width: size, height: size))
        content.needsDisplay = true

        if self.placement != placement {
            self.placement = placement
            applyPlacement()
        } else if let anchor, placement != .hidden {
            move(to: cursorHidden ? NSEvent.mouseLocation : anchor)
        }
    }

    func updatePointerPosition(_ point: CGPoint) {
        guard cursorHidden else { return }
        move(to: point)
    }

    private func applyPlacement() {
        guard let anchor else { return }
        restoreCursor()
        if placement == .hidden {
            window.orderOut(nil)
            return
        }

        move(to: placement == .pointer ? NSEvent.mouseLocation : anchor)
        window.orderFrontRegardless()
        if placement == .pointer {
            cursorHidden = CGDisplayHideCursor(CGMainDisplayID()) == .success
            if !cursorHidden {
                move(to: anchor)
            }
        }
    }

    private func restoreCursor() {
        guard cursorHidden else { return }
        CGDisplayShowCursor(CGMainDisplayID())
        cursorHidden = false
    }

    private func move(to point: CGPoint) {
        let offset = content.frame.width / 2
        let origin = NSPoint(x: point.x - offset, y: point.y - offset)
        if window.frame.origin != origin {
            window.setFrameOrigin(origin)
        }
    }
}

/// Draws the same indicator in the overlay panel and the live settings preview.
final class ScrollIndicatorView: NSView {
    var style: IndicatorStyle = .classic
    var isDarkMode = false

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        let side = min(bounds.width, bounds.height)
        let inset = max(1, side * 0.0625)
        let circleInset = style == .dot ? side * 0.31 : inset
        let circle = bounds.insetBy(dx: circleInset, dy: circleInset)
        let mid = side / 2

        NSColor.black.withAlphaComponent(0.18).setFill()
        NSBezierPath(ovalIn: circle.offsetBy(dx: 0, dy: max(1, side * 0.03125))).fill()

        let fill = isDarkMode
            ? NSColor.black.withAlphaComponent(0.88)
            : NSColor(calibratedWhite: 0.94, alpha: 0.96)
        let stroke = isDarkMode
            ? NSColor.white.withAlphaComponent(0.72)
            : NSColor(calibratedWhite: 0.42, alpha: 0.9)
        let symbol = isDarkMode
            ? NSColor.white.withAlphaComponent(0.78)
            : NSColor(calibratedWhite: 0.24, alpha: 0.9)

        fill.setFill()
        NSBezierPath(ovalIn: circle).fill()

        stroke.setStroke()
        let ring = NSBezierPath(ovalIn: circle)
        ring.lineWidth = max(1, side * 0.03125)
        ring.stroke()

        switch style {
        case .classic, .vertical:
            symbol.setFill()
            let dot = side * 0.125
            NSBezierPath(ovalIn: NSRect(x: mid - dot / 2, y: mid - dot / 2, width: dot, height: dot)).fill()

            drawArrow(from: NSPoint(x: mid, y: side * 0.375), to: NSPoint(x: mid, y: side * 0.15625), color: symbol, side: side)
            drawArrow(from: NSPoint(x: mid, y: side * 0.625), to: NSPoint(x: mid, y: side * 0.84375), color: symbol, side: side)
            if style == .classic {
                drawArrow(from: NSPoint(x: side * 0.375, y: mid), to: NSPoint(x: side * 0.15625, y: mid), color: symbol, side: side)
                drawArrow(from: NSPoint(x: side * 0.625, y: mid), to: NSPoint(x: side * 0.84375, y: mid), color: symbol, side: side)
            }
        case .crosshair:
            let cross = NSBezierPath()
            cross.move(to: NSPoint(x: mid, y: side * 0.24))
            cross.line(to: NSPoint(x: mid, y: side * 0.76))
            cross.move(to: NSPoint(x: side * 0.24, y: mid))
            cross.line(to: NSPoint(x: side * 0.76, y: mid))
            cross.lineWidth = max(1.5, side * 0.0625)
            cross.lineCapStyle = .round
            symbol.setStroke()
            cross.stroke()
        case .dot:
            symbol.setFill()
            NSBezierPath(ovalIn: circle.insetBy(dx: side * 0.085, dy: side * 0.085)).fill()
        }
    }

    private func drawArrow(from start: NSPoint, to end: NSPoint, color: NSColor, side: CGFloat) {
        let path = NSBezierPath()
        path.move(to: start)
        path.line(to: end)
        path.lineWidth = max(1.5, side * 0.0625)
        path.lineCapStyle = .round
        color.setStroke()
        path.stroke()

        let angle = atan2(end.y - start.y, end.x - start.x)
        let headLength = side * 0.11
        let spread: CGFloat = .pi / 6

        let head = NSBezierPath()
        head.move(to: end)
        head.line(to: NSPoint(
            x: end.x - cos(angle - spread) * headLength,
            y: end.y - sin(angle - spread) * headLength
        ))
        head.move(to: end)
        head.line(to: NSPoint(
            x: end.x - cos(angle + spread) * headLength,
            y: end.y - sin(angle + spread) * headLength
        ))
        head.lineWidth = max(1.5, side * 0.0625)
        head.lineCapStyle = .round
        head.stroke()
    }
}
