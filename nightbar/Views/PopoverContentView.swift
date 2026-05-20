import SwiftUI

private enum Theme {
    static let bg            = Color(red: 0.97, green: 0.97, blue: 0.98)
    static let card          = Color.white
    static let cardBorder    = Color.black.opacity(0.05)
    static let accent        = Color(red: 0.95, green: 0.55, blue: 0.20)   // warm orange
    static let accentDim     = Color(red: 0.95, green: 0.55, blue: 0.20).opacity(0.10)
    static let trackCool     = Color(red: 0.62, green: 0.80, blue: 1.00)
    static let trackWarm     = Color(red: 1.00, green: 0.74, blue: 0.42)
    static let textPrimary   = Color(red: 0.10, green: 0.11, blue: 0.13)
    static let textSecondary = Color(red: 0.40, green: 0.43, blue: 0.48)
    static let textTertiary  = Color(red: 0.60, green: 0.63, blue: 0.68)
}

struct PopoverContentView: View {
    @ObservedObject var nightShift: NightShift
    @ObservedObject var timedToggle: TimedToggle
    @EnvironmentObject var appState: AppState

    let onPickPreset: (TimedToggle.Preset) -> Void
    let onCancelTimed: () -> Void

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 10) {
                    HeroCard(
                        nightShift: nightShift,
                        statusText: statusText
                    )

                    if nightShift.supportsNightShift {
                        TemperatureCard(nightShift: nightShift)
                        ScheduleCard(nightShift: nightShift)
                        TimedCard(
                            nightShift: nightShift,
                            timedToggle: timedToggle,
                            onPickPreset: onPickPreset,
                            onCancelTimed: onCancelTimed
                        )
                        DimnessCard(value: $appState.dimnessAlpha)
                        SettingsCard()
                    } else {
                        UnsupportedCard()
                    }

                    FooterBar()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 12)
            }
        }
        .frame(width: 340)
        .frame(minHeight: 520, maxHeight: 620)
        .preferredColorScheme(.light)
    }

    private var statusText: String {
        if let remaining = timedToggle.remainingDescription {
            return "On · auto-off in \(remaining)"
        }
        if nightShift.isEnabled { return "On" }
        switch nightShift.mode {
        case .sunsetToSunrise: return "Off · scheduled sunset → sunrise"
        case .custom:
            let f = nightShift.schedule.from, t = nightShift.schedule.to
            return String(format: "Off · scheduled %02d:%02d → %02d:%02d", f.hour, f.minute, t.hour, t.minute)
        case .off: return "Off"
        }
    }
}

// MARK: - Card chrome

private struct Card<Content: View>: View {
    var padding: CGFloat = 14
    @ViewBuilder var content: () -> Content
    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card)
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Theme.cardBorder, lineWidth: 0.5)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .shadow(color: .black.opacity(0.04), radius: 4, y: 1)
    }
}

private struct SectionLabel: View {
    let text: String
    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .semibold))
            .tracking(0.8)
            .foregroundStyle(Theme.textTertiary)
    }
}

// MARK: - Hero card

private struct HeroCard: View {
    @ObservedObject var nightShift: NightShift
    let statusText: String

    var body: some View {
        Card(padding: 16) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(nightShift.isEnabled ? Theme.accentDim : Color.black.opacity(0.04))
                        .frame(width: 40, height: 40)
                    Image(systemName: nightShift.isEnabled ? "moon.fill" : "moon")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(nightShift.isEnabled ? Theme.accent : Theme.textSecondary)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Night Shift")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text(statusText)
                        .font(.system(size: 11.5))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                }

                Spacer()

                Toggle("", isOn: Binding(
                    get: { nightShift.isEnabled },
                    set: { nightShift.setEnabled($0) }
                ))
                .toggleStyle(.switch)
                .labelsHidden()
                .tint(Theme.accent)
                .scaleEffect(0.95)
            }
        }
    }
}

// MARK: - Temperature

private struct TemperatureCard: View {
    @ObservedObject var nightShift: NightShift

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    SectionLabel(text: "Color temperature")
                    Spacer()
                    Text("\(Int(nightShift.strength * 100))%")
                        .font(.system(size: 11, weight: .medium).monospacedDigit())
                        .foregroundStyle(Theme.textSecondary)
                }
                WarmthSlider(
                    value: nightShift.strength,
                    enabled: nightShift.isEnabled,
                    onChange: { nightShift.setStrength($0, commit: false) },
                    onCommit: { nightShift.setStrength($0, commit: true) }
                )
                HStack {
                    Image(systemName: "thermometer.snowflake")
                        .font(.system(size: 10))
                        .foregroundStyle(Theme.textTertiary)
                    Spacer()
                    Image(systemName: "thermometer.sun.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(Theme.textTertiary)
                }
                .padding(.horizontal, 2)
            }
        }
    }
}

