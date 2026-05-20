import AppKit

/// Renders a translucent black overlay on every screen for "darker than dark" dimming.
/// Alpha 0 = no extra dimming. Alpha 0.7 ≈ very dim.
final class Dimness {
    private var windows: [NSWindow] = []
    private(set) var alpha: CGFloat = 0

    func setAlpha(_ value: CGFloat) {
        alpha = max(0, min(0.85, value))
        if alpha <= 0.001 {
            tearDown()
        } else {
            ensureWindows()
            applyAlpha()
        }
    }

    func refreshScreens() {
        guard alpha > 0 else { return }
        tearDown()
        ensureWindows()
        applyAlpha()
    }

    private func ensureWindows() {
        if !windows.isEmpty && windows.count == NSScreen.screens.count { return }
        tearDown()
        for screen in NSScreen.screens {
            let w = OverlayWindow(
                contentRect: screen.frame,
                styleMask: .borderless,
                backing: .buffered,
                defer: false,
                screen: screen
            )
            w.isOpaque = false
            w.backgroundColor = .black
            w.level = .screenSaver
            w.ignoresMouseEvents = true
            w.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
            w.hasShadow = false
            w.alphaValue = 0
            w.orderFrontRegardless()
            windows.append(w)
        }
    }

    private func applyAlpha() {
        for w in windows { w.alphaValue = alpha }
    }

    private func tearDown() {
        for w in windows { w.orderOut(nil) }
        windows.removeAll()
    }

    deinit { tearDown() }
}

/// Subclass so we never accept key/main status and never appear in window menus.
private final class OverlayWindow: NSWindow {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}
