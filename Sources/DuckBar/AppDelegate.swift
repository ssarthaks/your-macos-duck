import AppKit
import Combine
import DuckKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let prefs = Preferences()
    private let sound = SoundPlayer()
    private let launchAtLogin = LaunchAtLogin()
    private let observer = SystemObserver()
    private var stage: DuckStage!
    private var statusBar: StatusBarController!
    private var settings: SettingsWindowController?
    private var onboarding: OnboardingWindowController?
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        stage = DuckStage(prefs: prefs)
        stage.onDuckEvent = { [weak self] event in self?.sound.handle(event) }
        stage.onOpenSettings = { [weak self] in self?.showSettings() }

        prefs.$soundEnabled.sink { [weak self] in self?.sound.isEnabled = $0 }.store(in: &cancellables)
        prefs.$volume.sink { [weak self] in self?.sound.volume = $0 }.store(in: &cancellables)
        prefs.$pauseWhenInactive.dropFirst().receive(on: RunLoop.main).sink { [weak self] _ in self?.applyInactivity() }.store(in: &cancellables)
        prefs.$hideInFullScreen.dropFirst().receive(on: RunLoop.main).sink { [weak self] _ in self?.checkFullScreen() }.store(in: &cancellables)

        statusBar = StatusBarController(stage: stage, prefs: prefs) { [weak self] in self?.showSettings() }

        observer.onInactiveChanged = { [weak self] _ in self?.applyInactivity() }
        observer.onEnvironmentChanged = { [weak self] in self?.checkFullScreen() }
        observer.onScreensChanged = { [weak self] in self?.stage.screensChanged() }
        observer.start()

        if !prefs.hasCompletedOnboarding {
            showOnboarding(initialLaunch: true)
        } else {
            stage.show()
            checkFullScreen()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        stage?.savePosition()
    }

    /// Launching DuckBar again (e.g. from Finder or Spotlight) opens its settings or onboarding.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !prefs.hasCompletedOnboarding {
            showOnboarding(initialLaunch: true)
        } else {
            showSettings()
        }
        return true
    }

    private func applyInactivity() {
        stage.setSystemInactive(prefs.pauseWhenInactive && observer.isInactive)
    }

    private func checkFullScreen() {
        guard prefs.hideInFullScreen, let screen = stage.screen else {
            stage.setFullScreenHidden(false)
            return
        }
        stage.setFullScreenHidden(FullScreenDetector.isFullScreenActive(on: screen))
    }

    private func showOnboarding(initialLaunch: Bool) {
        onboarding = OnboardingWindowController(prefs: prefs) { [weak self] in
            guard let self else { return }
            self.onboarding = nil
            self.stage.show()
            self.checkFullScreen()
            if initialLaunch {
                self.stage.perform(.react)
                self.stage.perform(.wander)
            }
        }
        onboarding?.present()
    }

    private func showSettings() {
        if settings == nil {
            settings = SettingsWindowController(
                prefs: prefs,
                launchAtLogin: launchAtLogin,
                sound: sound,
                resetPosition: { [weak self] in self?.stage.resetPosition() },
                showWelcome: { [weak self] in
                    self?.settings?.close()
                    self?.showOnboarding(initialLaunch: false)
                }
            )
        }
        settings?.present()
    }
}
