import Foundation
import Combine

/// Schedules a one-shot off-event for "enable for X" actions.
/// Cancels any prior timer when a new one is set.
final class TimedToggle: ObservableObject {
    enum Preset {
        case oneHour
        case untilSunrise(toTime: NightShift.ClockTime)
    }

    @Published private(set) var expiresAt: Date?

    private var timer: Timer?
    private var onExpire: (() -> Void)?

    func schedule(_ preset: Preset, onExpire: @escaping () -> Void) {
        cancel()
        let fireDate = Self.fireDate(for: preset)
        self.onExpire = onExpire
        self.expiresAt = fireDate

        let t = Timer(fire: fireDate, interval: 0, repeats: false) { [weak self] _ in
            self?.fire()
        }
        RunLoop.main.add(t, forMode: .common)
        self.timer = t
    }

    func cancel() {
        timer?.invalidate()
        timer = nil
        onExpire = nil
        expiresAt = nil
    }

    private func fire() {
        let cb = onExpire
        cancel()
        cb?()
    }

    var isActive: Bool { expiresAt != nil }

    var remainingDescription: String? {
        guard let expiresAt else { return nil }
        let now = Date()
        guard expiresAt > now else { return nil }
        let secs = Int(expiresAt.timeIntervalSince(now))
        let h = secs / 3600
        let m = (secs % 3600) / 60
        if h > 0 { return "\(h)h \(m)m" }
        return "\(m)m"
    }

    private static func fireDate(for preset: Preset) -> Date {
        let now = Date()
        switch preset {
        case .oneHour:
            return now.addingTimeInterval(3600)
        case .untilSunrise(let toTime):
            let cal = Calendar.current
            var comps = cal.dateComponents([.year, .month, .day], from: now)
            comps.hour = toTime.hour
            comps.minute = toTime.minute
            comps.second = 0
            var target = cal.date(from: comps) ?? now.addingTimeInterval(3600)
            if target <= now {
                target = cal.date(byAdding: .day, value: 1, to: target) ?? target
            }
            return target
        }
    }
}