private struct WarmthSlider: View {
    let value: Float
    let enabled: Bool
    let onChange: (Float) -> Void
    let onCommit: (Float) -> Void

    @State private var dragValue: Float?
    private let trackHeight: CGFloat = 8
    private let thumbSize: CGFloat = 18

    var body: some View {
        GeometryReader { geo in
            let displayed = dragValue ?? value
            let usableWidth = max(geo.size.width - thumbSize, 1)
            let xOffset = CGFloat(displayed) * usableWidth

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(LinearGradient(
                        colors: [Theme.trackCool, Theme.trackWarm],
                        startPoint: .leading, endPoint: .trailing
                    ))
                    .frame(height: trackHeight)
                    .opacity(enabled ? 1.0 : 0.4)

                Circle()
                    .fill(Color.white)
                    .frame(width: thumbSize, height: thumbSize)
                    .overlay(Circle().strokeBorder(Color.black.opacity(0.12), lineWidth: 0.5))
                    .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
                    .offset(x: xOffset)
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { drag in
                                guard enabled else { return }
                                let raw = (drag.location.x - thumbSize / 2) / usableWidth
                                let clamped = Float(min(max(0, raw), 1))
                                dragValue = clamped
                                onChange(clamped)
                            }
                            .onEnded { _ in
                                guard enabled else { return }
                                if let v = dragValue { onCommit(v) }
                                dragValue = nil
                            }
                    )
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        guard enabled else { return }
                        let raw = (drag.location.x - thumbSize / 2) / usableWidth
                        let clamped = Float(min(max(0, raw), 1))
                        dragValue = clamped
                        onChange(clamped)
                    }
                    .onEnded { _ in
                        guard enabled else { return }
                        if let v = dragValue { onCommit(v) }
                        dragValue = nil
                    }
            )
        }
        .frame(height: thumbSize)
        .opacity(enabled ? 1 : 0.55)
    }
}

// MARK: - Schedule

private struct ScheduleCard: View {
    @ObservedObject var nightShift: NightShift

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel(text: "Schedule")
                SegmentedPicker(
                    options: [
                        ("Off", .off),
                        ("Sunset → Sunrise", .sunsetToSunrise),
                        ("Custom", .custom),
                    ],
                    selection: nightShift.mode,
                    onSelect: { nightShift.setMode($0) }
                )
                if nightShift.mode == .custom {
                    HStack(spacing: 10) {
                        TimePill(label: "From", time: nightShift.schedule.from) { newTime in
                            var s = nightShift.schedule; s.from = newTime
                            nightShift.setSchedule(s)
                        }
                        TimePill(label: "To", time: nightShift.schedule.to) { newTime in
                            var s = nightShift.schedule; s.to = newTime
                            nightShift.setSchedule(s)
                        }
                    }
                }
            }
        }
    }
}

private struct SegmentedPicker: View {
    let options: [(String, NightShift.Mode)]
    let selection: NightShift.Mode
    let onSelect: (NightShift.Mode) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.offset) { _, opt in
                let isSelected = opt.1 == selection
                Button(action: { onSelect(opt.1) }) {
                    Text(opt.0)
                        .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? Color.white : Theme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 26)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(isSelected ? Theme.accent : Color.clear)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.black.opacity(0.04))
        )
    }
}

private struct TimePill: View {
    let label: String
    let time: NightShift.ClockTime
    let onChange: (NightShift.ClockTime) -> Void

    var body: some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.textTertiary)
            DatePicker(
                "",
                selection: Binding(
                    get: { dateFrom(time) },
                    set: { onChange(clockTime(from: $0)) }
                ),
                displayedComponents: .hourAndMinute
            )
            .labelsHidden()
            .datePickerStyle(.field)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.black.opacity(0.04))
        )
    }

    private func dateFrom(_ t: NightShift.ClockTime) -> Date {
        let cal = Calendar.current
        var c = cal.dateComponents([.year, .month, .day], from: Date())
        c.hour = t.hour; c.minute = t.minute
        return cal.date(from: c) ?? Date()
    }

    private func clockTime(from date: Date) -> NightShift.ClockTime {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        return .init(hour: c.hour ?? 0, minute: c.minute ?? 0)
    }
}

// MARK: - Timed

