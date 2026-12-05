import SwiftUI

public struct BlackHolesView: View {
    @EnvironmentObject private var store: SpaceZeroStore
    @State private var spin: Double = 0.6

    public init() {}

    private var selectedHole: BlackHole {
        if let id = store.selected?.id, id.hasPrefix("bh:"),
           let hole = Catalog.blackHoles.first(where: { "bh:\($0.id)" == id }) {
            return hole
        }
        return Catalog.blackHoles[0]
    }

    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                kpis
                labCard

                HStack(alignment: .top, spacing: 14) {
                    catalogCard
                        .frame(maxWidth: .infinity)
                        .frame(height: 330)
                    preprintsCard
                        .frame(width: 336)
                        .frame(height: 330)
                }

                releases
                mergerMonitor
            }
            .padding(20)
        }
    }

    private var kpis: some View {
        HStack(spacing: 10) {
            let sgr = Catalog.blackHoles[0]
            let m87 = Catalog.blackHoles[1]
            MetricTile(
                icon: "circle.circle",
                label: "Sgr A* shadow",
                value: sgr.shadowLabel,
                detail: "computed from measured M–D",
                accent: Brand.preliminaryViolet,
                epistemic: .confirmed
            )
            MetricTile(
                icon: "circle.dotted",
                label: "M87* shadow",
                value: m87.shadowLabel,
                detail: "computed from measured M–D",
                accent: Brand.primary,
                epistemic: .confirmed
            )
            MetricTile(
                icon: "flask.fill",
                label: "Preprints · 7 d",
                value: "\(store.blackHolePapersLast7Days)",
                detail: "arXiv · last 7 days",
                accent: Brand.researchIndigo,
                epistemic: .preliminary
            )
            MetricTile(
                icon: "waveform",
                label: "GW events",
                value: "\(store.gwEvents.count)",
                detail: store.gwEvents.first.map { "latest \(SpaceFormat.relative($0.created))" } ?? "GraceDB · production only",
                accent: Brand.secondary,
                epistemic: .confirmed
            )
        }
    }

    private var labCard: some View {
        let hole = selectedHole
        let physics = BlackHolePhysics(massSolar: hole.massSolar, distanceParsec: hole.distanceParsec, spin: spin)

        return GlassCard(padding: 14) {
            HStack(alignment: .top, spacing: 14) {
                ZStack(alignment: .bottomLeading) {
                    AccretionDiskView(spin: spin, massSolar: hole.massSolar, distanceParsec: hole.distanceParsec)
                    HStack(spacing: 5) {
                        TagPill("GEOMETRY SCHEMATIC", color: Brand.tertiary)
                        TagPill("SHADOW DERIVED", color: Brand.preliminaryViolet)
                    }
                    .padding(9)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 286)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Brand.outlineVariant.opacity(0.35), lineWidth: 0.8))

                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(hole.name)
                                .font(BrandFont.display(20, weight: .semibold))
                                .foregroundStyle(Brand.onSurface)
                            Text("\(hole.kind) · \(hole.method)")
                                .font(BrandFont.body(8.5))
                                .foregroundStyle(Brand.onSurfaceVariant)
                                .lineLimit(1)
                        }
                        Spacer()
                        EpistemicBadge(.confirmed)
                    }

                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text(hole.shadowValue)
                            .font(BrandFont.display(29, weight: .semibold))
                            .foregroundStyle(Brand.onSurface)
                        Text("μas shadow Ø · derived")
                            .font(BrandFont.mono(9))
                            .foregroundStyle(Brand.preliminaryViolet)
                    }
                    Text("Computed from measured mass and distance. The disk image is a schematic, not a photograph.")
                        .font(BrandFont.body(7.5))
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
                        .lineLimit(2)

                    VStack(spacing: 5) {
                        InfoRow(label: "Mass", value: hole.massLabel)
                        InfoRow(label: "Distance", value: hole.distanceLabel)
                        InfoRow(label: "Schwarzschild radius", value: String(format: "%.2e km", physics.schwarzschildKM))
                        InfoRow(label: "ISCO radius", value: String(format: "%.2e km", physics.iscoKM))
                        InfoRow(label: "Hawking temperature", value: String(format: "%.2e K", physics.hawkingKelvin))
                        InfoRow(label: "Eddington luminosity", value: String(format: "%.2e W", physics.eddingtonWatts))
                    }
                    .padding(9)
                    .background(RoundedRectangle(cornerRadius: 9).fill(Brand.surfaceLowest.opacity(0.5)))
                    .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Brand.outlineVariant.opacity(0.3), lineWidth: 0.8))

                    HStack {
                        Text("Spin a*")
                            .font(BrandFont.body(9, weight: .medium))
                            .foregroundStyle(Brand.onSurfaceVariant)
                        Slider(value: $spin, in: 0...0.998)
                            .tint(Brand.preliminaryViolet)
                        Text(String(format: "%.2f", spin))
                            .font(BrandFont.mono(8.5, weight: .medium))
                            .foregroundStyle(Brand.preliminaryViolet)
                            .frame(width: 26)
                    }
                    Text("Spin changes the innermost stable circular orbit. Shadow and mass readouts are computed from published measurements; disk geometry is illustrative.")
                        .font(BrandFont.body(7.5))
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.65))
                        .lineLimit(2)
                }
                .frame(width: 330)
            }
        }
    }

    private var catalogCard: some View {
        GlassCard(padding: 12) {
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text("Measured black holes")
                        .font(BrandFont.display(13, weight: .semibold))
                        .foregroundStyle(Brand.onSurface)
                    Spacer()
                    Text("SORTED BY MASS")
                        .font(BrandFont.body(7, weight: .semibold))
                        .tracking(0.8)
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.55))
                }

                HStack(spacing: 8) {
                    Text("OBJECT").frame(maxWidth: .infinity, alignment: .leading)
                    Text("MASS").frame(width: 104, alignment: .trailing)
                    Text("DISTANCE").frame(width: 76, alignment: .trailing)
                    Text("SHADOW").frame(width: 78, alignment: .trailing)
                }
                .font(BrandFont.body(7, weight: .semibold))
                .tracking(0.6)
                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.55))
                .padding(.horizontal, 7)

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 2) {
                        ForEach(Catalog.blackHoles) { hole in
                            catalogRow(hole)
                        }
                    }
                }
            }
        }
    }

    private func catalogRow(_ hole: BlackHole) -> some View {
        let selected = selectedHole.id == hole.id
        return Button {
            if let item = Catalog.blackHoleItems().first(where: { $0.id == "bh:\(hole.id)" }) {
                store.select(item)
            }
        } label: {
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "circle.fill")
                        .font(.system(size: 5))
                        .foregroundStyle(selected ? Brand.primary : Brand.outlineVariant)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(hole.name)
                            .font(BrandFont.body(10, weight: selected ? .semibold : .medium))
                            .foregroundStyle(Brand.onSurface)
                        Text(hole.kind)
                            .font(BrandFont.body(8))
                            .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(hole.massLabel)
                    .font(BrandFont.mono(8.5))
                    .foregroundStyle(Brand.onSurfaceVariant)
                    .frame(width: 104, alignment: .trailing)
                    .lineLimit(1)
                Text(hole.distanceLabel)
                    .font(BrandFont.mono(8.5))
                    .foregroundStyle(Brand.onSurfaceVariant)
                    .frame(width: 76, alignment: .trailing)
                Text(hole.shadowLabel)
                    .font(BrandFont.mono(8.5))
                    .foregroundStyle(Brand.preliminaryViolet)
                    .frame(width: 78, alignment: .trailing)
            }
            .padding(.horizontal, 7)
            .frame(height: 34)
            .background(RoundedRectangle(cornerRadius: 7).fill(selected ? Brand.primaryContainer.opacity(0.13) : Color.clear))
            .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(selected ? Brand.primary.opacity(0.28) : Color.clear, lineWidth: 0.8))
        }
        .buttonStyle(.plain)
    }

    private var preprintsCard: some View {
        GlassCard(padding: 12) {
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text("Black hole preprints")
                        .font(BrandFont.display(13, weight: .semibold))
                        .foregroundStyle(Brand.onSurface)
                    Spacer()
                    Text("ARXIV")
                        .font(BrandFont.body(7, weight: .semibold))
                        .tracking(0.8)
                        .foregroundStyle(Brand.preliminaryViolet.opacity(0.8))
                }
                Hairline().opacity(0.6)

                if store.blackHolePapers.isEmpty {
                    EmptyPanel(icon: "flask", title: "Preprints standby", message: "The arXiv black-hole query returns with the next sync.")
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 0) {
                            ForEach(store.blackHolePapers) { paper in
                                Button {
                                    store.select(paperItem(paper))
                                } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(paper.title)
                                            .font(BrandFont.body(9.5, weight: .medium))
                                            .foregroundStyle(Brand.onSurface)
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)
                                        HStack(spacing: 5) {
                                            Text(paper.primaryCategory)
                                                .font(BrandFont.mono(7.5))
                                                .foregroundStyle(Brand.preliminaryViolet)
                                            Text(SpaceFormat.relative(paper.published))
                                                .font(BrandFont.mono(7.5))
                                                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.65))
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.vertical, 5)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }
    }

    private func paperItem(_ paper: Paper) -> IntelItem {
        store.items.first { $0.id == paper.id } ?? IntelItem(
            id: paper.id,
            title: paper.title,
            summary: TextSanitizer.excerpt(paper.summary, limit: 300),
            source: "arXiv · \(paper.primaryCategory)",
            sourceURL: "https://arxiv.org",
            url: paper.url,
            published: paper.published,
            domain: .blackHole,
            epistemic: .preliminary,
            tags: paper.categories,
            metrics: [Metric(label: "Authors", value: paper.authorLine)],
            priority: 44
        )
    }

    private var releases: some View {
        let items = store.items
            .filter {
                ($0.domain == .blackHole || $0.domain == .news) &&
                !$0.id.hasPrefix("bh:") && !$0.id.hasPrefix("arxiv:") && !$0.id.hasPrefix("gw:") &&
                (TextSanitizer.containsBlackHoleKeywords($0.title + " " + $0.summary) || $0.domain == .blackHole)
            }
            .prefix(6)
        return GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Observatory releases")
                        .font(BrandFont.display(13, weight: .semibold))
                        .foregroundStyle(Brand.onSurface)
                    Spacer()
                    Text("NASA · ESA · ESO · SNAPI")
                        .font(BrandFont.mono(7.5))
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.6))
                }
                if items.isEmpty {
                    Text("No black-hole-specific releases in the current NASA, ESA and ESO feeds. The preprint stream above remains active.")
                        .font(BrandFont.body(9.5))
                        .foregroundStyle(Brand.onSurfaceVariant)
                        .padding(.vertical, 8)
                } else {
                    ForEach(Array(items)) { item in
                        IntelligenceRow(item: item, showsImage: true, showsSummary: true, dense: false)
                    }
                }
            }
        }
    }

    private var mergerMonitor: some View {
        GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Image(systemName: "waveform")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Brand.preliminaryViolet)
                    Text("Gravitational-wave monitor")
                        .font(BrandFont.display(13, weight: .semibold))
                        .foregroundStyle(Brand.onSurface)
                    EpistemicBadge(.confirmed)
                    Spacer()
                    Text("GRACEDB · PRODUCTION ONLY")
                        .font(BrandFont.body(7, weight: .semibold))
                        .tracking(0.8)
                        .foregroundStyle(Brand.preliminaryViolet.opacity(0.8))
                }
                Text("The GraceDB query is restricted to category=Production. Simulated MDC candidates never enter the archive, the feed or an alert.")
                    .font(BrandFont.body(8.5))
                    .foregroundStyle(Brand.onSurfaceVariant)
                    .lineLimit(2)

                if store.gwEvents.isEmpty {
                    Text("GraceDB has not returned a production superevent in the current window. The monitor retries every 15 minutes.")
                        .font(BrandFont.body(9.5))
                        .foregroundStyle(Brand.onSurfaceVariant)
                        .padding(.vertical, 6)
                } else {
                    ForEach(store.gwEvents.prefix(8)) { event in
                        HStack(spacing: 8) {
                            Circle()
                                .fill(event.isOffline ? Brand.tertiary : Brand.secondary)
                                .frame(width: 5, height: 5)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(event.id)
                                    .font(BrandFont.mono(9, weight: .medium))
                                    .foregroundStyle(Brand.onSurface)
                                Text(SpaceFormat.utc(event.created))
                                    .font(BrandFont.mono(7.5))
                                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
                            }
                            .frame(width: 148, alignment: .leading)
                            Text(event.instrumentsLabel)
                                .font(BrandFont.mono(8))
                                .foregroundStyle(Brand.onSurfaceVariant)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .lineLimit(1)
                            Text(event.farLabel)
                                .font(BrandFont.mono(8))
                                .foregroundStyle(event.farPerYear < 1 ? Brand.secondary : Brand.onSurfaceVariant)
                                .frame(width: 92, alignment: .trailing)
                            Text(event.pipeline)
                                .font(BrandFont.mono(7.5))
                                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
                                .frame(width: 64, alignment: .trailing)
                            Button("GraceDB") { store.openURL(event.gracedbURL) }
                                .buttonStyle(.plain)
                                .font(BrandFont.body(8, weight: .medium))
                                .foregroundStyle(Brand.primary)
                                .frame(width: 52, alignment: .trailing)
                        }
                        .frame(height: 26)
                    }
                }
            }
        }
    }
}
