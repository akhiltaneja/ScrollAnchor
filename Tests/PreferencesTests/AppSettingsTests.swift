import Foundation
import Testing
@testable import Preferences

@MainActor
struct AppSettingsTests {
    // Each test gets its own defaults suite.
    private let suiteName = "local.akhiltaneja.scrollanchor.tests.\(UUID().uuidString)"

    private var defaults: UserDefaults { UserDefaults(suiteName: suiteName)! }

    /// The values the README documents. A default that disagrees with the docs is a real bug,
    /// and until now it lived in three places with nothing comparing them.
    @Test func testShippedDefaultsMatchTheDocumentedValues() {
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let settings = AppSettings(defaults: defaults)

        #expect(!(settings.darkMode))
        #expect(settings.scrollMode == .clickToToggle)
        #expect(settings.settingsAppearance == .system)
        #expect(settings.holdToStartDelayMs == 200)
        #expect(settings.scrollSpeedPercent == 100)
        #expect(!(settings.reverseScrollDirectionVertical))
        #expect(!(settings.reverseScrollDirectionHorizontal))
        #expect(settings.markerSize == 32)
        #expect(settings.indicatorStyle == .classic)
        #expect(settings.indicatorPlacement == .anchor)
        #expect(settings.sideButtonsEnabled)
        #expect(settings.navigationMethod == .swipe)
        #expect(settings[button: .back] == 3)
        #expect(settings[button: .forward] == 4)
        #expect(settings.triggerOnMouseDown)
        #expect(!settings.automaticChecks)
        #expect(!settings.automaticInstalls)
        #expect(!(settings.menuBarIconHidden))
    }

    @Test func testExistingInstallUsesClickToToggleUntilAModeIsChosen() {
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set(true, forKey: "holdToLockMode")
        let settings = AppSettings(defaults: defaults)

        #expect(settings.scrollMode == .clickToToggle)
        settings.scrollMode = .holdToScroll
        settings.settingsAppearance = .light

        let reloaded = AppSettings(defaults: defaults)
        #expect(reloaded.scrollMode == .holdToScroll)
        #expect(reloaded.settingsAppearance == .light)
    }

    @Test func testIndicatorPreferencesRoundTripAndRejectUnknownValues() {
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let settings = AppSettings(defaults: defaults)
        settings.indicatorPlacement = .pointer
        settings.indicatorStyle = .dot

        let reloaded = AppSettings(defaults: defaults)
        #expect(reloaded.indicatorPlacement == .pointer)
        #expect(reloaded.indicatorStyle == .dot)

        defaults.set("unknown", forKey: "indicatorPlacement")
        defaults.set("unknown", forKey: "indicatorStyle")
        #expect(reloaded.indicatorPlacement == .anchor)
        #expect(reloaded.indicatorStyle == .classic)
    }

    /// The bug this task exists to prevent: a preference that Restore Defaults silently skips
    /// because someone added it to the type but not to the reset list.
    @Test func testRestoreDefaultsResetsEveryPreference() {
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let settings = AppSettings(defaults: defaults)

        settings.darkMode = true
        settings.scrollMode = .holdToStart
        settings.settingsAppearance = .dark
        settings.holdToStartDelayMs = 500
        settings.scrollSpeedPercent = 250
        settings.reverseScrollDirectionVertical = true
        settings.reverseScrollDirectionHorizontal = true
        settings.markerSize = 48
        settings.indicatorStyle = .crosshair
        settings.indicatorPlacement = .pointer
        settings.sideButtonsEnabled = false
        settings.navigationMethod = .keyboard
        settings.assign(6, to: .back)
        settings.assign(7, to: .forward)
        settings.triggerOnMouseDown = false
        settings.automaticChecks = true
        settings.automaticInstalls = true
        settings.menuBarIconHidden = true

        settings.restoreDefaults()

        #expect(!(settings.darkMode))
        #expect(settings.scrollMode == .clickToToggle)
        #expect(settings.settingsAppearance == .system)
        #expect(settings.holdToStartDelayMs == 200)
        #expect(settings.scrollSpeedPercent == 100)
        #expect(!(settings.reverseScrollDirectionVertical))
        #expect(!(settings.reverseScrollDirectionHorizontal))
        #expect(settings.markerSize == 32)
        #expect(settings.indicatorStyle == .classic)
        #expect(settings.indicatorPlacement == .anchor)
        #expect(settings.sideButtonsEnabled)
        #expect(settings.navigationMethod == .swipe)
        #expect(settings[button: .back] == 3)
        #expect(settings[button: .forward] == 4)
        #expect(settings.triggerOnMouseDown)
        #expect(!settings.automaticChecks)
        #expect(!settings.automaticInstalls)
        #expect(!(settings.menuBarIconHidden))
    }

