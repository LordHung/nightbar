import Foundation
import Combine

/// Thin Swift wrapper around the private CBBlueLightClient.
/// All UI-facing changes should go through this object.
final class NightShift: ObservableObject {
    enum Mode: Int {
        case off = 0
        case sunsetToSunrise = 1
        case custom = 2
    }

    @Published private(set) var isEnabled: Bool = false
    @Published private(set) var strength: Float = 0.0
    @Published private(set) var mode: Mode = .off
    @Published private(set) var schedule: Schedule = .init(from: .init(hour: 22, minute: 0),
                                                           to: .init(hour: 7, minute: 0))
    @Published private(set) var supportsNightShift: Bool = false

    struct ClockTime: Equatable {
        var hour: Int
        var minute: Int
    }

    struct Schedule: Equatable {
        var from: ClockTime
        var to: ClockTime
    }

    private let client = CBBlueLightClient()

    init() {
        supportsNightShift = CBBlueLightClient.supportsBlueLightReduction()
        refresh()

        client.setStatusNotificationBlock { [weak self] in
            DispatchQueue.main.async { self?.refresh() }
        }
    }

    // MARK: - Mutators

    func setEnabled(_ enabled: Bool) {
        client.setEnabled(enabled)
        refresh()
    }

    /// `commit: false` previews without persisting (live slider drag).
    /// `commit: true` saves the value as the new baseline.
    func setStrength(_ value: Float, commit: Bool) {
        let clamped = max(0, min(1, value))
        client.setStrength(clamped, commit: commit)
        if commit { refresh() }
    }

    func setMode(_ mode: Mode) {
        client.setMode(Int32(mode.rawValue))
        refresh()
    }

    func setSchedule(_ schedule: Schedule) {
        var native = CBBlueLightSchedule(
            fromTime: CBBlueLightTime(hour: Int32(schedule.from.hour), minute: Int32(schedule.from.minute)),
            toTime: CBBlueLightTime(hour: Int32(schedule.to.hour), minute: Int32(schedule.to.minute))
        )
        client.setSchedule(&native)
        refresh()
    }

    // MARK: - Read

    func refresh() {
        var status = CBBlueLightStatus(
            active: false,
            enabled: false,
            sunSchedulePermitted: false,
            mode: 0,
            schedule: CBBlueLightSchedule(
                fromTime: CBBlueLightTime(hour: 0, minute: 0),
                toTime: CBBlueLightTime(hour: 0, minute: 0)
            ),
            disableFlags: 0,
            available: false
        )
        client.getBlueLightStatus(&status)

        var s: Float = 0
        client.getStrength(&s)

        isEnabled = status.enabled
        strength = s
        mode = Mode(rawValue: Int(status.mode)) ?? .off
        schedule = Schedule(
            from: ClockTime(hour: Int(status.schedule.fromTime.hour),
                            minute: Int(status.schedule.fromTime.minute)),
            to: ClockTime(hour: Int(status.schedule.toTime.hour),
                          minute: Int(status.schedule.toTime.minute))
        )
    }
}
