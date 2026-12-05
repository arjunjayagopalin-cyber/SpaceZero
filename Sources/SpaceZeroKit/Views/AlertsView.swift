import SwiftUI

public struct AlertsView: View {
    @EnvironmentObject private var store: SpaceZeroStore

    public init() {}

    private var notificationsBinding: Binding<Bool> {
        Binding(
            get: { store.settings.notificationsEnabled },
            set: { value in
                var settings = store.settings
                settings.notificationsEnabled = value
                store.updateSettings(settings)
            }
        )
    }

    private var kpBinding: Binding<Double> {
        Binding(
            get: { store.settings.notifyKpThreshold },
            set: { value in
                var settings = store.settings
                settings.notifyKpThreshold = value
                store.updateSettings(settings)
            }
        )
    }

    private var approachBinding: Binding<Double> {
        Binding(
            get: { store.settings.notifyCloseApproachAU },
            set: { value in
                var settings = store.settings
                settings.notifyCloseApproachAU = value
                store.updateSettings(settings)
            }
        )
    }

    private var scoutBinding: Binding<Double> {
        Binding(
            get: { store.settings.notifyScoutMOIDAU },
            set: { value in
                var settings = store.settings
                settings.notifyScoutMOIDAU = value
                store.updateSettings(settings)
            }
        )
    }

    private var protonBinding: Binding<Double> {
        Binding(
            get: { store.settings.notifyProtonPFU },
            set: { value in
                var settings = store.settings
                settings.notifyProtonPFU = value
                store.updateSettings(settings)
            }
        )
    }

    private func boolBinding(_ keyPath: WritableKeyPath<AppSettings, Bool>) -> Binding<Bool> {
        Binding(
            get: { store.settings[keyPath: keyPath] },
            set: { value in
                var settings = store.settings
                settings[keyPath: keyPath] = value
                store.updateSettings(settings)
            }
        )
    }