private struct TimedCard: View {
    @ObservedObject var nightShift: NightShift
    @ObservedObject var timedToggle: TimedToggle
    let onPickPreset: (TimedToggle.Preset) -> Void
    let onCancelTimed: () -> Void

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    SectionLabel(text: "Turn on for")
                    Spacer()
                    if let remaining = timedToggle.remainingDescription {
                        Button(action: onCancelTimed) {
                            Label("Cancel · \(remaining)", systemImage: "xmark.circle.fill")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(Theme.accent)
                        }
                        .buttonStyle(.plain)
                    }
                }
                HStack(spacing: 8) {
                    PresetTile(icon: "clock", label: "1 hour") {
                        onPickPreset(.oneHour)
                    }
                    PresetTile(icon: "sun.horizon", label: "Until sunrise") {
                        onPickPreset(.untilSunrise(toTime: nightShift.schedule.to))
                    }
                }
            }
        }
    }
}

private struct PresetTile: View {
    let icon: String
    let label: String
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.accent)
                Text(label)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.textPrimary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(hovered ? Theme.accentDim : Color.black.opacity(0.035))
            )
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
    }
}

// MARK: - Dimness

private struct DimnessCard: View {
    @Binding var value: Double

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    SectionLabel(text: "Dimness")
                    Spacer()
                    Text("\(Int(value / 0.85 * 100))%")
                        .font(.system(size: 11, weight: .medium).monospacedDigit())
                        .foregroundStyle(Theme.textSecondary)
                }
                GeometryReader { geo in
                    let usable = max(geo.size.width - 18, 1)
                    let progress = value / 0.85
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(LinearGradient(
                                colors: [Color.white, Color.black],
                                startPoint: .leading, endPoint: .trailing
                            ))
                            .frame(height: 8)
                            .overlay(Capsule().strokeBorder(Color.black.opacity(0.08), lineWidth: 0.5))
                        Circle()
                            .fill(Color.white)
                            .frame(width: 18, height: 18)
                            .overlay(Circle().strokeBorder(Color.black.opacity(0.12), lineWidth: 0.5))
                            .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
                            .offset(x: CGFloat(progress) * usable)
                    }
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { drag in
                                let raw = (drag.location.x - 9) / usable
                                let clamped = min(max(0.0, raw), 1.0)
                                value = clamped * 0.85
                            }
                    )
                }
                .frame(height: 18)
                Text("Darker-than-dark overlay across all screens.")
                    .font(.system(size: 10.5))
                    .foregroundStyle(Theme.textTertiary)
            }
        }
    }
}

// MARK: - Settings

private struct SettingsCard: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        Card {
            VStack(spacing: 0) {
                SettingsRow(
                    icon: "zzz",
                    title: "Prevent display sleep",
                    subtitle: "While Night Shift is on",
                    isOn: Binding(
                        get: { appState.preventDisplaySleep },
                        set: { appState.preventDisplaySleep = $0 }
                    )
                )
                Divider().padding(.leading, 38)
                SettingsRow(
                    icon: "keyboard",
                    title: "Toggle with ⌥⌘N",
                    subtitle: "Global keyboard shortcut",
                    isOn: Binding(
                        get: { appState.hotkeyEnabled },
                        set: { appState.hotkeyEnabled = $0 }
                    )
                )
                Divider().padding(.leading, 38)
                SettingsRow(
                    icon: "power",
                    title: "Launch at login",
                    subtitle: "Open nightbar when you log in",
                    isOn: Binding(
                        get: { appState.launchAtLogin },
                        set: { appState.launchAtLogin = $0 }
                    )
                )
            }
        }
    }
}

private struct SettingsRow: View {
    let icon: String
    let title: String
    let subtitle: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.black.opacity(0.05))
                    .frame(width: 26, height: 26)
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(Theme.textPrimary)
                Text(subtitle)
                    .font(.system(size: 10.5))
                    .foregroundStyle(Theme.textTertiary)
            }
            Spacer()
            Toggle("", isOn: $isOn)
                .toggleStyle(.switch)
                .labelsHidden()
                .tint(Theme.accent)
                .scaleEffect(0.80)
                .frame(width: 36)
        }
        .padding(.vertical, 8)
    }
}

// MARK: - Unsupported

private struct UnsupportedCard: View {
    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 4) {
                Text("Night Shift not available")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text("This Mac does not support Night Shift.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
    }
}

// MARK: - Footer

private struct FooterBar: View {
    var body: some View {
        HStack(spacing: 16) {
            Button(action: { NSApplication.shared.terminate(nil) }) {
                Label("Quit", systemImage: "power")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textSecondary)
            }
            .buttonStyle(.plain)
            Spacer()
            Text("nightbar 1.0.0")
                .font(.system(size: 10))
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(.horizontal, 4)
        .padding(.top, 4)
    }
}
