import AppKit
import Preferences
import SwiftUI

struct GeneralPane: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var updates: UpdateController

    @ViewState private var loginItemError: String?
    @ViewState private var isConfirmingReset = false

    var body: some View {
        SettingsForm {
            Section("Appearance") {
                LabeledContent("Settings appearance") {
                    Picker("Settings appearance", selection: $settings.settingsAppearance) {
                        Text("System").tag(SettingsAppearance.system)
                        Text("Light").tag(SettingsAppearance.light)
                        Text("Dark").tag(SettingsAppearance.dark)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                }
            }

            Section("Software Update") {
                LabeledContent {
                    HStack {
                        if updates.busy { ProgressView().controlSize(.small) }
                        Button("Check for Updates…") { updates.check() }
                            .disabled(updates.busy)
                    }
                } label: {
                    Text("Version " + AppInfo.versionDescription)
                    if !updates.status.isEmpty { Text(updates.status) }
                }
                if let release = updates.available {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("What’s new in " + release.version).font(.headline)
                        Text(verbatim: release.notes).textSelection(.enabled)
                        Button("Install and Restart") { updates.install() }
                            .disabled(updates.busy)
                    }
                }
                Toggle(isOn: $settings.automaticChecks) {
                    Text("Automatically check for updates")
                    Text("Check GitHub daily while ScrollAnchor is running.")
                }
                Toggle(isOn: $settings.automaticInstalls) {
                    Text("Automatically install updates")
                    Text("Install signed releases and restart. macOS may ask for Accessibility access again.")
                }
                .disabled(!settings.automaticChecks)
            }

            Section("Startup") {
                Toggle(isOn: launchAtLogin) {
                    Text("Open at login")
                    Text("Start ScrollAnchor automatically when you log in to your Mac.")
                }

                if let loginItemError {
                    Label(loginItemError, systemImage: "exclamationmark.triangle.fill")
                        .font(.callout)
                        .foregroundStyle(.orange)
                }
            }

            Section("Menu Bar") {
                Toggle(isOn: $settings.menuBarIconHidden) {
                    Text("Hide the menu bar icon")
                    Text("ScrollAnchor keeps running. Open it again from Finder or Spotlight to bring the icon back.")
                }
            }

            Section {
                LabeledContent {
                    Button("Restore Defaults…") {
                        isConfirmingReset = true
                    }
                } label: {
                    Text("Reset")
                    Text("Resets appearance, scrolling, button mappings, updates, and menu bar options.")
                }

                LabeledContent {
                    Button("Quit ScrollAnchor") {
                        NSApp.terminate(nil)
                    }
                } label: {
                    Text("Quit")
                    Text("Stops the event tap, so the mouse goes back to its default behavior.")
                }
            }
        }
        .confirmationDialog(
            "Restore all settings to their defaults?",
            isPresented: $isConfirmingReset
        ) {
            Button("Restore Defaults", role: .destructive) {
                settings.restoreDefaults()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Open at login is managed by macOS.")
        }
    }

    private var launchAtLogin: Binding<Bool> {
        Binding(
            get: { settings.launchAtLogin },
            set: { enabled in
                do {
                    try settings.setLaunchAtLogin(enabled)
                    loginItemError = nil
                } catch {
                    loginItemError = "macOS refused the login item: \(error.localizedDescription)"
                }
            }
        )
    }
}
