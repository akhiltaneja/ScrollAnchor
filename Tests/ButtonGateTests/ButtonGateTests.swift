import Testing
@testable import ButtonGate

struct ButtonGateTests {
    /// The bug this type exists to prevent: a press passed through to the app and a release
    /// swallowed, leaving the app holding a button down that never comes up.
    @Test func testAReleaseFollowsWhateverItsPressDid() {
        var gate = ButtonGate()

        #expect(gate.press(button: 2, action: .passThrough) == .passThrough)
        #expect(gate.release(button: 2, fallback: .swallow) == .passThrough)
    }

    @Test func testASwallowedPressGetsASwallowedRelease() {
        var gate = ButtonGate()

        #expect(gate.press(button: 2, action: .swallow) == .swallow)
        #expect(gate.release(button: 2, fallback: .passThrough) == .swallow)
    }

    /// Each button is tracked on its own: a side button held while the middle button is
    /// clicked must not inherit the middle button's decision.
    @Test func testButtonsAreTrackedIndependently() {
        var gate = ButtonGate()

        _ = gate.press(button: 2, action: .passThrough)
        _ = gate.press(button: 3, action: .swallow)

        #expect(gate.release(button: 3, fallback: .passThrough) == .swallow)
        #expect(gate.release(button: 2, fallback: .swallow) == .passThrough)
    }

    /// A release whose press was never seen — the feature was toggled on mid-hold, or the tap
    /// was rebuilt — has no recorded decision, so the caller's fallback applies.
    @Test func testAnUnmatchedReleaseUsesTheFallback() {
        var gate = ButtonGate()

        #expect(gate.release(button: 4, fallback: .passThrough) == .passThrough)
        #expect(gate.release(button: 5, fallback: .swallow) == .swallow)
    }

    /// The record is consumed, so a second release of the same button does not reuse it.
    @Test func testARecordIsConsumedByItsRelease() {
        var gate = ButtonGate()

        _ = gate.press(button: 2, action: .passThrough)
        #expect(gate.release(button: 2, fallback: .swallow) == .passThrough)
        #expect(gate.release(button: 2, fallback: .swallow) == .swallow)
    }

    /// Sleep, screen lock, and a tap rebuild all mean the releases we are waiting on are never
    /// coming, so nothing may stay recorded across one.
    @Test func testResetDropsEveryRecord() {
        var gate = ButtonGate()

        _ = gate.press(button: 2, action: .passThrough)
        gate.reset()

        #expect(gate.release(button: 2, fallback: .swallow) == .swallow)
    }
}
