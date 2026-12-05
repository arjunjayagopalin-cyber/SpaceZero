import SwiftUI

public struct ResearchView: View {
    @EnvironmentObject private var store: SpaceZeroStore
    @State private var topic: ResearchTopic = .all
    @State private var query = ""
    @State private var newestFirst = true

    public init() {}

    private enum ResearchTopic: String, CaseIterable, Identifiable {
        case all = "All"
        case blackHoles = "Black holes"
        case exoplanets = "Exoplanets"
        case cosmology = "Cosmology"
        case highEnergy = "High energy"
        case galaxies = "Galaxies"

        var id: String { rawValue }
    }

    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                metrics
                controls

                HStack(alignment: .top, spacing: 14) {
                    paperList
                        .frame(maxWidth: .infinity)
                    rail
                        .frame(width: 278)
                }
            }
            .padding(20)
        }
    }

    // MARK: Metrics

    private var metrics: some View {
        HStack(spacing: 10) {
            MetricTile(
                icon: "doc.text.fill",
                label: "Preprints · 24 h",
                value: "\(store.papersLast24Hours)",
                detail: "astro-ph submissions",
                accent: Brand.researchIndigo,
                epistemic: .preliminary
            )
            MetricTile(
                icon: "flask.fill",
                label: "Black hole desk",
                value: "\(store.blackHolePapersLast7Days)",
                detail: "preprints · last 7 days",
                accent: Brand.preliminaryViolet,
                epistemic: .preliminary
            )
            MetricTile(
                icon: "globe",
                label: "Known exoplanets",
                value: store.exoplanetCount.map { SpaceFormat.grouped(Double($0), 0) } ?? "—",
                detail: "NASA Exoplanet Archive",
                accent: Brand.secondary,
                epistemic: .confirmed
            )
            MetricTile(
                icon: "clock.arrow.circlepath",
                label: "Papers in feed",
                value: "\(store.papers.count)",
                detail: "latest astro-ph submissions",
                accent: Brand.tertiary,
                epistemic: .confirmed
            )
        }
    }

    // MARK: Controls

    private var controls: some View {
        HStack(spacing: 5) {
            ForEach(ResearchTopic.allCases) { item in
                ChipButton(item.rawValue, selected: topic == item, accent: Brand.researchIndigo) {
                    topic = topic == item ? .all : item
                }
            }
            Spacer(minLength: 8)
            InlineSearchField(text: $query, placeholder: "Search titles and abstracts…", width: 230)
            Button {
                newestFirst.toggle()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: newestFirst ? "arrow.down" : "arrow.up")
                        .font(.system(size: 7, weight: .bold))
                    Text(newestFirst ? "Newest" : "Oldest")
                        .font(BrandFont.body(9, weight: .medium))
                }
                .foregroundStyle(Brand.onSurfaceVariant)
                .padding(.horizontal, 8)
                .frame(height: 28)
                .background(RoundedRectangle(cornerRadius: 8).fill(Brand.surface.opacity(0.5)))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Brand.outlineVariant.opacity(0.4), lineWidth: 0.8))
            }
            .buttonStyle(.plain)
        }
    }

    private var filtered: [Paper] {
        var list = store.papers
        switch topic {
        case .all:
            break
        case .blackHoles:
            list = list.filter { paper in
                let text = (paper.title + " " + paper.summary).lowercased()
                return text.contains("black hole") || text.contains("quasar") || text.contains("agn") || text.contains("event horizon")
            }
        case .exoplanets:
            list = list.filter { paper in
                paper.primaryCategory.hasSuffix(".EP") || (paper.title + " " + paper.summary).lowercased().contains("exoplanet")
            }
        case .cosmology:
            list = list.filter { paper in
                paper.primaryCategory.hasSuffix(".CO") || (paper.title + " " + paper.summary).lowercased().contains("cosmolog")
            }
        case .highEnergy:
            list = list.filter { $0.primaryCategory.hasSuffix(".HE") }
        case .galaxies:
            list = list.filter { $0.primaryCategory.hasSuffix(".GA") }
        }
        if !query.trimmingCharacters(in: .whitespaces).isEmpty {
            let needle = query.lowercased()
            list = list.filter {
                $0.title.lowercased().contains(needle) ||
                $0.summary.lowercased().contains(needle) ||
                $0.authors.joined(separator: " ").lowercased().contains(needle)
            }
        }
        return list.sorted { newestFirst ? $0.published > $1.published : $0.published < $1.published }
    }

    private var paperList: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("\(filtered.count) papers")
                    .font(BrandFont.mono(8.5))
                    .foregroundStyle(Brand.onSurfaceVariant)
                Spacer()
                Text("ARXIV · PRELIMINARY")
                    .font(BrandFont.body(7, weight: .semibold))
                    .tracking(0.8)
                    .foregroundStyle(Brand.preliminaryViolet.opacity(0.7))
            }

            if filtered.isEmpty {
                EmptyPanel(icon: "doc.text.magnifyingglass", title: "No papers match", message: "Try a broader topic or clear the search. arXiv updates on the next sync.")
            } else {
                ForEach(filtered) { paper in
                    PaperCard(paper: paper)
                }
            }
        }
    }

    // MARK: Rail

    private var rail: some View {
        VStack(spacing: 12) {
            pulseCard
            categoryCard
            blackHoleCard
        }
    }

    private var pulseCard: some View {
        let points = dailyPulse
        let total = points.reduce(0) { $0 + Int($1.value) }
        return GlassCard(padding: 12) {
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Text("Research pulse")
                        .font(BrandFont.display(12, weight: .semibold))
                        .foregroundStyle(Brand.onSurface)
                    Spacer()
                    Text("14 DAYS")
                        .font(BrandFont.body(6.8, weight: .semibold))
                        .tracking(0.7)
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.55))
                }
                MiniBars(points: points, color: Brand.researchIndigo)
                    .frame(height: 46)
                HStack {
                    Text("\(total) papers")
                        .font(BrandFont.mono(8.5))
                        .foregroundStyle(Brand.onSurfaceVariant)
                    Spacer()
                    Text("max \(Int(points.map(\.value).max() ?? 0)) / day")
                        .font(BrandFont.mono(7.5))
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.6))
                }
            }
        }
    }

    private var dailyPulse: [ChartDatum] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        let today = calendar.startOfDay(for: Date())
        return (0..<14).compactMap { offset in
            guard let start = calendar.date(byAdding: .day, value: -(13 - offset), to: today),
                  let end = calendar.date(byAdding: .day, value: 1, to: start) else { return nil }
            return ChartDatum(date: start, value: Double(store.papers.filter { $0.published >= start && $0.published < end }.count))
        }
    }

    private var categoryCard: some View {
        let counts = Dictionary(grouping: store.papers, by: \.primaryCategory)
            .map { (key: $0.key, count: $0.value.count) }
            .sorted { $0.count > $1.count }
            .prefix(5)
        let maximum = max(counts.first?.count ?? 1, 1)
        return GlassCard(padding: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Topic distribution")
                    .font(BrandFont.display(12, weight: .semibold))
                    .foregroundStyle(Brand.onSurface)
                if counts.isEmpty {
                    Text("Awaiting arXiv")
                        .font(BrandFont.body(9))
                        .foregroundStyle(Brand.onSurfaceVariant)
                } else {
                    ForEach(Array(counts), id: \.key) { item in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text(item.key)
                                    .font(BrandFont.mono(8))
                                    .foregroundStyle(Brand.onSurfaceVariant)
                                Spacer()
                                Text("\(item.count)")
                                    .font(BrandFont.mono(8))
                                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
                            }
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(Brand.surfaceHigh.opacity(0.6))
                                    Capsule()
                                        .fill(Brand.researchIndigo.opacity(0.7))
                                        .frame(width: max(geo.size.width * CGFloat(item.count) / CGFloat(maximum), 2))
                                }
                            }
                            .frame(height: 3)
                        }
                    }
                }
            }
        }
    }

    private var blackHoleCard: some View {
        GlassCard(padding: 12) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 5) {
                    Image(systemName: "circle.circle")
                        .font(.system(size: 10))
                        .foregroundStyle(Brand.preliminaryViolet)
                    Text("Black hole desk")
                        .font(BrandFont.display(12, weight: .semibold))
                        .foregroundStyle(Brand.onSurface)
                    Spacer()
                }
                Text("\(store.blackHolePapersLast7Days) preprints this week · dynamic mass catalog and accretion physics in the lab.")
                    .font(BrandFont.body(8.5))
                    .foregroundStyle(Brand.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
                if let latest = store.blackHolePapers.first {
                    Button {
                        store.select(paperItem(latest))
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(latest.title)
                                .font(BrandFont.body(9, weight: .medium))
                                .foregroundStyle(Brand.onSurface)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                            Text(SpaceFormat.relative(latest.published))
                                .font(BrandFont.mono(7))
                                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(7)
                        .background(RoundedRectangle(cornerRadius: 7).fill(Brand.preliminaryViolet.opacity(0.07)))
                    }
                    .buttonStyle(.plain)
                }
                Button {
                    store.go(.blackHoles)
                } label: {
                    HStack(spacing: 3) {
                        Text("Open black hole lab")
                            .font(BrandFont.body(8.5, weight: .medium))
                        Image(systemName: "arrow.right")
                            .font(.system(size: 6, weight: .bold))
                    }
                    .foregroundStyle(Brand.primary)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func paperItem(_ paper: Paper) -> IntelItem {
        store.items.first { $0.id == paper.id } ?? IntelItem(
            id: paper.id,
            title: paper.title,
            summary: TextSanitizer.excerpt(paper.summary, limit: 320),
            source: "arXiv · \(paper.primaryCategory)",
            sourceURL: "https://arxiv.org",
            url: paper.url,
            published: paper.published,
            domain: .research,
            epistemic: .preliminary,
            tags: paper.categories,
            metrics: [Metric(label: "Authors", value: paper.authorLine)],
            priority: 38
        )
    }
}

private struct PaperCard: View {
    var paper: Paper
    @EnvironmentObject private var store: SpaceZeroStore
    @State private var expanded = false
    @State private var hovered = false

    private var item: IntelItem {
        store.items.first { $0.id == paper.id } ?? IntelItem(
            id: paper.id,
            title: paper.title,
            summary: TextSanitizer.excerpt(paper.summary, limit: 320),
            source: "arXiv · \(paper.primaryCategory)",
            sourceURL: "https://arxiv.org",
            url: paper.url,
            published: paper.published,
            domain: .research,
            epistemic: .preliminary,
            tags: paper.categories,
            metrics: [Metric(label: "Authors", value: paper.authorLine)],
            priority: 38
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                TagPill(paper.primaryCategory, color: Brand.researchIndigo)
                Text(SpaceFormat.relative(paper.published))
                    .font(BrandFont.mono(7.5))
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
                Spacer()
                EpistemicBadge(.preliminary, compact: true)
            }

            Text(paper.title)
                .font(BrandFont.body(12, weight: .semibold))
                .foregroundStyle(Brand.onSurface)
                .lineLimit(expanded ? nil : 2)
                .fixedSize(horizontal: false, vertical: true)
                .contentShape(Rectangle())
                .onTapGesture { store.select(item) }

            Text(paper.authorLine)
                .font(BrandFont.body(8.5))
                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.8))
                .lineLimit(1)

            Text(paper.summary)
                .font(BrandFont.body(9))
                .foregroundStyle(Brand.onSurfaceVariant)
                .lineLimit(expanded ? nil : 2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 1)

            HStack(spacing: 10) {
                Button(expanded ? "Less" : "Abstract") { expanded.toggle() }
                    .buttonStyle(.plain)
                    .font(BrandFont.body(8.5, weight: .medium))
                    .foregroundStyle(Brand.onSurfaceVariant)
                Button("arXiv") { store.openURL(paper.url) }
                    .buttonStyle(.plain)
                    .font(BrandFont.body(8.5, weight: .medium))
                    .foregroundStyle(Brand.primary)
                if let pdf = paper.pdfURL {
                    Button("PDF") { store.openURL(pdf) }
                        .buttonStyle(.plain)
                        .font(BrandFont.body(8.5, weight: .medium))
                        .foregroundStyle(Brand.primary)
                }
                Button("Inspect") { store.select(item) }
                    .buttonStyle(.plain)
                    .font(BrandFont.body(8.5, weight: .medium))
                    .foregroundStyle(Brand.onSurfaceVariant)
                Spacer()
                Button {
                    store.toggleWatch(item: item)
                } label: {
                    Image(systemName: store.isWatched(item.id) ? "bookmark.fill" : "bookmark")
                        .font(.system(size: 9))
                        .foregroundStyle(store.isWatched(item.id) ? Brand.secondary : Brand.onSurfaceVariant.opacity(0.6))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(hovered ? Brand.surfaceHigh.opacity(0.45) : Brand.surface.opacity(0.36))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(hovered ? Brand.primary.opacity(0.25) : Brand.outlineVariant.opacity(0.3), lineWidth: 0.8)
        )
        .onHover { hovered = $0 }
        .animation(Brand.Motion.state, value: hovered)
    }
}
