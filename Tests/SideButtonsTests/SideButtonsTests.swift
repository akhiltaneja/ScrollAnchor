import SideButtons
import Testing

struct SideButtonsTests {
    @Test func testUnsetMappingUsesDefaults() {
        let mapping = SideButtons.resolve(storedBack: nil, storedForward: nil, legacySwap: false)

        #expect(mapping == SideButtonMapping(back: 3, forward: 4))
    }

    /// The `swapSideButtons` flag predates per-direction button numbers, so an install that set it
    /// and never mapped a button by hand has to keep the swapped pair.
    @Test func testLegacySwapWithNothingStoredSwapsTheDefaults() {
        let mapping = SideButtons.resolve(storedBack: nil, storedForward: nil, legacySwap: true)

        #expect(mapping == SideButtonMapping(back: 4, forward: 3))
    }

    /// The flag only ever applied to a direction the user had never mapped. A stored value this
    /// build reserves is not the same thing as no value at all: it falls back to the direction's
    /// own default, with the swap ignored. Here back is mapped to 21 by hand and forward holds a
    /// button an intermediate build allowed, so forward must land on its own default of 4 rather
    /// than the swapped 3.
    @Test func testLegacySwapDoesNotApplyToStoredButUnusableValues() {
        let mapping = SideButtons.resolve(storedBack: 21, storedForward: 2, legacySwap: true)

        #expect(mapping == SideButtonMapping(back: 21, forward: 4))
    }

    @Test func testStoredButtonsAreKept() {
        let mapping = SideButtons.resolve(storedBack: 7, storedForward: 9, legacySwap: false)

        #expect(mapping == SideButtonMapping(back: 7, forward: 9))
    }

    @Test func testReservedStoredButtonFallsBackToADefault() {
        // The middle button belongs to autoscroll, so a build that once allowed it must not win.
        let mapping = SideButtons.resolve(storedBack: 2, storedForward: nil, legacySwap: false)

        #expect(mapping.back != 2)
        #expect(SideButtons.isAssignable(mapping.back))
    }

    /// The regression this type exists for. An older build allowed the middle button for forward,
    /// and back was mapped to 4 by hand. Resolving each direction on its own sent the unusable
    /// forward value back to *its* default — which is 4, the button back already occupies. Both
    /// directions then answered to button 4, and which one fired was decided by the dictionary
    /// lookup in `NavigationController`, i.e. by the process's hash seed.
    @Test func testReservedForwardButtonDoesNotCollideWithAMappedBackButton() {
        let mapping = SideButtons.resolve(storedBack: 4, storedForward: 2, legacySwap: false)

        #expect(mapping.back == 4, "an explicitly mapped button must be honored")
        #expect(mapping.forward != mapping.back)
        #expect(SideButtons.isAssignable(mapping.forward))
    }

    @Test func testReservedBackButtonDoesNotCollideWithAMappedForwardButton() {
        let mapping = SideButtons.resolve(storedBack: 0, storedForward: 3, legacySwap: false)

        #expect(mapping.forward == 3, "an explicitly mapped button must be honored")
        #expect(mapping.back != mapping.forward)
        #expect(SideButtons.isAssignable(mapping.back))
    }

    /// Nothing in the app can write this, since `assign` trades places instead of mapping a button
    /// twice, but a hand-edited defaults domain can.
    /// Back keeps the button, so the outcome does not depend on which direction is read first.
    /// `NavigationController.direction(for:)` checks back first for the same reason.
    @Test func testTwoStoredButtonsThatMatchResolveInFavorOfBack() {
        let mapping = SideButtons.resolve(storedBack: 6, storedForward: 6, legacySwap: false)

        #expect(mapping.back == 6)
        #expect(mapping.forward != 6)
        #expect(SideButtons.isAssignable(mapping.forward))
    }

    /// `fallback` steps aside to the other default when the preferred one is taken, which only
    /// yields a free button while the two defaults differ.
    @Test func testTheTwoDefaultsDiffer() {
        #expect(SideButtons.defaultBack != SideButtons.defaultForward)
        #expect(SideButtons.isAssignable(SideButtons.defaultBack))
        #expect(SideButtons.isAssignable(SideButtons.defaultForward))
    }

    /// The invariant the whole type owes its callers: whatever is stored, one button never drives
    /// both directions, and every button it hands back is one the tap is allowed to claim.
    @Test func testEveryCombinationResolvesToTwoDistinctAssignableButtons() {
        let candidates: [Int?] = [nil, -1, 0, 1, 2, 3, 4, 5, 31, 32, 99]

        for back in candidates {
            for forward in candidates {
                for legacySwap in [false, true] {
                    let mapping = SideButtons.resolve(
                        storedBack: back,
                        storedForward: forward,
                        legacySwap: legacySwap
                    )
                    let inputs = "back: \(back as Int?), forward: \(forward as Int?), swap: \(legacySwap)"

                    #expect(mapping.back != mapping.forward, "collision for \(inputs)")
                    #expect(SideButtons.isAssignable(mapping.back), "unassignable back for \(inputs)")
                    #expect(SideButtons.isAssignable(mapping.forward), "unassignable forward for \(inputs)")
                }
            }
        }
    }
}
