@preconcurrency import AppKit
@preconcurrency import ApplicationServices
import ButtonGate
import Preferences
import ScrollEngine
import WindowHitTest

@MainActor
private final class ScrollAnchorApp: NSObject, NSApplicationDelegate, NSMenuDelegate {
    /// What became of a middle-button press the tap swallowed.
    private enum MiddlePress {
        /// Still undecided: replayed as an ordinary click if the press ends without scrolling.
        case pending(CGEvent)
        /// Spent on scrolling, so only its release is left to swallow.
        case consumed
    }

    private let settings = AppSettings()
    private let permissions = PermissionsMonitor()
    private let indicator = ScrollIndicatorWindow()
    private let navigation = NavigationController()
    private let recorder = ButtonRecorder()

    private var statusItem: NSStatusItem?
    private var menu: NSMenu!
    private var settingsController: SettingsWindowController!

    private var eventTap: EventTap!
    private var healthTimer: DispatchSourceTimer?
    private var accessibilityPromptedThisRun = false
    /// Observe stop clicks while scrolling is latched and let AppKit deliver them normally.
    private var stopClickMonitor: Any?
    private var stopClickLocalMonitor: Any?

    private var scrollMode = ScrollMode.clickToToggle
    private var scroll = ScrollEngine()
    private var scrollTimer: DispatchSourceTimer?
    private var anchor: CGPoint?
    private var isActive = false
    private var sawMiddleButtonDown = false
    private var armedScrollStart: DispatchWorkItem?
    private var verticalStartTimer: DispatchSourceTimer?
    /// Button whose release still has to be swallowed after it was captured as a mapping.
    private var recordedButton: Int64?
    private var middlePress: MiddlePress?
    private var lastMiddleReplay: Date?
    /// Mapped navigation buttons currently held down, so their release can be swallowed too.
    private var heldNavigationButtons: Set<Int64> = []
    /// Latches each press's tap decision so the matching release follows it instead of
    /// re-deriving from whatever the settings and replay window happen to say at that moment.
    private var buttonGate = ButtonGate()

    private static let middleButton: Int64 = 2
    private static let scrollTick = DispatchTimeInterval.milliseconds(16)
    /// Stamped on the middle clicks ScrollAnchor replays so the tap recognizes its own work coming back
    /// around instead of treating it as a fresh press.
    private static let eventSignature: Int64 = 0x57_49_4E_4D
    /// Backstop for the signature. If a replayed click ever lost its mark, treating presses this
    /// soon after a replay as ordinary clicks is what keeps it from replaying itself forever.
    private static let replayGuardWindow: TimeInterval = 0.2
    /// Hold-to-scroll waits about a frame before engaging, which is short enough to feel immediate
    /// and long enough that an ordinary middle click passes through without the indicator blinking.
    private static let holdToScrollDelay: TimeInterval = 0.02

    private var holdToStart: Bool { scrollMode == .holdToStart }
    private var holdToStartDelay: TimeInterval { settings.holdToStartDelay }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        eventTap = EventTap(eventsOfInterest: [.otherMouseDown, .otherMouseUp]) { [weak self] type, event in
            guard let self else { return Unmanaged.passUnretained(event) }
            return handleEvent(type: type, event: event)
        }
        eventTap.onDisabled = { [weak self] in
            self?.resetEventState()
        }

