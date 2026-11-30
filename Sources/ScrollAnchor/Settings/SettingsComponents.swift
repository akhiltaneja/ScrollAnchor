import AppKit
import Preferences
import SwiftUI

/// The native grouped settings form used by each pane.
struct SettingsForm<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        Form {
            content
        }
        .formStyle(.grouped)
    }
}

/// The app icon, with a placeholder for unbundled debug runs that have no icon.
struct AppIconView: View {
    var body: some View {
        if let icon = NSApp.applicationIconImage {
            Image(nsImage: icon)
                .resizable()
                .aspectRatio(contentMode: .fit)
        } else {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(.quaternary)
                .overlay {
                    Image(systemName: "computermouse.fill")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
        }
    }
}

/// Live preview of the autoscroll marker at its real pixel size over a mock document.
struct ScrollIndicatorPreview: View {
    let style: IndicatorStyle
    let darkMode: Bool
    let size: Int

    private static let lineWidths: [CGFloat] = [160, 128, 176, 104]

    var body: some View {
        ZStack {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(Self.lineWidths.enumerated()), id: \.offset) { _, width in
                    Capsule()
                        .fill(.quaternary)
                        .frame(width: width, height: 4)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)

            IndicatorRepresentable(style: style, darkMode: darkMode)
                .frame(width: CGFloat(size), height: CGFloat(size))
        }
        .frame(height: 72)
        .background(.background, in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(.quaternary)
        }
        .accessibilityLabel("Preview of the \(size) point \(darkMode ? "dark" : "light") \(style.title) indicator")
    }
}

private struct IndicatorRepresentable: NSViewRepresentable {
    let style: IndicatorStyle
    let darkMode: Bool

    func makeNSView(context: Context) -> ScrollIndicatorView {
        let view = ScrollIndicatorView()
        view.style = style
        view.isDarkMode = darkMode
        return view
    }

    func updateNSView(_ view: ScrollIndicatorView, context: Context) {
        view.style = style
        view.isDarkMode = darkMode
        view.needsDisplay = true
    }
}
