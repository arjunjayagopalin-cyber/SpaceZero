import SwiftUI

public struct OverviewView: View {
    @EnvironmentObject private var store: SpaceZeroStore

    public init() {}

    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                kpiStrip

                HStack(alignment: .top, spacing: 12) {
                    FeaturedDiscoveryView()
                        .frame(maxWidth: .infinity)
                        .frame(height: 310)

                    mapCard
                        .frame(width: 318)
                        .frame(height: 310)
                }

                HStack(alignment: .top, spacing: 12) {
                    activityCard
                        .frame(maxWidth: .infinity)
                        .frame(height: 248)

                    recentCard
                        .frame(width: 318)
                        .frame(height: 248)
                }

                HStack(alignment: .top, spacing: 12) {
                    watchlistCard
                        .frame(maxWidth: .infinity)
                        .frame(height: 238)
                    quickAccessCard
                        .frame(width: 212)
                        .frame(height: 238)
                    sourceHealthCard
                        .frame(width: 228)
                        .frame(height: 238)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
        }
    }

    // MARK: KPI strip

    private var kpiStrip: some View {
        HStack(spacing: 10) {
            MetricTile(
                icon: "sun.max.fill",
                label: "Solar",
                value: store.latestKp.map { String(format: "%.2f", $0.kp) } ?? "—",
                detail: store.latestKp.map { "\(store.latestFlare?.classification ?? "Quiet") X-ray · \($0.stormLabel) · \(store.wind.map { "\(Int($0.speedKMS.rounded())) km/s" } ?? "no wind")" } ?? "Awaiting SWPC",
                accent: Brand.solarGold,
                epistemic: .confirmed,
                sparkline: Array(Analysis.kpSeries(store.kp, hours: 48).suffix(24))
            )

            MetricTile(
                icon: "globe.americas.fill",
                label: "Closest NEO",
                value: store.closestApproach?.distanceLabel ?? "—",
                detail: store.closestApproach.map { "\($0.displayName) · \(SpaceFormat.relative($0.date))" } ?? "No approach inside 0.2 AU",
                accent: Brand.neoOrange,
                epistemic: .predicted
            )

            TimelineView(.periodic(from: .now, by: 1)) { context in
                MetricTile(
                    icon: Brand.launchSymbol,
                    label: "Next launch",
                    value: store.nextLaunch.map { SpaceFormat.countdown(to: $0.net, now: context.date) } ?? "—",
                    detail: store.nextLaunch.map { "\($0.provider) · \($0.pad)" } ?? "Launch data standby",
                    accent: Brand.primary,
                    epistemic: .predicted,
                    mono: true
                )
            }
            .frame(maxWidth: .infinity)

            MetricTile(
                icon: "circle.dotted",
                label: "Black holes",
                value: "\(store.blackHolePapersLast7Days)",
                detail: "preprints · last 7 days",
                accent: Brand.preliminaryViolet,
                epistemic: .preliminary
            )

            MetricTile(
                icon: "atom",
                label: "Research",
                value: "\(store.papersLast24Hours)",
                detail: "\(store.papers.count) in feed · last 24 h",
                accent: Brand.researchIndigo,
                epistemic: .preliminary,
                sparkline: researchPulse
            )
        }
    }

    private var researchPulse: [ChartDatum] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        let today = calendar.startOfDay(for: Date())
        return (0..<7).compactMap { offset in
            guard let start = calendar.date(byAdding: .day, value: -(6 - offset), to: today),
                  let end = calendar.date(byAdding: .day, value: 1, to: start) else { return nil }
            let count = store.papers.filter { $0.published >= start && $0.published < end }.count
            return ChartDatum(date: start, value: Double(count))
        }
    }

    // MARK: Live map

    private var mapCard: some View {
        GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "globe.americas")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Brand.primary)
                    Text("Live space map")
                        .font(BrandFont.display(13, weight: .semibold))
                        .foregroundStyle(Brand.onSurface)
                    Spacer()
                    HStack(spacing: 4) {
                        StatusDot(size: 4)
                        Text("LIVE")
                            .font(BrandFont.body(7, weight: .semibold))
                            .tracking(0.7)
                            .foregroundStyle(Brand.secondary)
                    }
                }

                SpaceMapView()

                Spacer(minLength: 0)

                HStack(spacing: 8) {
                    Text("8 planets")
                    Circle().fill(Brand.outlineVariant).frame(width: 2, height: 2)
                    Text("\(store.orbits.count) NEO orbits")
                    Spacer()
                    Text("Tap a body")
                }
                .font(BrandFont.mono(7.5))
                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
            }
        }
    }

    // MARK: Activity

    private var activitySeries: [ChartSeries] {
        Analysis.activitySeries(closeApproaches: store.closeApproaches, papers: store.papers)
    }

    private var activityCard: some View {
        GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Near-Earth & deep-space activity")
                            .font(BrandFont.display(14, weight: .semibold))
                            .foregroundStyle(Brand.onSurface)
                        Text("Daily CNEOS close approaches and arXiv planetary-science preprints.")
                            .font(BrandFont.body(9.5))
                            .foregroundStyle(Brand.onSurfaceVariant)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 6)
                    ChartLegend(series: activitySeries, dimNonConfirmed: store.filter == .confirmed)
                }

                let maxCount = activitySeries.flatMap(\.points).map(\.value).max() ?? 4
                TelemetryChart(
                    series: activitySeries,
                    scale: .linear(min: 0, max: max(maxCount + 1, 4)),
                    height: 140,
                    dimNonConfirmed: store.filter == .confirmed,
                    valueFormatter: { "\(Int($0.rounded()))" }
                )

                HStack(spacing: 8) {
                    Text("JPL CNEOS · arXiv")
                        .font(BrandFont.mono(7.5))
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.65))
                    Spacer()
                    Text("\(store.closeApproaches.count) approaches tracked")
                        .font(BrandFont.mono(7.5))
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.65))
                }
            }
        }
    }

    // MARK: Recent intelligence

    private var recentCard: some View {
        GlassCard(padding: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Recent intelligence")
                        .font(BrandFont.display(13, weight: .semibold))
                        .foregroundStyle(Brand.onSurface)
                    Spacer()
                    Button {
                        store.go(.liveFeed)
                    } label: {
                        HStack(spacing: 3) {
                            Text("View all").font(BrandFont.body(9, weight: .medium))
                            Image(systemName: "chevron.right").font(.system(size: 6, weight: .bold))
                        }
                        .foregroundStyle(Brand.primary)
                    }
                    .buttonStyle(.plain)
                }
                Hairline().opacity(0.6)

                if store.recentItems.isEmpty {
                    EmptyPanel(icon: "dot.radiowaves.left.and.right", title: "First sync in progress", message: "Verified items from NASA, NOAA, JPL and arXiv will appear here.")
                        .frame(maxHeight: .infinity)
                } else {
                    ForEach(store.recentItems.prefix(5)) { item in
                        IntelligenceRow(item: item, showsImage: false, showsSummary: false, dense: true)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }

    // MARK: Watchlist

    private var watchlistCard: some View {
        GlassCard(padding: 12) {
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text("Watchlist")
                        .font(BrandFont.display(13, weight: .semibold))
                        .foregroundStyle(Brand.onSurface)
                    Text("\(store.watchlist.count)")
                        .font(BrandFont.mono(8))
                        .foregroundStyle(Brand.onSurfaceVariant)
                    Spacer()
                    Button {
                        store.go(.watchlist)
                    } label: {
                        HStack(spacing: 3) {
                            Text("Manage").font(BrandFont.body(9, weight: .medium))
                            Image(systemName: "chevron.right").font(.system(size: 6, weight: .bold))
                        }
                        .foregroundStyle(Brand.primary)
                    }
                    .buttonStyle(.plain)
                }

                if store.watchlist.isEmpty {
                    VStack(spacing: 6) {
                        Image(systemName: "bookmark")
                            .font(.system(size: 18, weight: .thin))
                            .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
                        Text("No monitored objects")
                            .font(BrandFont.body(10, weight: .medium))
                            .foregroundStyle(Brand.onSurfaceVariant)
                        Text("Add any object from the feed or inspector.")
                            .font(BrandFont.body(9))
                            .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ForEach(store.watchlist.prefix(4)) { entry in
                        Button {
                            if let item = store.item(for: entry) {
                                store.select(item)
                            } else {
                                store.openURL(entry.sourceURL)
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: entry.kind.icon)
                                    .font(.system(size: 9, weight: .medium))
                                    .foregroundStyle(Brand.primary)
                                    .frame(width: 18, height: 18)
                                    .background(RoundedRectangle(cornerRadius: 5).fill(Brand.primaryContainer.opacity(0.12)))
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(entry.title)
                                        .font(BrandFont.body(9.5, weight: .medium))
                                        .foregroundStyle(Brand.onSurface)
                                        .lineLimit(1)
                                    Text(store.watchStatus(for: entry))
                                        .font(BrandFont.mono(7.5))
                                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.8))
                                        .lineLimit(1)
                                }
                                Spacer()
                                Text(entry.kind.label.uppercased())
                                    .font(BrandFont.body(7.2, weight: .semibold))
                                    .tracking(0.5)
                                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.6))
                            }
                            .padding(.vertical, 3)
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }

    // MARK: Quick access

    private var quickAccessCard: some View {
        GlassCard(padding: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Quick access")
                    .font(BrandFont.display(13, weight: .semibold))
                    .foregroundStyle(Brand.onSurface)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 3), spacing: 5) {
                    quickTile(.blackHoles)
                    quickTile(.threats)
                    quickTile(.missions)
                    quickTile(.research)
                    quickTile(.watchlist)
                    quickTile(.archive)
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func quickTile(_ section: AppSection) -> some View {
        Button {
            store.go(section)
        } label: {
            VStack(spacing: 5) {
                Image(systemName: section.icon)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Brand.primary)
                    .frame(width: 28, height: 28)
                    .background(RoundedRectangle(cornerRadius: 7).fill(Brand.primaryContainer.opacity(0.10)))
                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Brand.primary.opacity(0.18), lineWidth: 0.7))
                Text(shortTitle(section))
                    .font(BrandFont.body(7.5, weight: .medium))
                    .foregroundStyle(Brand.onSurfaceVariant)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 66)
            .background(RoundedRectangle(cornerRadius: 8).fill(Brand.surfaceLowest.opacity(0.35)))
        }
        .buttonStyle(.plain)
        .help(section.subtitle)
    }

    private func shortTitle(_ section: AppSection) -> String {
        switch section {
        case .blackHoles: return "Black holes"
        case .threats: return "Threats"
        case .missions: return "Missions"
        case .research: return "Research"
        case .watchlist: return "Watchlist"
        case .archive: return "Archive"
        default: return section.title
        }
    }

    // MARK: Source health

    private var sourceHealthCard: some View {
        GlassCard(padding: 12) {
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Text("Source health")
                        .font(BrandFont.display(13, weight: .semibold))
                        .foregroundStyle(Brand.onSurface)
                    Spacer()
                    Text("\(store.onlineSourceCount)/\(SourceID.allCases.count)")
                        .font(BrandFont.mono(8))
                        .foregroundStyle(Brand.secondary)
                }

                HStack(spacing: 2) {
                    ForEach(SourceID.allCases) { id in
                        Capsule()
                            .fill(store.status(for: id).state.color.opacity(store.status(for: id).state == .idle ? 0.25 : 0.9))
                            .frame(height: 4)
                    }
                }

                VStack(spacing: 4) {
                    agencyRow("NASA", ids: [.nasaNews])
                    agencyRow("NOAA SWPC", ids: [.swpcKp, .swpcWind, .swpcXray, .swpcScales, .swpcAlerts, .swpcProton])
                    agencyRow("NASA JPL", ids: [.jplCad, .jplSentry, .jplScout, .jplFireball, .jplSbdb])
                    agencyRow("arXiv / TAP", ids: [.arxiv, .arxivBlackHole, .exoplanet])
                    agencyRow("Space Devs / SNAPI", ids: [.launchLibrary, .snapi])
                    agencyRow("LIGO–Virgo–KAGRA", ids: [.gracedb])
                    agencyRow("ESA / ESO", ids: [.esaNews, .esoNews])
                }

                Spacer(minLength: 0)

                Button {
                    store.go(.sources)
                } label: {
                    HStack(spacing: 3) {
                        Text("Feed integrity").font(BrandFont.body(8.5, weight: .medium))
                        Image(systemName: "arrow.up.right").font(.system(size: 6, weight: .bold))
                    }
                    .foregroundStyle(Brand.primary)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func agencyRow(_ name: String, ids: [SourceID]) -> some View {
        let online = ids.filter { store.status(for: $0).state == .online || store.status(for: $0).state == .degraded }.count
        return HStack(spacing: 5) {
            Text(name)
                .font(BrandFont.body(8.5, weight: .medium))
                .foregroundStyle(Brand.onSurfaceVariant)
            Spacer()
            Text("\(online)/\(ids.count)")
                .font(BrandFont.mono(8))
                .foregroundStyle(online == ids.count ? Brand.secondary : Brand.onSurfaceVariant.opacity(0.7))
        }
    }

}

// MARK: - Featured discovery

private struct FeaturedDiscoveryView: View {
    @EnvironmentObject private var store: SpaceZeroStore
    @State private var index = 0

    private var items: [IntelItem] { store.featuredItems }
    private var item: IntelItem? {
        guard !items.isEmpty else { return nil }
        return items[min(index, items.count - 1)]
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            background
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            LinearGradient(
                stops: [
                    .init(color: Brand.surfaceLowest.opacity(0.28), location: 0),
                    .init(color: Brand.surfaceLowest.opacity(0.72), location: 0.48),
                    .init(color: Brand.surfaceLowest.opacity(0.97), location: 1)
                ],
                startPoint: .trailing,
                endPoint: .leading
            )

            LinearGradient(
                colors: [.clear, Brand.surfaceLowest.opacity(0.65)],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(Brand.primary)
                    Text("FEATURED DISCOVERY")
                        .font(BrandFont.body(8, weight: .semibold))
                        .tracking(1.3)
                        .foregroundStyle(Brand.primary)
                    Spacer()
                    if items.count > 1 {
                        HStack(spacing: 4) {
                            pageButton("chevron.left") { index = max(0, index - 1) }
                            Text("\(min(index + 1, items.count)) / \(items.count)")
                                .font(BrandFont.mono(7.5))
                                .foregroundStyle(Brand.onSurfaceVariant)
                            pageButton("chevron.right") { index = min(items.count - 1, index + 1) }
                        }
                    }
                }

                Spacer()

                if let item {
                    HStack(spacing: 6) {
                        DomainTag(item.domain)
                        EpistemicBadge(item.epistemic)
                        if item.isAggregator {
                            TagPill("SECONDARY", color: Brand.tertiary)
                        }
                    }
                    Text(item.title)
                        .font(BrandFont.display(25, weight: .semibold))
                        .foregroundStyle(Brand.onSurface)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: 470, alignment: .leading)
                    Text(item.summary)
                        .font(BrandFont.body(11))
                        .foregroundStyle(Brand.onSurfaceVariant)
                        .lineLimit(2)
                        .frame(maxWidth: 430, alignment: .leading)
                    HStack(spacing: 6) {
                        Text(item.source)
                            .font(BrandFont.mono(8))
                            .foregroundStyle(Brand.onSurfaceVariant)
                        Circle().fill(Brand.outlineVariant).frame(width: 2, height: 2)
                        Text(SpaceFormat.utc(item.published))
                            .font(BrandFont.mono(8))
                            .foregroundStyle(Brand.onSurfaceVariant.opacity(0.8))
                    }
                    HStack(spacing: 7) {
                        PrimaryActionButton("Read report", icon: "arrow.up.right") {
                            store.openURL(item.url ?? item.sourceURL)
                        }
                        SecondaryActionButton(
                            store.isWatched(item.id) ? "Saved" : "Add to watchlist",
                            icon: store.isWatched(item.id) ? "bookmark.fill" : "bookmark"
                        ) {
                            store.toggleWatch(item: item)
                        }
                    }
                    .padding(.top, 2)
                } else {
                    Text("Synchronising intelligence")
                        .font(BrandFont.display(24, weight: .semibold))
                        .foregroundStyle(Brand.onSurface)
                    Text("The featured discovery appears as soon as NASA, ESO or arXiv returns a verified record.")
                        .font(BrandFont.body(11))
                        .foregroundStyle(Brand.onSurfaceVariant)
                        .frame(maxWidth: 380, alignment: .leading)
                }
            }
            .padding(18)
        }
        .clipShape(RoundedRectangle(cornerRadius: Brand.Radius.lg, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Brand.Radius.lg, style: .continuous)
                .strokeBorder(
                    LinearGradient(colors: [Color.white.opacity(0.14), Brand.outlineVariant.opacity(0.3)], startPoint: .top, endPoint: .bottom),
                    lineWidth: 1
                )
        }
        .shadow(color: Color.black.opacity(0.25), radius: 12, y: 5)
        .onChange(of: items.count) { _, count in
            if index >= count { index = max(count - 1, 0) }
        }
    }

    @ViewBuilder
    private var background: some View {
        if let url = item?.imageURL {
            ZStack {
                FeaturedBackdrop(accent: item?.domain.color ?? Brand.primary)
                RemoteImage(
                    url: url,
                    placeholderIcon: item?.domain.icon ?? "sparkles",
                    transparentPlaceholder: true
                )
                .opacity(0.82)
            }
        } else if let hole = Catalog.blackHoles.first {
            AccretionDiskView(spin: 0.68, massSolar: hole.massSolar, distanceParsec: hole.distanceParsec, showsStars: true)
        } else {
            FeaturedBackdrop(accent: Brand.primary)
        }
    }

    private func pageButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(Brand.onSurfaceVariant)
                .frame(width: 18, height: 18)
                .background(Circle().fill(Brand.surface.opacity(0.6)))
                .overlay(Circle().strokeBorder(Brand.outlineVariant.opacity(0.4), lineWidth: 0.7))
        }
        .buttonStyle(.plain)
    }
}
