import AppKit
import AppUpdates
import Combine
import Preferences

@MainActor
final class UpdateController: ObservableObject {
    @Published private(set) var status = ""
    @Published private(set) var busy = false
    @Published private(set) var available: Release?
    let showGeneral = PassthroughSubject<Void, Never>()
    var canRestart: () -> Bool = { true }
    var pauseInput: () -> Void = {}
    var resumeInput: () -> Void = {}

    private let settings: AppSettings
    private let app = Bundle.main.bundleURL
    private let installed = try? AppVersion(at: Bundle.main.bundleURL)
    private var schedule: Task<Void, Never>?
    private var previousAutoInstall = false
    private var retryWhenIdle = false
    private let lastCheckKey = "lastUpdateAttempt"
    private(set) var restarting = false

    init(settings: AppSettings) {
        self.settings = settings
    }

    func applySettings() {
        let enableInstall = settings.automaticInstalls && !previousAutoInstall
        previousAutoInstall = settings.automaticInstalls
        if !settings.automaticInstalls { retryWhenIdle = false }
        guard settings.automaticChecks else {
            schedule?.cancel()
            schedule = nil
            return
        }
        if enableInstall, available != nil { install(automatic: true) }
        guard schedule == nil else { return }
        schedule = Task { [weak self] in
            while !Task.isCancelled {
                self?.checkIfDue()
                do { try await Task.sleep(for: .seconds(900)) } catch { return }
            }
        }
    }

    private func checkIfDue() {
        if retryWhenIdle, settings.automaticInstalls, canRestart() {
            install(automatic: true)
            return
        }
        let last = UserDefaults.standard.object(forKey: lastCheckKey) as? Date
        if UpdateClient.due(lastAttempt: last) { check(automatic: true) }
    }

    func check(automatic: Bool = false) {
        guard !busy, !automatic || settings.automaticChecks else { return }
        guard let installed else {
            status = "Use the packaged ScrollAnchor app to check for updates."
            return
        }
        busy = true
        status = "Checking GitHub…"
        available = nil
        retryWhenIdle = false
        UserDefaults.standard.set(Date(), forKey: lastCheckKey)
        Task {
            do {
                available = try await UpdateClient.check(installed: installed)
                if let available {
                    status = "Version \(available.version) is available."
                } else {
                    status = "You’re up to date."
                }
            } catch {
                status = error.localizedDescription
            }
            busy = false
            if automatic, settings.automaticInstalls { install(automatic: true) }
        }
    }

    func install(automatic: Bool = false) {
        guard !busy, let update = available else { return }
        retryWhenIdle = false
        busy = true
        status = "Downloading and verifying \(update.version)…"
        Task {
            do {
                let archive = try await UpdateClient.download(update)
                try await update.install(archive: archive, at: app) { [self] in
                    guard !automatic || settings.automaticInstalls, canRestart() else { return false }
                    restarting = true
                    status = "Restarting ScrollAnchor…"
                    pauseInput()
                    return true
                } launch: { url in
                    let config = NSWorkspace.OpenConfiguration()
                    config.createsNewApplicationInstance = true
                    config.activates = false
                    let process = try await NSWorkspace.shared.openApplication(at: url, configuration: config)
                    guard process.processIdentifier != ProcessInfo.processInfo.processIdentifier,
                          !process.isTerminated else { throw UpdateError.invalid }
                }
                NSApp.terminate(nil)
            } catch {
                if restarting {
                    restarting = false
                    resumeInput()
                }
                if error is CancellationError {
                    retryWhenIdle = automatic && settings.automaticInstalls
                    status = retryWhenIdle
                        ? "Update paused. ScrollAnchor will retry when idle."
                        : "Update paused. Choose Install and Restart when ready."
                } else {
                    status = error.localizedDescription
                }
                busy = false
            }
        }
    }
}
