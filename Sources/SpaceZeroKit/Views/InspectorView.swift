import SwiftUI

public struct InspectorView: View {
    @EnvironmentObject private var store: SpaceZeroStore

    public init() {}

    public var body: some View {
        VStack(spacing: 0) {
            ScrollView(.vertical, showsIndicators: false) {
                if let item = store.selected {
                    detail(item)
                        .padding(14)
                } else {
                    noSelection
                        .padding(14)
                }
            }

            Hairline()

            actionArea
                .padding(14)
                .background(Brand.surfaceLowest.opacity(0.35))
        }
        .frame(width: Brand.inspectorWidth)
        .frame(maxHeight: .infinity)
        .background {
            ZStack {
                Brand.surfaceLowest.opacity(0.70)
                VisualEffectView(material: .sidebar, blendingMode: .behindWindow)
            }
        }
        .overlay(alignment: .leading) {
            Rectangle().fill(Brand.outlineVariant.opacity(0.35)).frame(width: 1)
        }
    }

    // MARK: Detail

    private func detail(_ item: IntelItem) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("INSPECTOR")
                    .font(BrandFont.body(7.5, weight: .semibold))
                    .tracking(1.2)
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.65))
                Spacer()
                IconControl(icon: "xmark", help: "Close inspector") {
                    store.setInspectorVisible(false)
                }
            }

            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .top, spacing: 8) {
                    Text(item.title)
                        .font(BrandFont.display(17, weight: .semibold))
                        .foregroundStyle(Brand.onSurface)
                        .lineLimit(3)
                    Spacer(minLength: 0)
                    EpistemicBadge(item.epistemic)
                }
                HStack(spacing: 6) {
                    Menu {
                        ForEach(Domain.allCases) { domain in
                            Button {
                                store.setDomainOverride(domain, for: item)
                            } label: {
                                if domain == item.domain {
                                    Label(domain.label, systemImage: "checkmark")
                                } else {
                                    Text(domain.label)
                                }
                            }
                        }
                        if store.hasDomainOverride(item.id) {
                            Divider()
                            Button("Use detected domain") {
                                store.clearDomainOverride(for: item)
                            }
                        }
                    } label: {
                        HStack(spacing: 3) {
                            DomainTag(item.domain)
                            Image(systemName: "chevron.down")
                                .font(.system(size: 5, weight: .bold))
                                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.6))
                        }
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .help("Re-tag this record. The override is stored in your local archive.")
                    Text(item.source)
                        .font(BrandFont.mono(8.5))
                        .foregroundStyle(Brand.onSurfaceVariant)
                        .lineLimit(1)
                }
                Text(item.summary)
                    .font(BrandFont.body(11))
                    .foregroundStyle(Brand.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }

            if item.domain == .mission, let launch = store.launches.first(where: { "launch:\($0.id)" == item.id }) {
                launchCard(launch)
            }

            if let hole = Catalog.blackHoles.first(where: { "bh:\($0.id)" == item.id }) {
                blackHoleCard(hole)
            }

            if item.id.hasPrefix("planet:") {
                planetCard(item)
            }

            metricsCard(item)
            provenanceCard(item)
            if let reason = item.reason {
                whyCard(reason)
            }
            relatedCard(item)
            if item.domain == .research || item.epistemic == .preliminary {
                citationCard(item)
            }
            if item.domain == .blackHole || item.tags.contains(where: { $0.lowercased().contains("black hole") }) {
                imageryCard(item)
            }
            verificationCard(item)
        }
    }

    private func provenanceCard(_ item: IntelItem) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Text("PROVENANCE")
                    .font(BrandFont.body(7.5, weight: .semibold))
                    .tracking(1.0)
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
                Spacer()
                if item.isAggregator {
                    TagPill("SECONDARY", color: Brand.tertiary)
                }
            }
            InfoRow(label: "Source", value: item.source)
            InfoRow(label: "Publisher", value: item.sourceHost)
            InfoRow(
                label: "Published",
                value: item.publicationYear.map { "\($0) · year only" } ?? SpaceFormat.utc(item.published)
            )
            InfoRow(
                label: "Fetched",
                value: item.fetchedAt.map { SpaceFormat.utc($0) } ?? "This session"
            )
            if let also = item.alsoReportedBy, !also.isEmpty {
                InfoRow(label: "Also reported by", value: also.joined(separator: " · "))
            }
            if let hash = item.payloadHash {
                InfoRow(label: "Payload SHA-256", value: String(hash.prefix(16)) + "…")
            }
            if store.hasDomainOverride(item.id) {
                InfoRow(label: "Curation", value: "User domain override")
            }
            InfoRow(label: "Record ID", value: String(item.id.prefix(42)))
        }
        .padding(11)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Brand.surfaceLowest.opacity(0.55))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Brand.outlineVariant.opacity(0.35), lineWidth: 0.8)
        }
    }

    private func whyCard(_ reason: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Image(systemName: "questionmark.circle")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(Brand.primary)
                Text("WHY THIS RANKS HERE")
                    .font(BrandFont.body(7.5, weight: .semibold))
                    .tracking(1.0)
                    .foregroundStyle(Brand.primary)
            }
            Text(reason)
                .font(BrandFont.body(9.5))
                .foregroundStyle(Brand.onSurfaceVariant)
                .fixedSize(horizontal: false, vertical: true)
            Text("Deterministic gazetteer, source-channel prior and recency. No model inferred this placement.")
                .font(BrandFont.body(7.8))
                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.6))
        }
        .padding(11)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Brand.primaryContainer.opacity(0.06))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Brand.primary.opacity(0.2), lineWidth: 0.8)
        }
    }

    @ViewBuilder
    private func relatedCard(_ item: IntelItem) -> some View {
        let related = store.relatedItems(for: item)
        if !related.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Text("RELATED INTELLIGENCE")
                    .font(BrandFont.body(7.5, weight: .semibold))
                    .tracking(1.0)
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
                    .padding(.bottom, 7)
                ForEach(Array(related.enumerated()), id: \.element.id) { index, entry in
                    if index > 0 { Hairline().opacity(0.45) }
                    Button {
                        store.select(entry)
                    } label: {
                        HStack(alignment: .top, spacing: 7) {
                            Image(systemName: entry.domain.icon)
                                .font(.system(size: 8, weight: .semibold))
                                .foregroundStyle(entry.domain.color)
                                .frame(width: 16, height: 16)
                                .background(RoundedRectangle(cornerRadius: 4).fill(entry.domain.color.opacity(0.1)))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.title)
                                    .font(BrandFont.body(9.5, weight: .medium))
                                    .foregroundStyle(Brand.onSurface)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                                Text("\(entry.source) · \(SpaceFormat.relative(entry.published))")
                                    .font(BrandFont.mono(7.2))
                                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 5)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(11)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Brand.surfaceLowest.opacity(0.5))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Brand.outlineVariant.opacity(0.3), lineWidth: 0.8)
            }
        }
    }

    private func citationCard(_ item: IntelItem) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("CITATION ENRICHMENT")
                .font(BrandFont.body(7.5, weight: .semibold))
                .tracking(1.0)
                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
            if let record = store.citation(for: item.id) {
                InfoRow(label: "DOI", value: record.doi)
                if !record.container.isEmpty { InfoRow(label: "Journal", value: record.container) }
                InfoRow(label: "Crossref", value: record.citationLabel)
                SecondaryActionButton("Open DOI", icon: "arrow.up.right") {
                    store.openURL("https://doi.org/\(record.doi)")
                }
            } else {
                Text("Resolve a DOI and citation count on demand. No request is made until you ask.")
                    .font(BrandFont.body(8.8))
                    .foregroundStyle(Brand.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
                SecondaryActionButton("Enrich via Crossref", icon: "magnifyingglass") {
                    Task { await store.enrichCitation(for: item) }
                }
            }
        }
        .padding(11)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Brand.researchIndigo.opacity(0.05))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Brand.researchIndigo.opacity(0.2), lineWidth: 0.8)
        }
    }

    private func imageryCard(_ item: IntelItem) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("NASA IMAGE LIBRARY")
                .font(BrandFont.body(7.5, weight: .semibold))
                .tracking(1.0)
                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
            if let record = store.imagery(for: item.id) {
                RemoteImage(url: record.imageURL, contentMode: .fill, placeholderIcon: "photo")
                    .frame(height: 116)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                Text(record.title)
                    .font(BrandFont.body(8.5))
                    .foregroundStyle(Brand.onSurfaceVariant)
                    .lineLimit(2)
                HStack {
                    Text("\(record.center) · NASA") 
                        .font(BrandFont.mono(7.2))
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.65))
                    Spacer()
                    Button("Open image") { store.openURL(record.pageURL) }
                        .buttonStyle(.plain)
                        .font(BrandFont.body(8, weight: .medium))
                        .foregroundStyle(Brand.primary)
                }
            } else {
                Text("Imagery is fetched lazily from images.nasa.gov, only when you ask.")
                    .font(BrandFont.body(8.8))
                    .foregroundStyle(Brand.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
                SecondaryActionButton("Load NASA imagery", icon: "photo") {
                    Task { await store.loadImagery(for: item) }
                }
            }
        }
        .padding(11)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Brand.surfaceLowest.opacity(0.5))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Brand.outlineVariant.opacity(0.3), lineWidth: 0.8)
        }
    }

    private func metricsCard(_ item: IntelItem) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("TELEMETRY")
                .font(BrandFont.body(7.5, weight: .semibold))
                .tracking(1.0)
                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))

            if item.metrics.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: item.domain.icon).font(.system(size: 10)).foregroundStyle(item.accent)
                    Text("No numeric fields published for this record.")
                        .font(BrandFont.body(10))
                        .foregroundStyle(Brand.onSurfaceVariant)
                }
            } else {
                VStack(spacing: 8) {
                    ForEach(Array(item.metrics.enumerated()), id: \.element.id) { index, metric in
                        if index > 0 { Hairline().opacity(0.5) }
                        InfoRow(label: metric.label, value: metric.value)
                    }
                }
            }
        }
        .padding(11)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Brand.surfaceLowest.opacity(0.55))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Brand.outlineVariant.opacity(0.35), lineWidth: 0.8)
        }
    }

    private func verificationCard(_ item: IntelItem) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Image(systemName: item.epistemic.icon)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(item.epistemic.color)
                Text(item.epistemic.label)
                    .font(BrandFont.body(10, weight: .semibold))
                    .foregroundStyle(item.epistemic.color)
                Spacer()
                Text(item.publicationYear.map { "\($0) · YEAR ONLY" } ?? SpaceFormat.utc(item.published).uppercased())
                    .font(BrandFont.mono(7.5))
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.75))
            }
            Text(item.epistemic.explanation)
                .font(BrandFont.body(9.5))
                .foregroundStyle(Brand.onSurfaceVariant)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 4) {
                Image(systemName: "link").font(.system(size: 7))
                Text(item.sourceHost)
                    .font(BrandFont.mono(8))
                    .lineLimit(1)
            }
            .foregroundStyle(Brand.primary.opacity(0.85))
        }
        .padding(11)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(item.epistemic.color.opacity(0.055))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(item.epistemic.color.opacity(0.2), lineWidth: 0.8)
        }
    }

    private func launchCard(_ launch: Launch) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("MISSION CLOCK")
                    .font(BrandFont.body(7.5, weight: .semibold))
                    .tracking(1.0)
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
                Spacer()
                Text(launch.status)
                    .font(BrandFont.body(8.5, weight: .medium))
                    .foregroundStyle(launch.statusColor)
            }
            TimelineView(.periodic(from: .now, by: 1)) { context in
                Text(SpaceFormat.countdown(to: launch.net, now: context.date))
                    .font(BrandFont.mono(21, weight: .medium))
                    .foregroundStyle(Brand.primary)
                    .monospacedDigit()
                    .contentTransition(.numericText(countsDown: true))
            }
            InfoRow(label: "NET", value: SpaceFormat.utc(launch.net))
            InfoRow(label: "Vehicle", value: launch.vehicle)
            InfoRow(label: "Pad", value: launch.pad)
            InfoRow(label: "Location", value: launch.location)
            if let orbit = launch.orbit { InfoRow(label: "Target orbit", value: orbit) }
            if let probability = launch.probability { InfoRow(label: "Launch probability", value: "\(probability)%") }
        }
        .padding(11)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Brand.primaryContainer.opacity(0.09))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Brand.primary.opacity(0.25), lineWidth: 0.8)
        }
    }

    private func blackHoleCard(_ hole: BlackHole) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("EVENT HORIZON")
                    .font(BrandFont.body(7.5, weight: .semibold))
                    .tracking(1.0)
                    .foregroundStyle(Brand.preliminaryViolet.opacity(0.9))
                Spacer()
                Text(hole.kind)
                    .font(BrandFont.body(8.5, weight: .medium))
                    .foregroundStyle(Brand.preliminaryViolet)
            }
            HStack(alignment: .firstTextBaseline) {
                Text(hole.shadowValue)
                    .font(BrandFont.display(26, weight: .semibold))
                    .foregroundStyle(Brand.onSurface)
                Text("μas shadow Ø · derived")
                    .font(BrandFont.mono(9))
                    .foregroundStyle(Brand.onSurfaceVariant)
                Spacer()
            }
            InfoRow(label: "Mass", value: hole.massLabel)
            InfoRow(label: "Distance", value: hole.distanceLabel)
            InfoRow(label: "Method", value: hole.method)
            SecondaryActionButton("Open black hole lab", icon: "circle.dotted") {
                store.go(.blackHoles)
            }
            .padding(.top, 2)
        }
        .padding(11)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Brand.preliminaryViolet.opacity(0.07))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Brand.preliminaryViolet.opacity(0.25), lineWidth: 0.8)
        }
    }

    private func planetCard(_ item: IntelItem) -> some View {
        let name = item.id.replacingOccurrences(of: "planet:", with: "")
        let position = Astronomy.planetaryPositions().first { $0.name == name }
        return VStack(alignment: .leading, spacing: 8) {
            Text("LIVE EPHEMERIS")
                .font(BrandFont.body(7.5, weight: .semibold))
                .tracking(1.0)
                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
            if let position {
                InfoRow(label: "Heliocentric distance", value: String(format: "%.4f AU", position.distanceAU))
                InfoRow(label: "Ecliptic longitude", value: String(format: "%.2f°", position.longitudeDeg))
                InfoRow(label: "Light time", value: String(format: "%.1f min", Astronomy.lightTravelMinutes(distanceAU: position.distanceAU)))
            }
            Text("Computed now from JPL approximate Keplerian elements. Positions update every minute.")
                .font(BrandFont.body(9))
                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.8))
        }
        .padding(11)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Brand.secondary.opacity(0.05))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Brand.secondary.opacity(0.2), lineWidth: 0.8)
        }
    }

    // MARK: Actions

    @ViewBuilder
    private var actionArea: some View {
        if let item = store.selected {
            VStack(spacing: 7) {
                PrimaryActionButton("Open source", icon: "arrow.up.right") {
                    store.openURL(item.url ?? item.sourceURL)
                }
                HStack(spacing: 7) {
                    SecondaryActionButton(
                        store.isWatched(item.id) ? "In watchlist" : "Add to watchlist",
                        icon: store.isWatched(item.id) ? "bookmark.fill" : "bookmark"
                    ) {
                        store.toggleWatch(item: item)
                    }
                    Spacer(minLength: 0)
                    IconControl(icon: "square.and.arrow.up", help: "Export record as JSON") {
                        store.exportItem(item)
                    }
                    IconControl(icon: "doc.on.doc", help: "Copy citation") {
                        store.copyCitation(for: item)
                    }
                }
            }
        } else {
            Text("Select any object, launch or paper to inspect its verified source.")
                .font(BrandFont.body(9.5))
                .foregroundStyle(Brand.onSurfaceVariant)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: Empty

    private var noSelection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("INSPECTOR")
                    .font(BrandFont.body(7.5, weight: .semibold))
                    .tracking(1.2)
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.65))
                Spacer()
                IconControl(icon: "xmark", help: "Hide inspector") {
                    store.setInspectorVisible(false)
                }
            }
            VStack(spacing: 8) {
                Image(systemName: "scope")
                    .font(.system(size: 24, weight: .thin))
                    .foregroundStyle(Brand.primary.opacity(0.8))
                Text("No object selected")
                    .font(BrandFont.display(15, weight: .semibold))
                    .foregroundStyle(Brand.onSurface)
                Text("Choose an object on the map, a feed item, or a launch to read its source and telemetry.")
                    .font(BrandFont.body(10))
                    .foregroundStyle(Brand.onSurfaceVariant)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 20)
            .padding(.bottom, 8)

            Hairline()

            Text("SOURCE HEALTH")
                .font(BrandFont.body(7.5, weight: .semibold))
                .tracking(1.0)
                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
            ForEach(SourceID.allCases.prefix(7)) { id in
                HStack(spacing: 6) {
                    StatusDot(color: store.status(for: id).state.color, size: 5)
                    Text(Catalog.source(id).name)
                        .font(BrandFont.body(9.5))
                        .foregroundStyle(Brand.onSurfaceVariant)
                    Spacer()
                    Text(store.status(for: id).state.label)
                        .font(BrandFont.mono(8))
                        .foregroundStyle(store.status(for: id).state.color.opacity(0.85))
                }
            }
        }
    }
}
