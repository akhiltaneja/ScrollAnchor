import AppKit
import SwiftUI

struct PermissionsPane: View {
    @ObservedObject var permissions: PermissionsMonitor

    var body: some View {
        SettingsForm {
            Section("Accessibility") {
                LabeledContent {
                    Label(
                        permissions.granted ? "Granted" : "Required",
                        systemImage: permissions.granted ? "checkmark.circle.fill" : "exclamationmark.circle"
                    )
                    .foregroundStyle(permissions.granted ? Color.green : Color.orange)
                } label: {
                    Text("Accessibility access")
                    Text(PermissionsMonitor.Permission.accessibility.explanation)
                }

                if permissions.granted {
                    LabeledContent("Mouse listener") {
                        if permissions.listenerActive {
                            Label("Active", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                        } else {
                            Label("Retrying…", systemImage: "arrow.clockwise").foregroundStyle(.orange)
                        }
                    }
                }

                LabeledContent {
                    Button("Open System Settings") {
                        permissions.openSystemSettings()
                    }
                } label: {
                    Text("App permission")
                    Text("Find ScrollAnchor under Privacy & Security → Accessibility.")
                }
            }

            if !permissions.granted, AppInfo.isRunningFromAppBundle {
                Section {
                    LabeledContent {
                        Button("Reveal in Finder") {
                            NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
                        }
                    } label: {
                        Text("This copy")
                        Text(AppInfo.bundlePath)
                            .font(.caption.monospaced())
                            .lineLimit(2)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                    }
                } footer: {
                    Text("If ScrollAnchor is missing from the Accessibility list, click + and select this copy. If it still shows as required after granting access, quit and reopen ScrollAnchor.")
                }
            }
        }
    }
}
