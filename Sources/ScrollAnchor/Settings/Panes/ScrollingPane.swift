import Preferences
import SwiftUI

struct ScrollingPane: View {
    @ObservedObject var settings: AppSettings

    private var isHoldToStart: Bool { settings.scrollMode == .holdToStart }

    var body: some View {
        SettingsForm {
            Section("Autoscroll") {
                Picker(selection: $settings.scrollMode) {
                    ForEach(ScrollMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                } label: {
                    Text("Middle button")
                    Text(settings.scrollMode.explanation)
                }

                if isHoldToStart {
                    LabeledContent {
                        HStack(spacing: 10) {
                            Slider(value: holdDelayMs, in: delayRange, step: delayStep)
                            Text("\(settings.holdToStartDelayMs) ms")
                                .font(.callout.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 54, alignment: .trailing)
                        }
                        .frame(maxWidth: 300)
                    } label: {
                        Text("Hold duration")
                        Text("How long to hold the middle button before scrolling latches.")
                    }
                }

                LabeledContent {
                    HStack(spacing: 10) {
                        Slider(value: scrollSpeed, in: speedRange, step: speedStep)
                        Text("\(settings.scrollSpeedPercent)%")
                            .font(.callout.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 54, alignment: .trailing)
                    }
                    .frame(maxWidth: 300)
                } label: {
                    Text("Speed")
                    Text("How fast a given distance from the anchor scrolls.")
                }
            }

            Section("Direction") {
                Toggle(isOn: $settings.reverseScrollDirectionVertical) {
                    Text("Reverse vertical")
                    Text("Drag down to scroll up instead of down.")
                }

                Toggle(isOn: $settings.reverseScrollDirectionHorizontal) {
                    Text("Reverse horizontal")
                    Text("Drag right to scroll left instead of right.")
                }
            }

            Section("Indicator") {
                Picker(selection: $settings.indicatorPlacement) {
                    ForEach(IndicatorPlacement.allCases) { placement in
                        Text(placement.title).tag(placement)
                    }
                } label: {
                    Text("Show indicator")
                    Text(settings.indicatorPlacement.explanation)
                }

                if settings.indicatorPlacement != .hidden {
                    Picker("Icon", selection: $settings.indicatorStyle) {
                        ForEach(IndicatorStyle.allCases) { style in
                            Text(style.title).tag(style)
                        }
                    }

                    Picker("Color", selection: $settings.darkMode) {
                        Text("Light").tag(false)
                        Text("Dark").tag(true)
                    }

                    Picker("Size", selection: $settings.markerSize) {
                        ForEach(AppSettings.markerSizes, id: \.self) { size in
                            Text("\(size) px").tag(size)
                        }
                    }

                    ScrollIndicatorPreview(
                        style: settings.indicatorStyle,
                        darkMode: settings.darkMode,
                        size: settings.markerSize
                    )
                }
            }
        }
    }

    private var delayRange: ClosedRange<Double> {
        Double(AppSettings.holdToStartDelayRange.lowerBound)...Double(AppSettings.holdToStartDelayRange.upperBound)
    }

    private var delayStep: Double {
        Double(AppSettings.holdToStartDelayStep)
    }

    private var holdDelayMs: Binding<Double> {
        Binding(
            get: { Double(settings.holdToStartDelayMs) },
            set: { settings.holdToStartDelayMs = Int($0.rounded()) }
        )
    }

    private var speedRange: ClosedRange<Double> {
        Double(AppSettings.scrollSpeedRange.lowerBound)...Double(AppSettings.scrollSpeedRange.upperBound)
    }

    private var speedStep: Double {
        Double(AppSettings.scrollSpeedStep)
    }

    private var scrollSpeed: Binding<Double> {
        Binding(
            get: { Double(settings.scrollSpeedPercent) },
            set: { settings.scrollSpeedPercent = Int($0.rounded()) }
        )
    }
}

extension ScrollMode {
    var title: String {
        switch self {
        case .clickToToggle: "Vertical gesture"
        case .holdToScroll: "Hold to scroll"
        case .holdToStart: "Hold to start"
        }
    }

    var explanation: String {
        switch self {
        case .clickToToggle: "Hold the middle button and move up or down. Release to keep scrolling. Click any main mouse button to stop."
        case .holdToScroll: "Scroll while the middle button is held, and stop when you release it."
        case .holdToStart: "Hold briefly to latch scrolling, then click any button to stop."
        }
    }
}

extension IndicatorStyle {
    var title: String {
        switch self {
        case .classic: "Four arrows"
        case .vertical: "Vertical arrows"
        case .crosshair: "Crosshair"
        case .dot: "Dot"
        }
    }
}

extension IndicatorPlacement {
    var title: String {
        switch self {
        case .anchor: "At the start point"
        case .pointer: "Replace the pointer"
        case .hidden: "Hidden"
        }
    }

    var explanation: String {
        switch self {
        case .anchor: "Keep a marker where scrolling started."
        case .pointer: "Show the icon on the moving pointer while autoscrolling."
        case .hidden: "Keep the regular pointer with no extra marker."
        }
    }
}
