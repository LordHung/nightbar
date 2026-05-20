import AppKit
import SwiftUI
import Combine

final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var rightClickMenu: NSMenu!
    private var eventMonitor: Any?
    private var cancellables = Set<AnyCancellable>()

    private let appState = AppState()
    private let nightShift = NightShift()
    private let powerAssertion = PowerAssertion()
    private let dimness = Dimness()
    private let hotKey = HotKey()
    private let timedToggle = TimedToggle()

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupStatusItem()
        setupPopover()
        setupRightClickMenu()
        setupEventMonitor()

        applyDimness(appState.dimnessAlpha)
        applyHotKey(enabled: appState.hotkeyEnabled)
        syncLoginItem()

        // React to settings changes
        appState.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] in
                guard let self else { return }
                // objectWillChange fires before the new value lands; defer one tick
                DispatchQueue.main.async { self.applySettings() }
            }
            .store(in: &cancellables)

        // React to Night Shift state changes (system events, our own writes)
        nightShift.$isEnabled
            .receive(on: RunLoop.main)
            .sink { [weak self] enabled in
                self?.updateStatusItemIcon(enabled: enabled)
                self?.updatePowerAssertion(enabled: enabled)
            }
            .store(in: &cancellables)

        // Re-attach overlays when screen layout changes
        NotificationCenter.default
            .publisher(for: NSApplication.didChangeScreenParametersNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.dimness.refreshScreens() }
            .store(in: &cancellables)

        updateStatusItemIcon(enabled: nightShift.isEnabled)
        updatePowerAssertion(enabled: nightShift.isEnabled)
    }

    // MARK: - Status item

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "moon", accessibilityDescription: "nightbar")
            button.image?.isTemplate = true
            button.target = self
            button.action = #selector(statusItemClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
    }

    private func updateStatusItemIcon(enabled: Bool) {
        guard let button = statusItem.button else { return }
        let name = enabled ? "moon.fill" : "moon"
        button.image = NSImage(systemSymbolName: name, accessibilityDescription: "nightbar")
        button.image?.isTemplate = true
    }

    // MARK: - Popover

    private func setupPopover() {
        popover = NSPopover()
        popover.contentSize = NSSize(width: 320, height: 520)
        popover.behavior = .transient
        popover.appearance = NSAppearance(named: .aqua)  // light theme
        popover.delegate = self

        let root = PopoverContentView(
            nightShift: nightShift,
            timedToggle: timedToggle,
            onPickPreset: { [weak self] preset in self?.applyTimedPreset(preset) },
            onCancelTimed: { [weak self] in self?.timedToggle.cancel() }
        )
        .environmentObject(appState)

        let controller = NSHostingController(rootView: root)
        controller.sizingOptions = [.preferredContentSize]
        popover.contentViewController = controller
    }

    private func setupRightClickMenu() {
        rightClickMenu = NSMenu()
        let about = NSMenuItem(title: "About nightbar", action: #selector(showAbout), keyEquivalent: "")
        about.target = self
        rightClickMenu.addItem(about)
        rightClickMenu.addItem(.separator())
        let quit = NSMenuItem(title: "Quit nightbar", action: #selector(quitApp), keyEquivalent: "q")
        quit.target = self
        rightClickMenu.addItem(quit)
    }

    private func setupEventMonitor() {
        eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            if let popover = self?.popover, popover.isShown {
                popover.performClose(nil)
            }
        }
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else { return }
        if event.type == .rightMouseUp {
            popover.performClose(nil)
            statusItem.menu = rightClickMenu
            statusItem.button?.performClick(nil)
            DispatchQueue.main.async { self.statusItem.menu = nil }
        } else {
            togglePopover()
        }
    }

    private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            nightShift.refresh()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
    }

    private func clearFocusRing() {
        guard let window = popover.contentViewController?.view.window else { return }
        window.makeFirstResponder(nil)
        func disable(_ view: NSView) {
            view.focusRingType = .none
            view.subviews.forEach { disable($0) }
        }
        if let root = window.contentView { disable(root) }
    }

    func popoverDidShow(_ notification: Notification) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            self?.clearFocusRing()
        }
    }

    // MARK: - Settings + side effects

    private func applySettings() {
        applyDimness(appState.dimnessAlpha)
        applyHotKey(enabled: appState.hotkeyEnabled)
        syncLoginItem()
        updatePowerAssertion(enabled: nightShift.isEnabled)
    }

    private func applyDimness(_ alpha: Double) {
        dimness.setAlpha(CGFloat(alpha))
    }

    private func applyHotKey(enabled: Bool) {
        if enabled {
            hotKey.register(.optionCommandN) { [weak self] in
                guard let self else { return }
                self.nightShift.setEnabled(!self.nightShift.isEnabled)
            }
        } else {
            hotKey.unregister()
        }
    }

    private func syncLoginItem() {
        if appState.launchAtLogin != LoginItem.isEnabled {
            LoginItem.setEnabled(appState.launchAtLogin)
        }
    }

    private func updatePowerAssertion(enabled: Bool) {
        if enabled && appState.preventDisplaySleep {
            powerAssertion.activate()
        } else {
            powerAssertion.release()
        }
    }

    // MARK: - Timed toggle

    private func applyTimedPreset(_ preset: TimedToggle.Preset) {
        nightShift.setEnabled(true)
        timedToggle.schedule(preset) { [weak self] in
            self?.nightShift.setEnabled(false)
        }
    }

    // MARK: - Menu actions

    @objc private func showAbout() {
        let alert = NSAlert()
        alert.messageText = "nightbar v1.0.0"
        alert.informativeText = "Menu bar control for macOS Night Shift.\nBy Lord Hung."
        alert.alertStyle = .informational
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    @objc private func quitApp() {
        NSApplication.shared.terminate(nil)
    }
}
