import AppKit
import SwiftUI

struct AboutPane: View {
    var body: some View {
        SettingsForm {
            Section {
                hero
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }

            Section {
                Text("Based on WinMice by Anibal Ribeiro and VectorScroll by sowyu.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var hero: some View {
        VStack(spacing: 8) {
            AppIconView()
                .frame(width: 48, height: 48)

            VStack(spacing: 2) {
                Text(AppInfo.name)
                    .font(.system(size: 16, weight: .semibold))
                Text(AppInfo.tagline)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if !AppInfo.versionDescription.isEmpty {
                    Text("Version \(AppInfo.versionDescription)")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }

            Text(AppInfo.summary)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 320)
        }
    }
}