    private func intBinding(_ keyPath: WritableKeyPath<AppSettings, Int>) -> Binding<Int> {
        Binding(
            get: { store.settings[keyPath: keyPath] },
            set: { value in
                var settings = store.settings
                settings[keyPath: keyPath] = value
                store.updateSettings(settings)
            }
        )
    }

    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    MetricTile(
                        icon: "bell.badge.fill",
                        label: "Unseen alerts",
                        value: "\(store.unseenAlerts.count)",
                        detail: "of \(store.alerts.count) active records",
                        accent: Brand.primary,
                        epistemic: .confirmed
                    )
                    MetricTile(
                        icon: "exclamationmark.triangle.fill",
                        label: "Critical / warning",
                        value: "\(store.alerts.filter { $0.severity >= .warning }.count)",
                        detail: "severity ordered feed",
                        accent: Brand.error,
                        epistemic: .confirmed
                    )
                    MetricTile(
                        icon: "sun.max.fill",
                        label: "Latest Kp",
                        value: store.latestKp.map { String(format: "%.2f", $0.kp) } ?? "—",
                        detail: store.latestKp?.stormLabel ?? "No sample",
                        accent: Brand.solarGold,
                        epistemic: .confirmed
                    )
                    MetricTile(
                        icon: "globe.americas.fill",
                        label: "Close passes",
                        value: "\(store.closeApproaches.filter { $0.isClosePass }.count)",
                        detail: "inside 0.05 AU · 60 d",
                        accent: Brand.neoOrange,
                        epistemic: .predicted
                    )
                }

                scaleRow

                HStack(alignment: .top, spacing: 14) {
                    thresholdCard
                        .frame(width: 318)

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Alert stream")
                                .font(BrandFont.display(14, weight: .semibold))
                                .foregroundStyle(Brand.onSurface)
                            Text("\(store.alerts.count)")
                                .font(BrandFont.mono(8))
                                .foregroundStyle(Brand.onSurfaceVariant)
                            Spacer()
                            if !store.unseenAlerts.isEmpty {
                                SecondaryActionButton("Mark all read", icon: "checkmark") {
                                    store.markAlertsSeen()
                                }
                            }
                            SecondaryActionButton("Refresh", icon: "arrow.clockwise") {
                                Task { await store.refresh(force: true, announce: true) }
                            }
                        }

                        if store.alerts.isEmpty {
                            EmptyPanel(
                                icon: "bell.slash",
                                title: "No active alerts",
                                message: "SWPC has not issued warnings, and no threshold has been breached. Alerts are generated locally from official feeds."
                            )
                        } else {
                            ForEach(store.alerts) { alert in
                                AlertCard(alert: alert)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                }

                Text("Alerts are derived locally from NOAA SWPC warnings, GOES X-ray peaks, JPL CNEOS close approaches and Sentry risk entries. Nothing is inferred beyond the source data.")
                    .font(BrandFont.body(8.5))
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.6))
            }
            .padding(20)
        }
    }

    // MARK: Scales

    private var scaleRow: some View {
        HStack(spacing: 10) {
            scaleCard("R", title: "Radio blackouts", level: store.scales?.radioBlackouts, color: Brand.tertiary)
            scaleCard("S", title: "Solar radiation", level: store.scales?.solarRadiation, color: Brand.solarGold)
            scaleCard("G", title: "Geomagnetic storm", level: store.scales?.geomagnetic, color: Brand.neoOrange)
            windCard
        }
    }

    private func scaleCard(_ letter: String, title: String, level: ScaleLevel?, color: Color) -> some View {
        let value = level?.value ?? 0
        let active = value > 0
        return HStack(spacing: 10) {
            Text("\(letter)\(value)")
                .font(BrandFont.display(20, weight: .semibold))
                .foregroundStyle(active ? color : Brand.onSurfaceVariant.opacity(0.65))
                .frame(width: 46, height: 40)
                .background(RoundedRectangle(cornerRadius: 8).fill((active ? color : Brand.outlineVariant).opacity(0.10)))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder((active ? color : Brand.outlineVariant).opacity(0.28), lineWidth: 0.8))
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(BrandFont.body(9, weight: .medium))
                    .foregroundStyle(Brand.onSurfaceVariant)
                Text(level?.shortLabel ?? "No data")
                    .font(BrandFont.body(11, weight: .semibold))
                    .foregroundStyle(active ? color : Brand.onSurface)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .frame(maxWidth: .infinity)
        .frame(height: 62)
        .background(RoundedRectangle(cornerRadius: 11).fill(Brand.surface.opacity(0.52)))
        .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(Brand.outlineVariant.opacity(0.35), lineWidth: 0.8))
    }

    private var windCard: some View {
        HStack(spacing: 10) {
            Image(systemName: "wind")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Brand.primary)
                .frame(width: 46, height: 40)
                .background(RoundedRectangle(cornerRadius: 8).fill(Brand.primaryContainer.opacity(0.10)))
            VStack(alignment: .leading, spacing: 1) {
                Text("Solar wind")
                    .font(BrandFont.body(9, weight: .medium))
                    .foregroundStyle(Brand.onSurfaceVariant)
                Text(store.wind.map { "\(Int($0.speedKMS.rounded())) km/s" } ?? "—")
                    .font(BrandFont.mono(12, weight: .medium))
                    .foregroundStyle(Brand.onSurface)
                Text(store.wind?.bzGSM.map { String(format: "Bz %.1f nT", $0) } ?? "Bz —")
                    .font(BrandFont.mono(7.5))
                    .foregroundStyle(Brand.onSurfaceVariant)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .frame(maxWidth: .infinity)
        .frame(height: 62)
        .background(RoundedRectangle(cornerRadius: 11).fill(Brand.surface.opacity(0.52)))
        .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(Brand.outlineVariant.opacity(0.35), lineWidth: 0.8))
    }

    // MARK: Thresholds

    private func domainToggle(_ label: String, keyPath: WritableKeyPath<AppSettings, Bool>) -> some View {
        Toggle(isOn: boolBinding(keyPath)) {
            Text(label)
                .font(BrandFont.body(8.5))
                .foregroundStyle(Brand.onSurfaceVariant)
        }
        .toggleStyle(.checkbox)
        .controlSize(.mini)
    }

    private var thresholdCard: some View {
        GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 13) {
                HStack {
                    Text("Alert rules")
                        .font(BrandFont.display(13, weight: .semibold))
                        .foregroundStyle(Brand.onSurface)
                    Spacer()
                    StatusDot(color: store.settings.notificationsEnabled ? Brand.secondary : Brand.outline)
                }

                Toggle(isOn: notificationsBinding) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("macOS notifications")
                            .font(BrandFont.body(10, weight: .medium))
                            .foregroundStyle(Brand.onSurface)
                        Text("Delivered locally when a rule fires.")
                            .font(BrandFont.body(8.5))
                            .foregroundStyle(Brand.onSurfaceVariant)
                    }
                }
                .toggleStyle(.switch)
                .controlSize(.small)
                .tint(Brand.secondary)

                Hairline()

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("Geomagnetic threshold")
                            .font(BrandFont.body(9.5, weight: .medium))
                            .foregroundStyle(Brand.onSurfaceVariant)
                        Spacer()
                        Text("Kp ≥ \(String(format: "%.1f", store.settings.notifyKpThreshold))")
                            .font(BrandFont.mono(9, weight: .medium))
                            .foregroundStyle(Brand.solarGold)
                    }
                    Slider(value: kpBinding, in: 4...9, step: 0.33)
                        .tint(Brand.solarGold)
                    Text("G1 begins at Kp 5. The default matches NOAA storm scale G1.")
                        .font(BrandFont.body(8))
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.65))
                }

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("NEO close-approach threshold")
                            .font(BrandFont.body(9.5, weight: .medium))
                            .foregroundStyle(Brand.onSurfaceVariant)
                        Spacer()
                        Text(String(format: "%.2f AU", store.settings.notifyCloseApproachAU))
                            .font(BrandFont.mono(9, weight: .medium))
                            .foregroundStyle(Brand.neoOrange)
                    }
                    Slider(value: approachBinding, in: 0.01...0.2, step: 0.01)
                        .tint(Brand.neoOrange)
                    Text("1 LD = 0.00257 AU. Alerts require a predicted approach inside this distance and H ≤ 22.")
                        .font(BrandFont.body(8))
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.65))
                }

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("Scout MOID threshold")
                            .font(BrandFont.body(9.5, weight: .medium))
                            .foregroundStyle(Brand.onSurfaceVariant)
                        Spacer()
                        Text(String(format: "%.3f AU", store.settings.notifyScoutMOIDAU))
                            .font(BrandFont.mono(9, weight: .medium))
                            .foregroundStyle(Brand.neoOrange)
                    }
                    Slider(value: scoutBinding, in: 0.001...0.05, step: 0.001)
                        .tint(Brand.neoOrange)
                }

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("Radiation storm threshold")
                            .font(BrandFont.body(9.5, weight: .medium))
                            .foregroundStyle(Brand.onSurfaceVariant)
                        Spacer()
                        Text(String(format: "%.0f pfu", store.settings.notifyProtonPFU))
                            .font(BrandFont.mono(9, weight: .medium))
                            .foregroundStyle(Brand.solarGold)
                    }
                    Slider(value: protonBinding, in: 1...100, step: 1)
                        .tint(Brand.solarGold)
                    Text("S1 begins at 10 pfu; the default matches NOAA's radiation-storm scale.")
                        .font(BrandFont.body(8))
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.65))
                }

                Hairline()

                VStack(alignment: .leading, spacing: 6) {
                    Text("DELIVERY BY DOMAIN")
                        .font(BrandFont.body(7, weight: .semibold))
                        .tracking(0.8)
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.6))
                    HStack(spacing: 10) {
                        domainToggle("Solar", keyPath: \.notifySolar)
                        domainToggle("NEO", keyPath: \.notifyNEO)
                    }
                    HStack(spacing: 10) {
                        domainToggle("Missions", keyPath: \.notifyMissions)
                        domainToggle("Black holes", keyPath: \.notifyBlackHoles)
                    }
                    HStack(spacing: 10) {
                        domainToggle("Research", keyPath: \.notifyResearch)
                        domainToggle("News", keyPath: \.notifyNews)
                    }
                }

                Hairline()

                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Quiet hours")
                            .font(BrandFont.body(9.5, weight: .medium))
                            .foregroundStyle(Brand.onSurface)
                        Text("Alerts still appear in-app; banners wait")
                            .font(BrandFont.body(7.8))
                            .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
                    }
                    Spacer()
                    Toggle("", isOn: boolBinding(\.quietHoursEnabled))
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                        .tint(Brand.secondary)
                }

                if store.settings.quietHoursEnabled {
                    HStack(spacing: 6) {
                        Text("From")
                            .font(BrandFont.body(8))
                            .foregroundStyle(Brand.onSurfaceVariant)
                        Picker("", selection: intBinding(\.quietStartHour)) {
                            ForEach(0..<24, id: \.self) { hour in
                                Text(String(format: "%02d:00", hour)).tag(hour)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .frame(width: 70)
                        Text("to")
                            .font(BrandFont.body(8))
                            .foregroundStyle(Brand.onSurfaceVariant)
                        Picker("", selection: intBinding(\.quietEndHour)) {
                            ForEach(0..<24, id: \.self) { hour in
                                Text(String(format: "%02d:00", hour)).tag(hour)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .frame(width: 70)
                        Spacer()
                    }
                }

                HStack {
                    Text("Launch lead time")
                        .font(BrandFont.body(9.5, weight: .medium))
                        .foregroundStyle(Brand.onSurfaceVariant)
                    Spacer()
                    Picker("", selection: intBinding(\.notifyLaunchHours)) {
                        Text("6 h").tag(6)
                        Text("12 h").tag(12)
                        Text("24 h").tag(24)
                        Text("48 h").tag(48)
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(width: 76)
                }

                Text("Radiation storms alert at ≥10 pfu; Scout candidates at MOID ≤0.01 AU. Thresholds follow the approved rules.")
                    .font(BrandFont.body(7.7))
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.6))
                    .fixedSize(horizontal: false, vertical: true)

                Hairline()

                HStack(spacing: 6) {
                    Image(systemName: "lock.shield")
                        .font(.system(size: 9))
                        .foregroundStyle(Brand.secondary)
                    Text("No account, no cloud push. Rules run on this Mac.")
                        .font(BrandFont.body(8.5))
                        .foregroundStyle(Brand.onSurfaceVariant)
                }
            }
        }
    }
}

