@preconcurrency import AppKit
@preconcurrency import ApplicationServices
import ButtonGate
import Preferences
import ScrollEngine
import WindowHitTest

@MainActor
private final class ScrollAnchorApp: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let settings = AppSettings()
    private lazy var updates = UpdateController(settings: settings)
    private let permissions = PermissionsMonitor()
    private let indicator = ScrollIndicatorWindow()
    private let navigation = NavigationController()
    private let recorder = ButtonRecorder()

    private var statusItem: NSStatusItem?
    private var menu: NSMenu!
    private var settingsController: SettingsWindowController!

    private var eventTap: EventTap!
    private var healthTimer: DispatchSourceTimer?
    private var gesture = MiddleGesture(mode: .clickToToggle)
    private var buttonGate = ButtonGate()
    private var scroll = ScrollEngine()
    private var scrollTimer: DispatchSourceTimer?
    private var pendingRaise: Progress?
    private var anchor: CGPoint?
    private var sawMiddleButtonDown = false
    private var armedScrollStart: DispatchWorkItem?

    private static let middleButton: Int64 = 2
    private static let scrollTick = DispatchTimeInterval.milliseconds(16)
    /// Hold-to-scroll waits about a frame before engaging, which is short enough to feel immediate
    /// and long enough that an ordinary middle click passes through without the indicator blinking.
    private static let holdToScrollDelay: TimeInterval = 0.02

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        let mouseEvents: [CGEventType] = [
            .leftMouseDown, .rightMouseDown, .otherMouseDown, .otherMouseDragged, .otherMouseUp
        ]
        eventTap = EventTap(eventsOfInterest: mouseEvents) { [weak self] proxy, type, event in
            guard let self else { return Unmanaged.passUnretained(event) }
            return handleEvent(proxy: proxy, type: type, event: event)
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
        updates.canRestart = { [weak self] in
            guard let self else { return false }
            return !gesture.isActive && armedScrollStart == nil && recorder.listeningFor == nil &&
                NSEvent.pressedMouseButtons == 0
        }
        updates.pauseInput = { [weak self] in
            self?.resetEventState()
            self?.eventTap.tearDown()
        }
        updates.resumeInput = { [weak self] in self?.checkHealth() }
        settingsController = SettingsWindowController(
            updates: updates,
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
            self?.permissions.requestIfNeeded()
        }
        checkHealth()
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

        let updateItem = NSMenuItem(
            title: updates.available == nil ? "Check for Updates…" : "Update Available…",
            action: #selector(showUpdates), keyEquivalent: ""
        )
        updateItem.target = self
        menu.addItem(updateItem)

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

    @objc private func showUpdates() {
        showSettings()
        updates.showGeneral.send()
        if updates.available == nil { updates.check() }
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
        updates.applySettings()
        if gesture.mode != settings.scrollMode {
            stopScrolling()
            gesture = MiddleGesture(mode: settings.scrollMode)
        }
        if !settings.sideButtonsEnabled, recorder.listeningFor != nil {
            recorder.cancel()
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

    /// Check for permission changes and recover a disabled listener without prompting again.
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
        guard !updates.restarting else { return }
        eventTap.verify()
        permissions.refresh(listenerActive: eventTap.isActive)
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
        guard !updates.restarting else { return }
        resetEventState()
        eventTap.rebuild()
        permissions.refresh(listenerActive: eventTap.isActive)
    }

    /// Drops everything that was waiting on an event stream we are no longer sure of. Releases seen
    /// before the tap went away will never arrive, so nothing may stay latched on one.
    private func resetEventState() {
        stopScrolling()
        buttonGate.reset()
        if recorder.listeningFor != nil { recorder.cancel() }
    }

    // MARK: - Event handling

    /// The tap already sees button presses in order. Always pass primary clicks along,
    /// including the click that ends a scroll or cancels a pending gesture.
    private func handleEvent(
        proxy: CGEventTapProxy, type: CGEventType, event: CGEvent
    ) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(event)
        if type == .leftMouseDown || type == .rightMouseDown {
            stopScrolling()
            return pass
        }

        let button = event.getIntegerValueField(.mouseEventButtonNumber)
        let action: ButtonAction
        switch type {
        case .otherMouseDown:
            if recorder.listeningFor != nil {
                _ = buttonGate.press(button: button, action: .swallow)
                _ = recorder.record(button)
                return nil
            }
            if button == Self.middleButton {
                action = buttonGate.press(button: button, action: .middle)
            } else {
                let direction = navigation.enabled ? navigation.direction(for: button) : nil
                if gesture.mode == .holdToStart || (gesture.mode == .holdToScroll && direction != nil) {
                    stopScrolling()
                }
                action = buttonGate.pressSideButton(
                    button, direction: direction, triggerOnPress: navigation.triggerOnMouseDown
                )
            }
        case .otherMouseDragged:
            action = buttonGate.drag(button: button)
        case .otherMouseUp:
            action = buttonGate.release(button: button)
        default:
            return pass
        }

        switch action {
        case .passThrough:
            return pass
        case .swallow:
            return nil
        case .navigate(let direction):
            // Cancel a pending release action if its mapping was removed or reassigned.
            if navigation.enabled, navigation.direction(for: button) == direction {
                navigation.perform(direction)
            }
            return nil
        case .middle:
            break
        }

        let result: MiddleGesture.Action
        switch type {
        case .otherMouseDown:
            guard let down = event.copy() else {
                _ = buttonGate.press(button: button, action: .passThrough)
                return pass
            }
            result = gesture.press(down)
        case .otherMouseDragged:
            result = gesture.move(to: event.location, engine: scroll)
        case .otherMouseUp:
            cancelArmedScrollStart()
            result = gesture.release(at: event.location, engine: scroll)
        default:
            return pass
        }

        switch result {
        case .none: break
        case .armHold: armScrollStart()
        case .start(let anchor, let target): startScrolling(anchor: anchor, target: target)
        case .stop: stopScrolling()
        case .click(let down):
            stopScrolling()
            // Insert the saved press immediately before the real release, downstream
            // of this tap. Neither event can re-enter the gesture recognizer.
            down.tapPostEvent(proxy)
            return pass
        }
        return nil
    }

    // MARK: - Autoscroll

    private func armScrollStart() {
        cancelArmedScrollStart()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            armedScrollStart = nil
            if case .start(let anchor, let target) = gesture.holdElapsed() {
                startScrolling(anchor: anchor, target: target)
            }
        }
        armedScrollStart = work
        let delay = gesture.mode == .holdToStart ? settings.holdToStartDelay : Self.holdToScrollDelay
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func cancelArmedScrollStart() {
        armedScrollStart?.cancel()
        armedScrollStart = nil
    }

    private func startScrolling(anchor: CGPoint, target: CGPoint) {
        // Defer window server work until after the input callback. A click or reset
        // before the first tick cancels the timer without flashing the indicator.
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now(), repeating: Self.scrollTick, leeway: .milliseconds(2))
        timer.setEventHandler { [weak self] in
            guard let self, gesture.isActive else { return }
            if self.anchor == nil {
                guard let primary = NSScreen.screens.first else {
                    stopScrolling()
                    return
                }
                let point = WindowHitTest.cocoaPoint(fromCoreGraphics: anchor, primaryScreenMaxY: primary.frame.maxY)
                self.anchor = point
                indicator.show(at: point)
                pendingRaise = WindowRaiser.raiseWindow(at: target)
            }
            emitScrollTick()
        }
        scrollTimer = timer
        timer.resume()
    }

    private func stopScrolling() {
        gesture.cancel()
        cancelArmedScrollStart()
        guard let scrollTimer else { return }

        pendingRaise?.cancel()
        pendingRaise = nil
        scrollTimer.cancel()
        self.scrollTimer = nil
        anchor = nil
        sawMiddleButtonDown = false
        scroll.reset()
        indicator.hide()
    }

    private func emitScrollTick() {
        guard let anchor else { return }
        guard !shouldEndOnButtonRelease() else {
            stopScrolling()
            return
        }

        let pointer = NSEvent.mouseLocation
        indicator.updatePointerPosition(pointer)
        let offset = CGVector(dx: pointer.x - anchor.x, dy: pointer.y - anchor.y)
        guard let delta = scroll.tick(offset: offset) else { return }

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

        gesture.didScroll()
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
        guard gesture.mode == .holdToScroll else { return false }
        let isDown = CGEventSource.buttonState(.hidSystemState, button: .center)
            || CGEventSource.buttonState(.combinedSessionState, button: .center)
        if isDown {
            sawMiddleButtonDown = true
            return false
        }
        return sawMiddleButtonDown
    }
}

let app = NSApplication.shared
private let delegate = ScrollAnchorApp()
app.delegate = delegate
app.run()
