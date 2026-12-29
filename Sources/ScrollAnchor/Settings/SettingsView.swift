import Preferences
import SwiftUI

// Select the property wrapper when the toolchain does not include SwiftUI macros.
typealias ViewState<Value> = State<Value>

struct SettingsView: View {
    @ObservedObject var updates: UpdateController
    @ObservedObject var settings: AppSettings
    @ObservedObject var permissions: PermissionsMonitor
    @ObservedObject var recorder: ButtonRecorder

    @ViewState private var selection: SettingsPane? = .scrolling

    private var pane: SettingsPane { selection ?? .scrolling }

    var body: some View {
        NavigationSplitView {
            List(SettingsPane.allCases, selection: $selection) { pane in
                Label(pane.title, systemImage: pane.symbol)
                    .tag(pane)
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 150, ideal: 176, max: 220)
        } detail: {
            VStack(spacing: 0) {
                if let warning = permissions.warning, pane != .permissions {
                    HStack(spacing: 10) {
                        Label(warning, systemImage: "exclamationmark.triangle")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 8)
                        Button("Review Permissions") {
                            selection = .permissions
                        }
                    }
                    .padding(12)
                    Divider()
                }

                selectedPane
            }
            .navigationTitle(pane.title)
        }
        .onReceive(updates.showGeneral) { selection = .general }
        .onChange(of: selection) { _, newPane in
            if newPane != .buttons {
                recorder.cancel()
            }
        }
    }

    @ViewBuilder
    private var selectedPane: some View {
        switch pane {
        case .scrolling:
            ScrollingPane(settings: settings)
        case .buttons:
            ButtonsPane(settings: settings, recorder: recorder)
        case .general:
            GeneralPane(settings: settings, updates: updates)
        case .permissions:
            PermissionsPane(permissions: permissions)
        case .about:
            AboutPane()
        }
    }
}
