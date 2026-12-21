import CoreGraphics
import Preferences
import ScrollEngine

/// Decides what a held middle press means without timers, UI or posting system events.
/// Locations stay in Core Graphics coordinates until the app draws the indicator.
public struct MiddleGesture {
    public enum Action {
        case none
        case armHold
        case start(anchor: CGPoint, target: CGPoint)
        case stop
        case click(CGEvent)
    }

    public let mode: ScrollMode
    public private(set) var isActive = false
    private var pending: CGEvent?

    public init(mode: ScrollMode) {
        self.mode = mode
    }

    /// The caller owns a copy of the original down event.
    public mutating func press(_ down: CGEvent) -> Action {
        if isActive {
            cancel()
            return .stop
        }
        pending = down
        return mode == .clickToToggle ? .none : .armHold
    }

    public mutating func move(to point: CGPoint, engine: ScrollEngine) -> Action {
        guard mode == .clickToToggle, let down = pending,
              let anchor = engine.verticalActivationAnchor(from: down.location, to: point)
        else { return .none }
        pending = nil
        isActive = true
        return .start(anchor: anchor, target: down.location)
    }

    public mutating func holdElapsed() -> Action {
        guard mode != .clickToToggle, !isActive, let down = pending else { return .none }
        // Hold to Scroll still owes a click if the pointer never scrolls.
        if mode == .holdToStart { pending = nil }
        isActive = true
        return .start(anchor: down.location, target: down.location)
    }

    public mutating func didScroll() {
        pending = nil
    }

    public mutating func release(at point: CGPoint, engine: ScrollEngine) -> Action {
        // Coalescing can leave the release as the first event beyond the threshold.
        let action = move(to: point, engine: engine)
        if mode == .holdToScroll { isActive = false }
        if let down = pending {
            pending = nil
            return .click(down)
        }
        return mode == .holdToScroll ? .stop : action
    }

    public mutating func cancel() {
        pending = nil
        isActive = false
    }
}
