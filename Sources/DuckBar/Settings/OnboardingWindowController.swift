import AppKit
import DuckKit
import SwiftUI

/// First-launch chooser allowing the user to pick Primary (Shuba Duck), Secondary (Yellow Duckling), or Ternary (3D White Duck).
@MainActor
final class OnboardingWindowController: NSWindowController, NSWindowDelegate {
    private let prefs: Preferences
    private let onComplete: () -> Void
    private var completed = false

    init(prefs: Preferences, onComplete: @escaping () -> Void) {
        self.prefs = prefs
        self.onComplete = onComplete

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 720, height: 530),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Welcome to DuckBar"
        window.isReleasedWhenClosed = false
        super.init(window: window)

        let view = OnboardingView(prefs: prefs) { [weak self] in
            self?.finishOnboarding()
        }
        let host = NSHostingController(rootView: view)
        host.sizingOptions = [.preferredContentSize]
        window.contentViewController = host
        window.delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func present() {
        guard let window else { return }
        window.center()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        completeOnce()
    }

    private func finishOnboarding() {
        completeOnce()
        window?.close()
    }

    private func completeOnce() {
        guard !completed else { return }
        completed = true
        prefs.hasCompletedOnboarding = true
        onComplete()
    }
}

private struct OnboardingView: View {
    @ObservedObject var prefs: Preferences
    let onStart: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            VStack(spacing: 6) {
                Text("Choose Your Desktop Duck")
                    .font(.title2.bold())
                Text("Pick who gets to wander around your Mac. You can throw it, poke it, or switch ducks anytime in Settings.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 4)

            HStack(spacing: 12) {
                ForEach(DuckStyle.allCases) { style in
                    DuckStyleCard(
                        style: style,
                        isSelected: prefs.duckStyle == style
                    ) {
                        prefs.duckStyle = style
                    }
                }
            }

            VStack(spacing: 10) {
                HStack {
                    Text("Walking area")
                        .font(.callout.weight(.medium))
                    Spacer()
                    Picker("Walking area", selection: $prefs.positioning) {
                        ForEach(ScreenPositioning.allCases) { mode in
                            Text(mode.shortTitle).tag(mode)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 300)
                }

                HStack {
                    Text("Duck size")
                        .font(.callout.weight(.medium))
                    Spacer()
                    Picker("Duck size", selection: Binding(
                        get: { prefs.sizePreset ?? .regular },
                        set: { prefs.duckSize = $0.rawValue }
                    )) {
                        ForEach(DuckSizePreset.allCases) { preset in
                            Text(preset.title).tag(preset)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 340)
                }

                Toggle("Play cute quack sounds when clicked or thrown", isOn: $prefs.soundEnabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .font(.callout)

                Toggle("Stay in place (don't roam around screen)", isOn: $prefs.stayInPlace)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .font(.callout)

                Toggle("Keep duck awake (don't fall asleep)", isOn: $prefs.stayAwake)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .font(.callout)
            }
            .padding(12)
            .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            Text("Tip: Drag & flick to throw your duck across the screen. Right-click it for more antics.")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack {
                Spacer()
                Button("Bring Out My Duck!") {
                    onStart()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 720)
    }
}

private struct DuckStyleCard: View {
    let style: DuckStyle
    let isSelected: Bool
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            VStack(spacing: 10) {
                HStack {
                    Text(style.badgeText.uppercased())
                        .font(.caption2.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            style == .shubaGif ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.16),
                            in: Capsule()
                        )
                        .foregroundStyle(style == .shubaGif ? Color.accentColor : .secondary)
                    Spacer()
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isSelected ? Color.accentColor : .secondary.opacity(0.5))
                }

                DuckPreview(style: style, size: 84, speed: 1.0, personality: .energetic)
                    .frame(height: 112)
                    .frame(maxWidth: .infinity)

                VStack(spacing: 4) {
                    Text(style.displayName)
                        .font(.headline)
                    Text(style.tagline)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.08) : Color.primary.opacity(0.03))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(isSelected ? Color.accentColor : Color.primary.opacity(0.12), lineWidth: isSelected ? 2 : 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}
