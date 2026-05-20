import Foundation
import SwiftUI
import Combine

/// User-facing app preferences. Persisted via @AppStorage / UserDefaults.
/// Most Night Shift state (enabled, strength, mode, schedule) lives on the
/// NightShift service because it reflects system state, not local preference.
final class AppState: ObservableObject {
    // Persisted
    @AppStorage("preventDisplaySleep") var preventDisplaySleep: Bool = false
    @AppStorage("launchAtLogin") var launchAtLogin: Bool = false
    @AppStorage("hotkeyEnabled") var hotkeyEnabled: Bool = true
    @AppStorage("dimnessAlpha") var dimnessAlpha: Double = 0.0
}
