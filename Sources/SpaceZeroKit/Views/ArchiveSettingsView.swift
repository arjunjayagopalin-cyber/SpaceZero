import SwiftUI

public struct ArchiveSettingsView: View {
    @EnvironmentObject private var store: SpaceZeroStore
    @State private var query = ""
    @State private var confirmClear = false

    public init() {}

    private var loginBinding: Binding<Bool> {
        Binding(
            get: { store.settings.launchAtLogin },
            set: { store.setLaunchAtLogin($0) }
        )
    }

    private var retentionBinding: Binding<Int> {
        Binding(
            get: { store.settings.retainDays },
            set: { value in
                var settings = store.settings
                settings.retainDays = value
                store.updateSettings(settings)
            }
        )
    }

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

    private var reduceMotionBinding: Binding<Bool> {
        Binding(
            get: { store.settings.reduceMotion },
            set: { value in
                var settings = store.settings
                settings.reduceMotion = value
                store.updateSettings(settings)
            }
        )
    }

    private var inspectorBinding: Binding<Bool> {
        Binding(get: { store.showInspector }, set: { store.setInspectorVisible($0) })
    }

    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 14) {
                    archiveCard
                        .frame(maxWidth: .infinity)
                    settingsCard
                        .frame(width: 336)
                }
                aboutCard
            }
            .padding(20)
        }
        .task(id: query) {
            if !query.isEmpty {
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
            await store.loadArchive(query: query)
        }
        .confirmationDialog("Clear the local archive?", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("Clear archive", role: .destructive) {
                Task { await store.clearArchive() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes every cached intelligence record from this Mac. Live data is untouched and reappears on the next sync.")
        }
    }

    // MARK: Archive

    private var archiveCard: some View {
        GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Local archive")
                            .font(BrandFont.display(14, weight: .semibold))
                            .foregroundStyle(Brand.onSurface)
                        Text("\(store.archiveCount) records · SQLite · \(store.settings.retainDays)-day retention")
                            .font(BrandFont.mono(8))
                            .foregroundStyle(Brand.onSurfaceVariant.opacity(0.75))
                    }
                    Spacer()
                    SecondaryActionButton("Export JSON", icon: "square.and.arrow.up") {
                        Task { await store.exportArchive() }
                    }
                    Button {
                        confirmClear = true
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(Brand.onSurfaceVariant)
                            .frame(width: 26, height: 26)
                            .background(RoundedRectangle(cornerRadius: 7).fill(Brand.surfaceHigh.opacity(0.5)))
                    }
                    .buttonStyle(.plain)
                    .help("Clear the local archive")
                }

                InlineSearchField(text: $query, placeholder: "Search the archive by title, source or summary…")

                if store.archiveItems.isEmpty {
                    EmptyPanel(
                        icon: "archivebox",
                        title: query.isEmpty ? "The archive is empty" : "No matching records",
                        message: query.isEmpty ? "Records are written locally every time a feed syncs." : "Try a different search term."
                    )
                    .frame(minHeight: 260)
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 2) {
                            ForEach(store.archiveItems.prefix(60)) { item in
                                IntelligenceRow(item: item, showsImage: false, showsSummary: false, dense: true)
                            }
                        }
                    }
                    .frame(maxHeight: 460)
                }

                HStack {
                    Text("Stored on this Mac only. Export produces a portable JSON bundle with source URLs and timestamps.")
                        .font(BrandFont.body(8))
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.6))
                    Spacer()
                }
            }
        }
    }

    // MARK: Settings

    private var settingsCard: some View {
        GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 13) {
                Text("Monitoring & preferences")
                    .font(BrandFont.display(14, weight: .semibold))
                    .foregroundStyle(Brand.onSurface)

                settingRow(title: "Monitoring", detail: "Per-source adaptive cadence · 5–360 min") {
                    HStack(spacing: 4) {
                        StatusDot(color: store.isOffline ? Brand.tertiary : Brand.secondary, size: 5)
                        Text(store.isOffline ? "PAUSED" : "ACTIVE")
                            .font(BrandFont.body(7.5, weight: .semibold))
                            .tracking(0.5)
                            .foregroundStyle(store.isOffline ? Brand.tertiary : Brand.secondary)
                    }
                }

                Hairline()

                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("macOS alerts")
                            .font(BrandFont.body(10, weight: .medium))
                            .foregroundStyle(Brand.onSurface)
                        Text("Local notifications when a rule fires")
                            .font(BrandFont.body(8))
                            .foregroundStyle(Brand.onSurfaceVariant.opacity(0.75))
                    }
                    Spacer()
                    Toggle("", isOn: notificationsBinding)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .tint(Brand.secondary)
                }

                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Open at login")
                            .font(BrandFont.body(10, weight: .medium))
                            .foregroundStyle(store.launchAtLoginSupported ? Brand.onSurface : Brand.onSurfaceVariant.opacity(0.55))
                        Text(store.launchAtLoginSupported ? "Start the menu-bar monitor when you sign in" : "Requires the installed .app bundle")
                            .font(BrandFont.body(8))
                            .foregroundStyle(Brand.onSurfaceVariant.opacity(0.75))
                    }
                    Spacer()
                    Toggle("", isOn: loginBinding)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .tint(Brand.secondary)
                        .disabled(!store.launchAtLoginSupported)
                }

                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Menu-bar companion")
                            .font(BrandFont.body(10, weight: .medium))
                            .foregroundStyle(Brand.onSurface)
                        Text("Alert count, next launch and latest threat")
                            .font(BrandFont.body(8))
                            .foregroundStyle(Brand.onSurfaceVariant.opacity(0.75))
                    }
                    Spacer()
                    Text("RESIDENT")
                        .font(BrandFont.body(7.2, weight: .semibold))
                        .tracking(0.6)
                        .foregroundStyle(Brand.secondary)
                }

                settingRow(title: "Archive retention", detail: "Remove records older than this") {
                    Stepper("\(store.settings.retainDays) d", value: retentionBinding, in: 7...365, step: 7)
                        .font(BrandFont.mono(9))
                        .foregroundStyle(Brand.onSurfaceVariant)
                        .fixedSize()
                }

                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Reduce motion")
                            .font(BrandFont.body(10, weight: .medium))
                            .foregroundStyle(Brand.onSurface)
                        Text("Disable panel transitions and hover fades")
                            .font(BrandFont.body(8))
                            .foregroundStyle(Brand.onSurfaceVariant.opacity(0.75))
                    }
                    Spacer()
                    Toggle("", isOn: reduceMotionBinding)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .tint(Brand.secondary)
                }

                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Inspector panel")
                            .font(BrandFont.body(10, weight: .medium))
                            .foregroundStyle(Brand.onSurface)
                        Text("Show the contextual detail column")
                            .font(BrandFont.body(8))
                            .foregroundStyle(Brand.onSurfaceVariant.opacity(0.75))
                    }
                    Spacer()
                    Toggle("", isOn: inspectorBinding)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .tint(Brand.secondary)
                }

                Hairline()

                HStack(spacing: 6) {
                    Image(systemName: "clock")
                        .font(.system(size: 9))
                        .foregroundStyle(Brand.onSurfaceVariant)
                    Text("Last sync \(store.lastSync.map { SpaceFormat.utc($0) } ?? "never")")
                        .font(BrandFont.mono(7.5))
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
                    Spacer()
                    Button("Sync now") {
                        Task { await store.refresh(force: true, announce: true) }
                    }
                    .buttonStyle(.plain)
                    .font(BrandFont.body(8.5, weight: .medium))
                    .foregroundStyle(Brand.primary)
                }
            }
        }
    }

    private func settingRow<Accessory: View>(title: String, detail: String, @ViewBuilder accessory: () -> Accessory) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(BrandFont.body(10, weight: .medium))
                    .foregroundStyle(Brand.onSurface)
                Text(detail)
                    .font(BrandFont.body(8))
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.75))
            }
            Spacer()
            accessory()
        }
    }

    // MARK: About

    private var aboutCard: some View {
        GlassCard(padding: 16) {
            HStack(alignment: .top, spacing: 14) {
                Group {
                    if let logo = BrandAssets.logo {
                        Image(nsImage: logo)
                            .resizable()
                            .interpolation(.high)
                            .aspectRatio(contentMode: .fit)
                    } else {
                        Image(systemName: "circle.dotted")
                            .font(.system(size: 30))
                            .foregroundStyle(Brand.primary)
                    }
                }
                .frame(width: 58, height: 58)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 7) {
                        Text("SpaceZero")
                            .font(BrandFont.display(17, weight: .semibold))
                            .foregroundStyle(Brand.onSurface)
                        Text("PHASE 0")
                            .font(BrandFont.body(7, weight: .semibold))
                            .tracking(0.8)
                            .foregroundStyle(Brand.secondary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Brand.secondary.opacity(0.1)))
                        Text("v\(BrandAssets.version) · macOS 14+")
                            .font(BrandFont.mono(8))
                            .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
                    }
                    Text("A local-first space-intelligence instrument. Every observation carries its source, timestamp and epistemic status; predictions are never presented as measurements.")
                        .font(BrandFont.body(9.5))
                        .foregroundStyle(Brand.onSurfaceVariant)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 10) {
                        attribution("NASA", "https://www.nasa.gov")
                        attribution("NOAA SWPC", "https://www.swpc.noaa.gov")
                        attribution("JPL CNEOS", "https://cneos.jpl.nasa.gov")
                        attribution("arXiv", "https://arxiv.org")
                        attribution("ESA", "https://www.esa.int")
                        attribution("ESO", "https://www.eso.org")
                        Spacer()
                        Text("Fonts: Exo 2 · Commissioner · Chivo Mono (OFL)")
                            .font(BrandFont.mono(7.2))
                            .foregroundStyle(Brand.onSurfaceVariant.opacity(0.5))
                    }
                }
            }
        }
    }

    private func attribution(_ name: String, _ url: String) -> some View {
        Button(name) { store.openURL(url) }
            .buttonStyle(.plain)
            .font(BrandFont.body(8, weight: .medium))
            .foregroundStyle(Brand.primary.opacity(0.85))
    }
}
