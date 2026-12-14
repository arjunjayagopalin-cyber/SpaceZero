import SwiftUI

public struct SourcesView: View {
    @EnvironmentObject private var store: SpaceZeroStore

    public init() {}

    private var latencies: [Double] {
        SourceID.allCases.compactMap { store.status(for: $0).latencyMilliseconds }
    }

    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                kpis

                HStack {
                    Text("Feed integrity")
                        .font(BrandFont.display(14, weight: .semibold))
                        .foregroundStyle(Brand.onSurface)
                    Text("Every source is free and keyless")
                        .font(BrandFont.body(9))
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
                    Spacer()
                    SecondaryActionButton("Refresh all", icon: "arrow.clockwise") {
                        Task { await store.refresh(force: true, announce: true) }
                    }
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 10)], spacing: 10) {
                    ForEach(Catalog.sources) { source in
                        sourceCard(source)
                    }
                }

                GlassCard(padding: 14) {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "lock.shield")
                            .font(.system(size: 18, weight: .light))
                            .foregroundStyle(Brand.secondary)
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(Brand.secondary.opacity(0.09)))
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Keyless by design")
                                .font(BrandFont.body(11, weight: .semibold))
                                .foregroundStyle(Brand.onSurface)
                            Text("SpaceZero talks directly to public scientific endpoints. No API keys, accounts, paid plans or third-party AI models are involved. Data is cached locally in SQLite and every record retains its source, UTC timestamp and epistemic status.")
                                .font(BrandFont.body(9.5))
                                .foregroundStyle(Brand.onSurfaceVariant)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .padding(20)
        }
    }

    private var kpis: some View {
        HStack(spacing: 10) {
            MetricTile(
                icon: "antenna.radiowaves.left.and.right",
                label: "Feeds online",
                value: "\(store.onlineSourceCount)/\(SourceID.allCases.count)",
                detail: "keyless public endpoints",
                accent: Brand.secondary,
                epistemic: .confirmed
            )
            MetricTile(
                icon: "cylinder.split.1x2",
                label: "Records cached",
                value: "\(store.archiveCount)",
                detail: "local SQLite archive",
                accent: Brand.primary,
                epistemic: .confirmed
            )
            MetricTile(
                icon: "speedometer",
                label: "Median latency",
                value: medianLatency,
                detail: "last successful fetch",
                accent: Brand.tertiary,
                epistemic: .confirmed
            )
            MetricTile(
                icon: "clock.arrow.circlepath",
                label: "Cadence",
                value: "5–360m",
                detail: "per-source adaptive",
                accent: Brand.preliminaryViolet,
                epistemic: .confirmed
            )
        }
    }

    private var medianLatency: String {
        guard !latencies.isEmpty else { return "—" }
        let sorted = latencies.sorted()
        let mid = sorted[sorted.count / 2]
        return "\(Int(mid.rounded())) ms"
    }

    private func sourceCard(_ source: SourceDescriptor) -> some View {
        let status = store.status(for: source.id)
        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 7) {
                Image(systemName: icon(for: source.id))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(status.state == .offline ? Brand.error : Brand.primary)
                    .frame(width: 26, height: 26)
                    .background(RoundedRectangle(cornerRadius: 7).fill(Brand.primaryContainer.opacity(0.10)))
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 4) {
                        Text(source.name)
                            .font(BrandFont.body(10.5, weight: .semibold))
                            .foregroundStyle(Brand.onSurface)
                            .lineLimit(1)
                        if source.isSecondary {
                            Text("SECONDARY")
                                .font(BrandFont.body(6.4, weight: .semibold))
                                .tracking(0.5)
                                .foregroundStyle(Brand.tertiary)
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .background(Capsule().fill(Brand.tertiary.opacity(0.1)))
                        }
                    }
                    Text("\(source.agency) · \(source.category)")
                        .font(BrandFont.body(7.5))
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.75))
                        .lineLimit(1)
                }
                Spacer(minLength: 2)
                statePill(status.state)
            }

            Text(status.state == .offline ? (status.message ?? source.detail) : source.detail)
                .font(BrandFont.body(8.5))
                .foregroundStyle(status.state == .offline ? Brand.error.opacity(0.85) : Brand.onSurfaceVariant)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .help(status.message ?? source.detail)

            HStack(spacing: 8) {
                metric("RECORDS", "\(status.recordCount)")
                metric("LATENCY", status.latencyMilliseconds.map { "\(Int($0.rounded())) ms" } ?? "—")
                metric("7D UPTIME", status.uptime7d.map { String(format: "%.0f%%", $0) } ?? "—")
                metric("LAST OK", status.lastSuccess.map { SpaceFormat.relative($0) } ?? "—")
                Spacer(minLength: 0)
            }

            HStack(spacing: 5) {
                Text("\(source.cadence) cadence")
                    .font(BrandFont.mono(7.6))
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.6))
                Circle().fill(Brand.outlineVariant).frame(width: 2, height: 2)
                Text(source.license)
                    .font(BrandFont.mono(7.6))
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.55))
                    .lineLimit(1)
                Spacer()
                Button("Endpoint") { store.openURL(source.endpoint) }
                    .buttonStyle(.plain)
                    .font(BrandFont.body(8, weight: .medium))
                    .foregroundStyle(Brand.primary)
            }
        }
        .padding(11)
        .frame(height: 160)
        .background(RoundedRectangle(cornerRadius: 11).fill(Brand.surface.opacity(0.4)))
        .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(status.state == .offline ? Brand.error.opacity(0.3) : Brand.outlineVariant.opacity(0.3), lineWidth: 0.8))
        .contextMenu {
            Button("Open endpoint") { store.openURL(source.endpoint) }
        }
    }

    private func metric(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label)
                .font(BrandFont.body(7.2, weight: .semibold))
                .tracking(0.5)
                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.5))
            Text(value)
                .font(BrandFont.mono(8))
                .foregroundStyle(Brand.onSurfaceVariant)
        }
    }

    private func statePill(_ state: SourceState) -> some View {
        HStack(spacing: 4) {
            StatusDot(color: state.color, size: 4)
            Text(state.label.uppercased())
                .font(BrandFont.body(7.2, weight: .semibold))
                .tracking(0.5)
                .foregroundStyle(state.color)
        }
        .padding(.horizontal, 5)
        .padding(.vertical, 2)
        .background(Capsule().fill(state.color.opacity(0.08)))
    }

    private func icon(for id: SourceID) -> String {
        switch id {
        case .swpcKp, .swpcWind, .swpcScales, .swpcAlerts: return "sun.max"
        case .swpcXray: return "waveform.path.ecg"
        case .swpcProton: return "bolt"
        case .jplCad, .jplSentry: return "globe.americas"
        case .jplScout: return "magnifyingglass.circle"
        case .jplFireball: return "flame"
        case .jplSbdb: return "circle.dotted"
        case .launchLibrary: return Brand.launchSymbol
        case .arxiv, .arxivBlackHole: return "doc.text"
        case .nasaNews, .esaNews, .esoNews, .snapi: return "newspaper"
        case .gracedb: return "waveform"
        case .exoplanet: return "globe"
        }
    }
}
