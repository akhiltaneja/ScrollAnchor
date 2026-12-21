import AppKit
import ApplicationServices
import WindowHitTest

/// Brings the window under the pointer forward when autoscroll starts.
///
/// Every call in here is synchronous inter-process messaging, and a busy or beach-balling app can
/// take seconds to answer. Event taps run their callback on the main thread while the window server
/// holds up input delivery, so doing this work inline with a mouse event stalls every click and
/// keystroke on the machine — and eventually gets the tap disabled for running long. It runs on its
/// own queue instead, with an explicit messaging timeout as a second line of defence.
enum WindowRaiser {
    private static let queue = DispatchQueue(label: "app.scrollanchor.window-raiser", qos: .userInitiated)
    private static let messagingTimeout: Float = 0.25
    /// Depth to climb looking for something that answers `AXRaise`, since the element under the
    /// pointer is usually a control several levels below its window.
    private static let maxAncestorHops = 10

    /// - Parameter point: Pointer location in Core Graphics screen coordinates (origin top left).
    @MainActor
    static func raiseWindow(at point: CGPoint) -> Progress? {
        // An Accessibility query that lands on one of our own windows is answered in-process, on the
        // calling thread, by walking SwiftUI's view tree — which is main-actor only and traps when
        // reached from the background queue. Our own windows don't need the Accessibility API anyway.
        if let window = ownWindow(at: point) {
            NSApp.activate()
            window.orderFront(nil)
            return nil
        }

        // The user can stop scrolling and click a different window while AX is
        // waiting for a reply. Don't let a late result steal focus back.
        let request = Progress(totalUnitCount: 1)
        queue.async {
            guard !request.isCancelled, AXIsProcessTrusted(),
                  let element = element(at: point), !request.isCancelled else { return }

            var pid = pid_t()
            guard AXUIElementGetPid(element, &pid) == .success, pid != getpid() else { return }
            DispatchQueue.main.async { [pid] in
                guard !request.isCancelled else { return }
                NSRunningApplication(processIdentifier: pid)?.activate()
                request.completedUnitCount = 1
            }
            raise(element, request: request)
        }
        return request
    }

    /// The window of ours that is frontmost under `point`, looking through click-through windows such
    /// as the scroll indicator, or `nil` when another app's window (or none) is there.
    @MainActor
    private static func ownWindow(at point: CGPoint) -> NSWindow? {
        guard let primary = NSScreen.screens.first else { return nil }
        let location = WindowHitTest.cocoaPoint(fromCoreGraphics: point, primaryScreenMaxY: primary.frame.maxY)

        let number = WindowHitTest.frontmostOwnWindow(
            windowNumberBelow: { NSWindow.windowNumber(at: location, belowWindowWithWindowNumber: $0) },
            classify: { number in
                guard let window = NSApp.window(withWindowNumber: number) else { return .foreign }
                return window.ignoresMouseEvents ? .ownClickThrough : .own
            }
        )
        return number.flatMap { NSApp.window(withWindowNumber: $0) }
    }

    private static func element(at point: CGPoint) -> AXUIElement? {
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, messagingTimeout)

        var element: AXUIElement?
        guard AXUIElementCopyElementAtPosition(system, Float(point.x), Float(point.y), &element) == .success else {
            return nil
        }
        return element
    }

    private static func raise(_ element: AXUIElement, request: Progress) {
        var current = element
        for _ in 0..<maxAncestorHops {
            guard !request.isCancelled else { return }
            AXUIElementSetMessagingTimeout(current, messagingTimeout)
            if AXUIElementPerformAction(current, "AXRaise" as CFString) == .success { return }
            guard !request.isCancelled, let next = parent(of: current) else { return }
            current = next
        }
    }

    private static func parent(of element: AXUIElement) -> AXUIElement? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, "AXParent" as CFString, &value) == .success,
              let value,
              CFGetTypeID(value) == AXUIElementGetTypeID() else {
            return nil
        }
        return (value as! AXUIElement)
    }
}