private struct AlertCard: View {
    var alert: SpaceAlert
    @EnvironmentObject private var store: SpaceZeroStore
    @State private var hovered = false

    private var seen: Bool { store.seenAlerts.contains(alert.id) }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Rectangle()
                .fill(alert.severity.color)
                .frame(width: 2)
                .clipShape(Capsule())

            Image(systemName: alert.severity.icon)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(alert.severity.color)
                .frame(width: 28, height: 28)
                .background(Circle().fill(alert.severity.color.opacity(0.1)))

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    Text(alert.title)
                        .font(BrandFont.body(11, weight: .semibold))
                        .foregroundStyle(Brand.onSurface)
                    Spacer(minLength: 4)
                    Text(alert.severity.label.uppercased())
                        .font(BrandFont.body(7, weight: .semibold))
                        .tracking(0.6)
                        .foregroundStyle(alert.severity.color)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(alert.severity.color.opacity(0.1)))
                    if !seen {
                        Circle().fill(Brand.primary).frame(width: 4, height: 4)
                    }
                }

                Text(alert.message)
                    .font(BrandFont.body(9.5))
                    .foregroundStyle(Brand.onSurfaceVariant)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 6) {
                    DomainTag(alert.domain)
                    Text(alert.source)
                        .font(BrandFont.mono(8))
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.8))
                        .lineLimit(1)
                    Circle().fill(Brand.outlineVariant).frame(width: 2, height: 2)
                    Text(SpaceFormat.relative(alert.issued))
                        .font(BrandFont.mono(8))
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
                    Spacer()
                    if let url = alert.url {
                        Button("Open source") { store.openURL(url) }
                            .buttonStyle(.plain)
                            .font(BrandFont.body(8.5, weight: .medium))
                            .foregroundStyle(Brand.primary)
                    }
                    if !seen {
                        Button("Mark read") { store.markAlertSeen(alert.id) }
                            .buttonStyle(.plain)
                            .font(BrandFont.body(8.5, weight: .medium))
                            .foregroundStyle(Brand.onSurfaceVariant)
                    }
                }
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(hovered ? Brand.surfaceHigh.opacity(0.55) : Brand.surface.opacity(0.38))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(seen ? Brand.outlineVariant.opacity(0.28) : alert.severity.color.opacity(0.28), lineWidth: 0.8)
        )
        .opacity(seen ? 0.68 : 1)
        .onHover { hovered = $0 }
        .animation(Brand.Motion.state, value: hovered)
    }
}