        settings.onChange = { [weak self] in
            self?.applySettings()
        }
        recorder.onRecord = { [weak self] direction, button in
            self?.settings.assign(button, to: direction)
        }
        settingsController = SettingsWindowController(
            settings: settings,
            permissions: permissions,
            recorder: recorder
        )
        configureMainMenu()
        configureMenu()
        applySettings()
        observeSystemEvents()
        // Prompt after the run loop is spinning; asking during didFinishLaunching often swallows
        // the system dialogs.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            self?.requestPermissions()
        }
        eventTap.install()
        startHealthTimer()
    }

    func applicationWillTerminate(_ notification: Notification) {
        stopScrolling()
        healthTimer?.cancel()
        healthTimer = nil
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        NotificationCenter.default.removeObserver(self)
        eventTap.tearDown()
    }

    // MARK: - Menu bar

    /// AppKit only honors ⌘W / ⌘Q (and ⌘,) from the application main menu — the status-item
    /// menu's key equivalents do nothing while the settings window is key.
    private func configureMainMenu() {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        appMenuItem.submenu = appMenu

        let settingsItem = NSMenuItem(
            title: "Settings…",
            action: #selector(showSettings),
            keyEquivalent: ","
        )
        settingsItem.target = self
        appMenu.addItem(settingsItem)
        appMenu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit \(AppInfo.name)",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        appMenu.addItem(quitItem)

        let fileMenuItem = NSMenuItem()
        mainMenu.addItem(fileMenuItem)
        let fileMenu = NSMenu(title: "File")
        fileMenuItem.submenu = fileMenu
        fileMenu.addItem(NSMenuItem(
            title: "Close",
            action: #selector(NSWindow.performClose(_:)),
            keyEquivalent: "w"
        ))

        NSApp.mainMenu = mainMenu
    }

    private func configureMenu() {
        menu = NSMenu()
        menu.delegate = self
        menuNeedsUpdate(menu)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu === self.menu else { return }
        menu.removeAllItems()

        let mode = NSMenuItem(title: "Scroll Mode", action: nil, keyEquivalent: "")
        mode.submenu = NSMenu()
        for choice in ScrollMode.allCases {
            let item = NSMenuItem(title: choice.title, action: #selector(selectScrollMode(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = choice.rawValue
            item.state = settings.scrollMode == choice ? .on : .off
            mode.submenu?.addItem(item)
        }
        menu.addItem(mode)

        let speed = NSMenuItem(title: "Scroll Speed", action: nil, keyEquivalent: "")
        speed.submenu = NSMenu()
        let speeds = Set([50, 75, 100, 125, 150, 200, 300, settings.scrollSpeedPercent])
        for percent in speeds.sorted() {
            let item = NSMenuItem(title: "\(percent)%", action: #selector(selectScrollSpeed(_:)), keyEquivalent: "")
            item.target = self
            item.tag = percent
            item.state = settings.scrollSpeedPercent == percent ? .on : .off
            speed.submenu?.addItem(item)
        }
        menu.addItem(speed)

        let indicator = NSMenuItem(title: "Indicator", action: nil, keyEquivalent: "")
        indicator.submenu = NSMenu()
        for placement in IndicatorPlacement.allCases {
            let item = NSMenuItem(title: placement.title, action: #selector(selectIndicatorPlacement(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = placement.rawValue
            item.state = settings.indicatorPlacement == placement ? .on : .off
            indicator.submenu?.addItem(item)
        }
        menu.addItem(indicator)

        menu.addItem(.separator())
        let settingsItem = NSMenuItem(title: "More Settings…", action: #selector(showSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let quitItem = NSMenuItem(title: "Quit ScrollAnchor", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quitItem.target = NSApp
        menu.addItem(quitItem)
    }

    @objc private func selectScrollMode(_ item: NSMenuItem) {
        guard let value = item.representedObject as? String, let mode = ScrollMode(rawValue: value) else { return }
        settings.scrollMode = mode
    }

    @objc private func selectScrollSpeed(_ item: NSMenuItem) {
        settings.scrollSpeedPercent = item.tag
    }

    @objc private func selectIndicatorPlacement(_ item: NSMenuItem) {
        guard let value = item.representedObject as? String, let placement = IndicatorPlacement(rawValue: value) else { return }
        settings.indicatorPlacement = placement
    }

    private func installStatusItem() {
        guard statusItem == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.menu = menu
        item.button?.image = Self.menuBarIcon()
        item.button?.toolTip = AppInfo.name
        statusItem = item
    }

    private func removeStatusItem() {
        guard let statusItem else { return }
        NSStatusBar.system.removeStatusItem(statusItem)
        self.statusItem = nil
    }

    /// Classic middle-button autoscroll glyph for the menu bar (template image).
    private static func menuBarIcon() -> NSImage {
        let pointSize: CGFloat = 18
        let image = NSImage(size: NSSize(width: pointSize, height: pointSize), flipped: false) { rect in
            let inset = rect.insetBy(dx: 1.25, dy: 1.25)
            let circle = NSBezierPath(ovalIn: inset)
            circle.lineWidth = 1.4
            NSColor.black.setStroke()
            circle.stroke()

            let cx = inset.midX
            let cy = inset.midY
            let triangleWidth = inset.width * 0.36
            let triangleHeight = inset.height * 0.18
            let gap = inset.height * 0.07
            let dotRadius = inset.width * 0.07

            NSColor.black.setFill()

            let upTip = NSPoint(x: cx, y: cy + gap + triangleHeight + dotRadius + 0.5)
            let up = NSBezierPath()
            up.move(to: upTip)
            up.line(to: NSPoint(x: upTip.x - triangleWidth / 2, y: upTip.y - triangleHeight))
            up.line(to: NSPoint(x: upTip.x + triangleWidth / 2, y: upTip.y - triangleHeight))
            up.close()
            up.fill()

            NSBezierPath(ovalIn: NSRect(
                x: cx - dotRadius,
                y: cy - dotRadius,
                width: dotRadius * 2,
                height: dotRadius * 2
            )).fill()

            let downTip = NSPoint(x: cx, y: cy - gap - triangleHeight - dotRadius - 0.5)
            let down = NSBezierPath()
            down.move(to: downTip)
            down.line(to: NSPoint(x: downTip.x - triangleWidth / 2, y: downTip.y + triangleHeight))
            down.line(to: NSPoint(x: downTip.x + triangleWidth / 2, y: downTip.y + triangleHeight))
            down.close()
            down.fill()

            return true
        }
        image.isTemplate = true
        return image
    }

    @objc private func showSettings() {
        checkHealth()
        settingsController.show()
    }

    /// Reopening from Finder or Spotlight is the only way back once the icon is hidden.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if settings.menuBarIconHidden {
            settings.menuBarIconHidden = false
        }
        if !flag {
            showSettings()
        }
        return true
    }

    private func applySettings() {
        if scrollMode != settings.scrollMode {
            stopScrolling()
            claimMiddlePress()
            scrollMode = settings.scrollMode
        }
        settingsController.applyAppearance(settings.settingsAppearance)
        indicator.configure(
            style: settings.indicatorStyle,
            placement: settings.indicatorPlacement,
            darkMode: settings.darkMode,
            size: CGFloat(settings.markerSize)
        )
        scroll.speed = ScrollEngine.baseSpeed * CGFloat(settings.scrollSpeedPercent) / 100
        scroll.reverseVertical = settings.reverseScrollDirectionVertical
        scroll.reverseHorizontal = settings.reverseScrollDirectionHorizontal

        navigation.enabled = settings.sideButtonsEnabled
        navigation.method = settings.navigationMethod
        navigation.triggerOnMouseDown = settings.triggerOnMouseDown
        navigation.buttons = NavigationDirection.allCases.reduce(into: [:]) { buttons, direction in
            buttons[direction] = Int64(settings[button: direction])
        }

        if settings.menuBarIconHidden {
            removeStatusItem()
        } else {
            installStatusItem()
        }
    }

    // MARK: - Permissions and health

    /// Ask for Accessibility. A modifying event tap is authorized via this grant on modern macOS.
    @objc private func requestPermissions() {
        if !AXIsProcessTrusted(), !accessibilityPromptedThisRun {
            accessibilityPromptedThisRun = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                guard let self, !AXIsProcessTrusted() else { return }
                self.permissions.request()
            }
        }
        checkHealth()
    }

    /// One timer covers waiting for the grant and watching a live tap for the silent death macOS
    /// inflicts on it. Everything it calls is a local check, so the interval costs nothing
    /// measurable while idle.
    private func startHealthTimer() {
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now() + .seconds(1), repeating: .seconds(2), leeway: .milliseconds(500))
        timer.setEventHandler { [weak self] in
            self?.checkHealth()
        }
        healthTimer = timer
        timer.resume()
    }

    @objc private func checkHealth() {
        if !AXIsProcessTrusted(), !accessibilityPromptedThisRun {
            accessibilityPromptedThisRun = true
            permissions.request()
        }
        eventTap.verify()
        permissions.refresh()
    }

    private func observeSystemEvents() {
        let workspace = NSWorkspace.shared.notificationCenter
        for name: Notification.Name in [
            NSWorkspace.didWakeNotification,
            NSWorkspace.screensDidWakeNotification,
            NSWorkspace.sessionDidBecomeActiveNotification
        ] {
            workspace.addObserver(self, selector: #selector(systemDidResume), name: name, object: nil)
        }
        for name: Notification.Name in [
            NSWorkspace.willSleepNotification,
            NSWorkspace.screensDidSleepNotification,
            NSWorkspace.sessionDidResignActiveNotification
        ] {
            workspace.addObserver(self, selector: #selector(systemWillSuspend), name: name, object: nil)
        }
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(checkHealth),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    /// A latched scroll cannot survive the machine going away, because the click that would have
    /// ended it is never coming.
    @objc private func systemWillSuspend() {
        resetEventState()
    }

    /// Sleep, screen lock, fast user switching and display changes all tear event taps down without
    /// telling anyone, so a resume rebuilds rather than trusting the handle we still hold.
    @objc private func systemDidResume() {
        resetEventState()
        eventTap.rebuild()
        permissions.refresh()
    }

    /// Drops everything that was waiting on an event stream we are no longer sure of. Releases seen
    /// before the tap went away will never arrive, so nothing may stay latched on one.
    private func resetEventState() {
        stopScrolling()
        heldNavigationButtons.removeAll()
        buttonGate.reset()
        recordedButton = nil
        middlePress = nil
    }

    // MARK: - Event handling

    /// Runs on the main thread with system-wide input delivery held up behind it, so everything it
    /// touches has to be a local, non-blocking call.
    private func handleEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        // A middle click ScrollAnchor is replaying, on its way back out to the app under the pointer.
        if event.getIntegerValueField(.eventSourceUserData) == Self.eventSignature {
            return Unmanaged.passUnretained(event)
        }

        let button = event.getIntegerValueField(.mouseEventButtonNumber)
        let isDown = type == .otherMouseDown

        if consumeForRecording(isDown: isDown, button: button) { return nil }

        if !isDown, heldNavigationButtons.contains(button) {
            // The press was swallowed under the mapping in force at the time. Honor that record
            // rather than the current mapping, which may have changed while the button was held.
            return handleNavigationButton(navigation.direction(for: button), button: button, isDown: isDown)
        }

        if navigation.enabled, let direction = navigation.direction(for: button) {
            return handleNavigationButton(direction, button: button, isDown: isDown)
        }

        guard button == Self.middleButton else { return Unmanaged.passUnretained(event) }
        return handleMiddleButton(isDown: isDown, event: event)
    }

    /// Both halves of a mapped click are swallowed. Letting one through leaves the app under the
    /// pointer with an unmatched press or release, and browsers that act on buttons 4 and 5
    /// themselves would navigate a second time on top of the swipe ScrollAnchor just sent.
    private func handleNavigationButton(
        _ direction: NavigationDirection?,
        button: Int64,
        isDown: Bool
    ) -> Unmanaged<CGEvent>? {
        // Mapped buttons never reach the click monitors used by the hold modes.
        if scrollMode != .clickToToggle {
            stopScrolling()
        }

        if isDown {
            heldNavigationButtons.insert(button)
            if let direction, navigation.triggerOnMouseDown {
                navigation.perform(direction)
            }
        } else if heldNavigationButtons.remove(button) != nil, !navigation.triggerOnMouseDown {
            // Step 9: toggling the feature off mid-hold must not navigate.
            if let direction, navigation.enabled {
                navigation.perform(direction)
            }
        }
        return nil
    }

    /// The middle button is always swallowed here and handed back later, if at all. Letting the
    /// press through as it happens means every scroll also leaves a middle click under the pointer,
    /// which in a browser opens a tab each time you finish scrolling. Holding it back costs nothing
    /// — a middle click that turns out to be just a click is replayed on release, which is when
    /// apps act on it anyway.
    private func handleMiddleButton(isDown: Bool, event: CGEvent) -> Unmanaged<CGEvent>? {
        if isDown {
            // Remember whether to pass the release through even if settings change mid-click.
            let action: ButtonAction = scrollMode != .clickToToggle && isReplayEcho() ? .passThrough : .swallow
            guard buttonGate.press(button: Self.middleButton, action: action) == .swallow else {
                return Unmanaged.passUnretained(event)
            }
            if isActive {
                stopScrolling()
                middlePress = .consumed
                return nil
            }

            middlePress = event.copy().map(MiddlePress.pending)
            if scrollMode == .clickToToggle {
                armVerticalStart(from: cocoaLocation(for: event), target: event.location)
            } else {
                armScrollStart(anchor: currentPointerLocation(), target: event.location)
            }
            return nil
        }

        guard buttonGate.release(button: Self.middleButton, fallback: .swallow) == .swallow else {
            return Unmanaged.passUnretained(event)
        }
        // Catch a qualifying move immediately before release, between timer samples.
        if scrollMode == .clickToToggle, case .pending(let down) = middlePress {
            startVerticalScrollIfNeeded(from: cocoaLocation(for: down), to: cocoaLocation(for: event), target: down.location)
        }
        let press = middlePress
        middlePress = nil
        switch scrollMode {
        case .clickToToggle: cancelArmedScrollStart()
        case .holdToScroll: stopScrolling()
        case .holdToStart: cancelArmedScrollStart()
        }
        if case .pending(let down) = press {
            replayMiddleClick(down: down, up: event)
        }
        return nil
    }

    /// Marks the swallowed press as spent, so releasing the button no longer replays it as a click.
    private func claimMiddlePress() {
        if case .pending = middlePress {
            middlePress = .consumed
        }
    }

    private func isReplayEcho() -> Bool {
        guard let lastMiddleReplay else { return false }
        return Date().timeIntervalSince(lastMiddleReplay) < Self.replayGuardWindow
    }

    private func replayMiddleClick(down: CGEvent, up: CGEvent) {
        guard let up = up.copy() else { return }
        lastMiddleReplay = Date()
        for event in [down, up] {
            event.setIntegerValueField(.eventSourceUserData, value: Self.eventSignature)
        }
        // Posted after the callback returns, both to keep the tap quick and to stay clear of
        // injecting into the stream the window server is still handing us.
        DispatchQueue.main.async {
            down.post(tap: .cgSessionEventTap)
            up.post(tap: .cgSessionEventTap)
        }
    }

    /// Feeds a press to the settings window while it is waiting to learn a button, and keeps both
    /// halves of that click from reaching any app. Presses it cannot map — the middle button, which
    /// autoscroll owns — are swallowed too, so nothing fires while the user is aiming at a button.
    private func consumeForRecording(isDown: Bool, button: Int64) -> Bool {
        guard recorder.listeningFor != nil || recordedButton == button else { return false }

        if isDown {
            recordedButton = button
            _ = recorder.record(button)
            return true
        }
        if recordedButton == button {
            recordedButton = nil
            return true
        }
        return false
    }

    // MARK: - Autoscroll

    private func armVerticalStart(from start: CGPoint, target: CGPoint) {
        cancelArmedScrollStart()
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now() + Self.scrollTick, repeating: Self.scrollTick, leeway: .milliseconds(2))
        timer.setEventHandler { [weak self] in
            guard let self else { return }
            startVerticalScrollIfNeeded(from: start, to: currentPointerLocation(), target: target)
        }
        verticalStartTimer = timer
        timer.resume()
    }

    private func startVerticalScrollIfNeeded(from start: CGPoint, to pointer: CGPoint, target: CGPoint) {
        guard case .pending = middlePress,
              let anchor = scroll.verticalActivationAnchor(from: start, to: pointer) else { return }
        startScrolling(anchor: anchor, target: target)
    }

    /// The hold modes wait before scrolling: hold-to-start waits for the
    /// user's latch delay, hold-to-scroll for a single frame. The anchor stays where the button
    /// went down either way, so the wait costs no accuracy.
    private func armScrollStart(anchor: CGPoint, target: CGPoint) {
        cancelArmedScrollStart()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            armedScrollStart = nil
            startScrolling(anchor: anchor, target: target)
        }
        armedScrollStart = work
        let delay = holdToStart ? holdToStartDelay : Self.holdToScrollDelay
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func cancelArmedScrollStart() {
        armedScrollStart?.cancel()
        armedScrollStart = nil
        verticalStartTimer?.cancel()
        verticalStartTimer = nil
    }

    private func startScrolling(anchor: CGPoint, target: CGPoint) {
        guard eventTap.isInstalled, !isActive else { return }

        cancelArmedScrollStart()
        self.anchor = anchor
        isActive = true
        sawMiddleButtonDown = false
        scroll.reset()
        indicator.show(at: anchor)
        if scrollMode != .holdToScroll {
            // A latched gesture has already spent the press.
            claimMiddlePress()
            startStopClickMonitor()
        }

        scrollTimer?.cancel()
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now(), repeating: Self.scrollTick, leeway: .milliseconds(2))
        timer.setEventHandler { [weak self] in
            self?.emitScrollTick()
        }
        scrollTimer = timer
        timer.resume()

        // Raising the window talks to another process over the Accessibility API and can stall for
        // as long as that process takes to answer, so it never runs inline with the event.
        WindowRaiser.raiseWindow(at: target)
    }

    private func stopScrolling() {
        cancelArmedScrollStart()
        guard isActive else { return }

        stopStopClickMonitor()
        scrollTimer?.cancel()
        scrollTimer = nil
        anchor = nil
        sawMiddleButtonDown = false
        isActive = false
        scroll.reset()
        indicator.hide()
    }

    private func startStopClickMonitor() {
        stopStopClickMonitor()
        var mask: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown]
        if holdToStart {
            mask.insert(.otherMouseDown)
        }
        // AppKit calls both monitors on the main thread. Stop scrolling before the next middle press.
        stopClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.stopScrolling()
            }
        }
        stopClickLocalMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            MainActor.assumeIsolated {
                self?.stopScrolling()
            }
            return event
        }
    }

    private func stopStopClickMonitor() {
        if let stopClickMonitor {
            NSEvent.removeMonitor(stopClickMonitor)
            self.stopClickMonitor = nil
        }
        if let stopClickLocalMonitor {
            NSEvent.removeMonitor(stopClickLocalMonitor)
            self.stopClickLocalMonitor = nil
        }
    }

    private func emitScrollTick() {
        guard isActive, let anchor else { return }
        guard !shouldEndOnButtonRelease() else {
            stopScrolling()
            return
        }

        let pointer = currentPointerLocation()
        indicator.updatePointerPosition(pointer)
        let offset = CGVector(dx: pointer.x - anchor.x, dy: pointer.y - anchor.y)
        guard let delta = scroll.tick(offset: offset) else { return }

        // The press moved something, so it was a scroll rather than a click.
        claimMiddlePress()

        guard let scrollEvent = CGEvent(
            scrollWheelEvent2Source: nil,
            units: .pixel,
            wheelCount: 2,
            wheel1: delta.vertical,
            wheel2: delta.horizontal,
            wheel3: 0
        ) else {
            return
        }

        scrollEvent.post(tap: .cgSessionEventTap)
    }

    /// Hold-to-scroll ends on the middle button's release. If that release never reaches the tap —
    /// because the system disabled it mid-press, which it does for secure input fields among other
    /// things — the physical button state is the only thing left that can end the scroll.
    ///
    /// Only a state that has read as pressed at least once is allowed to end anything. The tap
    /// deletes the press on its way past, so a source that counts deleted events reports the button
    /// as up for the whole scroll; waiting to see it down first means a source that cannot see it
    /// simply never votes, rather than cutting every scroll short.
    private func shouldEndOnButtonRelease() -> Bool {
        guard scrollMode == .holdToScroll else { return false }
        let isDown = CGEventSource.buttonState(.hidSystemState, button: .center)
            || CGEventSource.buttonState(.combinedSessionState, button: .center)
        if isDown {
            sawMiddleButtonDown = true
            return false
        }
        return sawMiddleButtonDown
    }

    private func cocoaLocation(for event: CGEvent) -> CGPoint {
        guard let primary = NSScreen.screens.first else { return currentPointerLocation() }
        return WindowHitTest.cocoaPoint(fromCoreGraphics: event.location, primaryScreenMaxY: primary.frame.maxY)
    }

    private func currentPointerLocation() -> CGPoint {
        NSEvent.mouseLocation
    }
}

let app = NSApplication.shared
private let delegate = ScrollAnchorApp()
app.delegate = delegate
app.run()