    /// Restore Defaults preserves unrelated defaults in the same domain.
    @Test func testRestoreDefaultsLeavesForeignKeysAlone() {
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set(true, forKey: "unrelatedSetting")

        AppSettings(defaults: defaults).restoreDefaults()

        #expect(defaults.object(forKey: "unrelatedSetting") as? Bool == true)
    }

    /// These come from UserDefaults, so they can be stale from an older build or hand-edited.
    /// A value the slider cannot express must be pulled into range on read.
    @Test func testOutOfRangePersistedValuesAreClampedOnRead() {
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set(9_000, forKey: "scrollSpeedPercent")
        defaults.set(1, forKey: "holdToStartDelayMs")
        defaults.set(999, forKey: "markerSize")

        let settings = AppSettings(defaults: defaults)

        #expect(settings.scrollSpeedPercent == 300)
        #expect(settings.holdToStartDelayMs == 50)
        #expect(settings.markerSize == 48)
    }

    /// A negative or enormous stored value used to reach an Int multiplication that overflows
    /// and traps, which would crash the app during startup with no way to recover from inside it.
    @Test func testExtremePersistedValuesDoNotTrap() {
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set(Int.min, forKey: "scrollSpeedPercent")
        defaults.set(Int.max, forKey: "holdToStartDelayMs")
        defaults.set(Int.min, forKey: "markerSize")

        let settings = AppSettings(defaults: defaults)

        #expect(settings.scrollSpeedPercent == 25)
        #expect(settings.holdToStartDelayMs == 1_000)
        #expect(settings.markerSize == 28)
    }

    /// Mapping a button already bound to the other direction swaps the two rather than leaving
    /// both directions on one button, which would capture it twice.
    @Test func testAssigningAMappedButtonSwapsTheTwoDirections() {
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let settings = AppSettings(defaults: defaults)

        settings.assign(4, to: .back)

        #expect(settings[button: .back] == 4)
        #expect(settings[button: .forward] == 3)
    }

    @Test func testChangingOneMappingPreservesTheOtherResolvedButton() {
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set(4, forKey: "backButtonNumber")
        let settings = AppSettings(defaults: defaults)
        #expect(settings[button: .forward] == 3)

        settings.assign(7, to: .back)
        let reloaded = AppSettings(defaults: defaults)
        #expect(reloaded[button: .back] == 7)
        #expect(reloaded[button: .forward] == 3)
    }

    @Test func testSwappingButtonsAppliesOneCompleteMapping() {
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let settings = AppSettings(defaults: defaults)
        var changes: [[Int]] = []
        settings.onChange = { [unowned settings] in
            changes.append([settings[button: .back], settings[button: .forward]])
        }

        settings.assign(3, to: .forward)
        #expect(changes == [[4, 3]])
    }

    /// Left, right, and middle are refused: the first two keep Set and Cancel clickable and the
    /// middle button belongs to autoscroll.
    @Test func testReservedButtonsAreRefused() {
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let settings = AppSettings(defaults: defaults)

        for reserved in [0, 1, 2] {
            settings.assign(reserved, to: .back)
            #expect(settings[button: .back] == 3, "button \(reserved) should not be assignable")
        }
    }

    @Test func disablingChecksAlsoRevokesAutomaticInstallation() {
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let settings = AppSettings(defaults: defaults)
        settings.automaticInstalls = true
        #expect(!settings.automaticInstalls)
        settings.automaticChecks = true
        settings.automaticInstalls = true
        #expect(AppSettings(defaults: defaults).automaticInstalls)
        settings.automaticChecks = false
        settings.automaticChecks = true
        #expect(!AppSettings(defaults: defaults).automaticInstalls)
    }
}
