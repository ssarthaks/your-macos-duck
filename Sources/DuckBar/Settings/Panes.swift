import DuckKit
import SwiftUI

private let paneWidth: CGFloat = 480

struct BehaviorPane: View {
    @EnvironmentObject private var prefs: Preferences

    var body: some View {
        Form {
            Section {
                ForEach(DuckPersonality.allCases) { personality in
                    PersonalityRow(personality: personality, isSelected: prefs.personality == personality) {
                        prefs.personality = personality
                    }
                }
                if prefs.personality == .shy, !prefs.cursorReactions {
                    Label("Turn on “React to the cursor” so your shy duck can notice you.", systemImage: "info.circle")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Personality")
            }

            Section("Daily life") {
                Toggle("Let the duck do its own thing", isOn: $prefs.autonomousBehavior)
                Toggle("Stay in place (don't roam around screen)", isOn: $prefs.stayInPlace)
                Toggle("Keep duck awake (don't fall asleep)", isOn: $prefs.stayAwake)
                LabeledSlider(title: "Activity", value: $prefs.activityFrequency, range: 0.3...2.0, low: "Calm", high: "Lively")
                    .disabled(!prefs.autonomousBehavior)
                LabeledSlider(title: "Walking", value: $prefs.walkingFrequency, range: 0...2, low: "Rarely", high: "Often")
                    .disabled(!prefs.autonomousBehavior || prefs.stayInPlace)
            }

            Section("Interaction") {
                Toggle("Respond to clicks, throwing, and dragging", isOn: $prefs.mouseInteraction)
                Toggle("React to the cursor", isOn: $prefs.cursorReactions)
            }
        }
        .formStyle(.grouped)
        .frame(width: paneWidth)
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct PersonalityRow: View {
    let personality: DuckPersonality
    let isSelected: Bool
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            HStack(spacing: 12) {
                Image(systemName: personality.symbolName)
                    .font(.title3)
                    .frame(width: 26)
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(personality.displayName)
                    Text(personality.summary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Color.accentColor)
                        .fontWeight(.semibold)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

struct AppearancePane: View {
    @EnvironmentObject private var prefs: Preferences

    var body: some View {
        Form {
            Section {
                DuckPreview(style: prefs.duckStyle, size: prefs.duckSize, speed: prefs.animationSpeed, personality: prefs.personality)
                    .frame(height: 150)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel("Preview of your duck")
            }
            Section("Duck Style") {
                ForEach(DuckStyle.allCases) { style in
                    DuckStyleRow(style: style, isSelected: prefs.duckStyle == style) {
                        prefs.duckStyle = style
                    }
                }
            }
            Section("Size & Motion") {
                LabeledContent("Quick size") {
                    Picker("Quick size", selection: Binding<DuckSizePreset?>(
                        get: { prefs.sizePreset },
                        set: { if let preset = $0 { prefs.duckSize = preset.rawValue } }
                    )) {
                        ForEach(DuckSizePreset.allCases) { preset in
                            Text(preset.title).tag(DuckSizePreset?.some(preset))
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 290)
                }
                LabeledSlider(title: "Size", value: $prefs.duckSize, range: Preferences.sizeRange, low: "Small", high: "Large")
                LabeledSlider(title: "Animation speed", value: $prefs.animationSpeed, range: Preferences.speedRange, low: "Relaxed", high: "Brisk")
            }
            Section("Placement") {
                Picker("Screen area", selection: $prefs.positioning) {
                    ForEach(ScreenPositioning.allCases) { Text($0.title).tag($0) }
                }
                Picker("Displays", selection: $prefs.display) {
                    ForEach(DisplayPreference.allCases) { Text($0.title).tag($0) }
                }
                Toggle("Keep the duck above other windows", isOn: $prefs.alwaysOnTop)
            }
        }
        .formStyle(.grouped)
        .frame(width: paneWidth)
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct DuckStyleRow: View {
    let style: DuckStyle
    let isSelected: Bool
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(style.displayName)
                        Text(style.badgeText)
                            .font(.caption2.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(
                                style == .shubaGif ? Color.accentColor.opacity(0.16) : Color.secondary.opacity(0.14),
                                in: Capsule()
                            )
                            .foregroundStyle(style == .shubaGif ? Color.accentColor : .secondary)
                    }
                    Text(style.tagline)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Color.accentColor)
                        .fontWeight(.semibold)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

struct SoundPane: View {
    @EnvironmentObject private var prefs: Preferences
    let sound: SoundPlayer

    var body: some View {
        Form {
            Section {
                Toggle("Play sound effects", isOn: $prefs.soundEnabled)
                HStack {
                    Image(systemName: "speaker.fill").foregroundStyle(.secondary).accessibilityHidden(true)
                    Slider(value: $prefs.volume, in: 0...1) { Text("Volume") }
                        .labelsHidden()
                        .accessibilityLabel("Volume")
                    Image(systemName: "speaker.wave.3.fill").foregroundStyle(.secondary).accessibilityHidden(true)
                }
                .disabled(!prefs.soundEnabled)
                HStack {
                    Spacer()
                    Button("Play a Quack") {
                        sound.volume = prefs.volume
                        sound.play(pitch: 1, force: true)
                    }
                }
            } footer: {
                Text("The duck quacks softly when clicked, thrown, bouncing off edges, or dancing.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: paneWidth)
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct GeneralPane: View {
    @EnvironmentObject private var prefs: Preferences
    @ObservedObject var launchAtLogin: LaunchAtLogin
    let resetPosition: () -> Void
    let showWelcome: () -> Void

    var body: some View {
        Form {
            Section {
                Toggle("Launch at login", isOn: Binding(
                    get: { launchAtLogin.isEnabled },
                    set: { launchAtLogin.setEnabled($0) }
                ))
                if let message = launchAtLogin.message {
                    Text(message).font(.caption).foregroundStyle(.secondary)
                }
                Toggle("Hide during full-screen apps and presentations", isOn: $prefs.hideInFullScreen)
                Toggle("Pause when the Mac is asleep, locked or idle", isOn: $prefs.pauseWhenInactive)
            }
            Section {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Duck position")
                        Text("Lost your duck? Bring it back onto the main display.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Reset Position", action: resetPosition)
                }
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Duck chooser")
                        Text("Open the side-by-side welcome picker again.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Choose Duck…", action: showWelcome)
                }
            }
            Section {
                VStack(spacing: 4) {
                    Text("DuckBar \(Self.version)")
                        .font(.headline)
                    Text("DuckBar is not supposed to help you work.\nIt’s supposed to make working a little more enjoyable.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
            }
        }
        .formStyle(.grouped)
        .frame(width: paneWidth)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { launchAtLogin.refresh() }
    }

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
    }
}

struct LabeledSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let low: String
    let high: String

    var body: some View {
        LabeledContent(title) {
            Slider(value: $value, in: range) {
                Text(title)
            } minimumValueLabel: {
                Text(low).font(.caption).foregroundStyle(.secondary)
            } maximumValueLabel: {
                Text(high).font(.caption).foregroundStyle(.secondary)
            }
            .labelsHidden()
            .frame(width: 240)
            .accessibilityLabel(title)
        }
    }
}
