import ButtonGate
import CoreGraphics
import Preferences
import ScrollEngine
import Testing

struct MiddleGestureTests {
    private let engine = ScrollEngine()
    private let origin = CGPoint(x: 100, y: 200)
    private let vertical = CGPoint(x: 103, y: 230)

    private func press() throws -> CGEvent {
        try #require(CGEvent(
            mouseEventSource: nil, mouseType: .otherMouseDown,
            mouseCursorPosition: origin, mouseButton: .center
        ))
    }

    @Test func ordinaryClickRetainsTheOriginalEventInEveryMode() throws {
        for mode in ScrollMode.allCases {
            var gesture = MiddleGesture(mode: mode)
            for _ in 0..<2 {
                let down = try press()
                down.flags = .maskShift
                _ = gesture.press(down)
                guard case .click(let saved) = gesture.release(at: origin, engine: engine) else {
                    Issue.record("Missing middle click in \(mode)")
                    return
                }
                #expect(saved === down)
                #expect(saved.flags.contains(.maskShift))
                #expect(!gesture.isActive)
                guard case .none = gesture.holdElapsed() else {
                    Issue.record("Stale timer started scrolling after release")
                    return
                }
            }
        }
    }

    @Test func horizontalDragDoesNotLatch() throws {
        var gesture = MiddleGesture(mode: .clickToToggle)
        _ = gesture.press(try press())
        let horizontal = CGPoint(x: 170, y: 220)
        _ = gesture.move(to: horizontal, engine: engine)
        #expect(!gesture.isActive)
        guard case .click = gesture.release(at: horizontal, engine: engine) else {
            Issue.record("Horizontal movement consumed a click")
            return
        }
    }

    @Test func fastVerticalDragLatchesEvenIfItReturnsToTheOriginBeforeRelease() throws {
        var gesture = MiddleGesture(mode: .clickToToggle)
        _ = gesture.press(try press())
        guard case .start(let anchor, let target) = gesture.move(to: vertical, engine: engine) else {
            Issue.record("Missed the vertical drag")
            return
        }
        #expect(anchor == CGPoint(x: vertical.x, y: origin.y))
        #expect(target == origin)
        guard case .none = gesture.move(to: origin, engine: engine),
              case .none = gesture.release(at: origin, engine: engine) else {
            Issue.record("A latched gesture must not restart or replay")
            return
        }
        #expect(gesture.isActive)
        guard case .stop = gesture.press(try press()),
              case .none = gesture.release(at: vertical, engine: engine) else {
            Issue.record("The stop click was not consumed")
            return
        }
        #expect(!gesture.isActive)
    }

    @Test func releaseCanBeTheOnlyVerticalSample() throws {
        var gesture = MiddleGesture(mode: .clickToToggle)
        _ = gesture.press(try press())
        guard case .start = gesture.release(at: vertical, engine: engine) else {
            Issue.record("Missed movement at release")
            return
        }
        #expect(gesture.isActive)
    }

    @Test func cancellationDiscardsPendingPressAndTimer() throws {
        for mode in ScrollMode.allCases {
            var gesture = MiddleGesture(mode: mode)
            _ = gesture.press(try press())
            gesture.cancel()
            guard case .none = gesture.holdElapsed(),
                  case .none = gesture.move(to: vertical, engine: engine) else {
                Issue.record("Cancelled press reactivated")
                return
            }
            if case .click = gesture.release(at: vertical, engine: engine) {
                Issue.record("Cancelled press replayed")
            }
            #expect(!gesture.isActive)
        }
    }

    @Test func holdToStartConsumesReleaseAndLatchesUntilCancelled() throws {
        var gesture = MiddleGesture(mode: .holdToStart)
        _ = gesture.press(try press())
        _ = gesture.move(to: vertical, engine: engine)
        #expect(!gesture.isActive)
        _ = gesture.holdElapsed()
        guard case .none = gesture.release(at: origin, engine: engine) else {
            Issue.record("Releasing the button should keep scrolling")
            return
        }
        #expect(gesture.isActive)
        gesture.cancel()
        #expect(!gesture.isActive)
    }

    @Test func holdToScrollReplaysOnlyWhenNoScrollWasSent() throws {
        var gesture = MiddleGesture(mode: .holdToScroll)
        _ = gesture.press(try press())
        _ = gesture.holdElapsed()
        #expect(gesture.isActive)
        guard case .click = gesture.release(at: origin, engine: engine) else {
            Issue.record("Stationary hold lost a click")
            return
        }
        #expect(!gesture.isActive)
        _ = gesture.press(try press())
        _ = gesture.holdElapsed()
        gesture.didScroll()
        guard case .stop = gesture.release(at: vertical, engine: engine) else {
            Issue.record("Scroll replayed a click")
            return
        }
        #expect(!gesture.isActive)
    }
}
