import Preferences

public enum ButtonAction: Equatable {
    case passThrough
    case swallow
    case middle
    case navigate(NavigationDirection)
}

/// Keep each drag and release paired with its press, even across settings changes.
public struct ButtonGate {
    private var pressed: [Int64: ButtonAction] = [:]

    public init() {}

    public mutating func press(button: Int64, action: ButtonAction) -> ButtonAction {
        pressed[button] = action
        return action
    }

    /// A navigation press owns the whole click, but fires on exactly one edge.
    public mutating func pressSideButton(
        _ button: Int64, direction: NavigationDirection?, triggerOnPress: Bool
    ) -> ButtonAction {
        guard let direction else { return press(button: button, action: .passThrough) }
        pressed[button] = triggerOnPress ? .swallow : .navigate(direction)
        return triggerOnPress ? .navigate(direction) : .swallow
    }

    public func drag(button: Int64) -> ButtonAction {
        switch pressed[button] {
        case nil, .passThrough: .passThrough
        case .middle: .middle
        case .navigate, .swallow: .swallow
        }
    }

    public mutating func release(button: Int64, fallback: ButtonAction = .passThrough) -> ButtonAction {
        pressed.removeValue(forKey: button) ?? fallback
    }

    public mutating func reset() {
        pressed.removeAll()
    }
}
