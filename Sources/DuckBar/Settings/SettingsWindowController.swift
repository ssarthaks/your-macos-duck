import AppKit
import SwiftUI

/// Native toolbar-style preferences window hosting SwiftUI panes.
@MainActor
final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    init(prefs: Preferences, launchAtLogin: LaunchAtLogin, sound: SoundPlayer,
         resetPosition: @escaping () -> Void, showWelcome: @escaping () -> Void) {
        let tabs = NSTabViewController()
        tabs.tabStyle = .toolbar
        tabs.transitionOptions = [.allowUserInteraction]

        func pane<Content: View>(_ title: String, _ symbol: String, _ content: Content) -> NSTabViewItem {
            let host = NSHostingController(rootView: content.environmentObject(prefs))
            host.sizingOptions = [.preferredContentSize]
            let item = NSTabViewItem(viewController: host)
            item.label = title
            item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)
            return item
        }

        tabs.addTabViewItem(pane("Behavior", "bird", BehaviorPane()))
        tabs.addTabViewItem(pane("Appearance", "paintpalette", AppearancePane()))
        tabs.addTabViewItem(pane("Sound", "speaker.wave.2", SoundPane(sound: sound)))
        tabs.addTabViewItem(pane("General", "gearshape", GeneralPane(
            launchAtLogin: launchAtLogin,
            resetPosition: resetPosition,
            showWelcome: showWelcome
        )))

        let window = NSWindow(contentViewController: tabs)
        window.styleMask = [.titled, .closable]
        window.title = "DuckBar Settings"
        window.isReleasedWhenClosed = false
        window.toolbarStyle = .preference
        super.init(window: window)
        window.delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func present() {
        guard let window else { return }
        if !window.isVisible { window.center() }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
}
