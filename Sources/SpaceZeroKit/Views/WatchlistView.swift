import SwiftUI

public struct WatchlistView: View {
    @EnvironmentObject private var store: SpaceZeroStore
    @State private var topicDraft = ""

    public init() {}

    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                header
                topicsCard

                if store.watchlist.isEmpty {
                    VStack(spacing: 18) {
                        EmptyPanel(
                            icon: "bookmark",
                            title: "No monitored objects",
                            message: "Add objects, launches, papers or black holes from any feed or the inspector. The watchlist is stored locally in the SpaceZero archive.",
                            actionTitle: "Browse the live feed"
                        ) {
                            store.go(.liveFeed)
                        }
                        .padding(.top, 18)

                        suggestions
                    }
                } else {
                    ForEach(WatchKind.allCases) { kind in
                        let entries = store.watchlist.filter { $0.kind == kind }
                        if !entries.isEmpty {
                            section(kind: kind, entries: entries)
                        }
                    }
                }

                Text("Watchlist entries resolve against the latest live data whenever the source is online. Nothing is shared or synced.")
                    .font(BrandFont.body(8.5))
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.6))
            }
            .padding(20)
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            MetricTile(
                icon: "bookmark.fill",
                label: "Monitored",
                value: "\(store.watchlist.count)",
                detail: "local watchlist entries",
                accent: Brand.secondary,
                epistemic: .confirmed
            )
            MetricTile(
                icon: "circle.dotted",
                label: "Objects",
                value: "\(store.watchlist.filter { $0.kind == .object || $0.kind == .blackHole }.count)",
                detail: "NEOs and black holes",
                accent: Brand.neoOrange,
                epistemic: .confirmed
            )
            MetricTile(
                icon: Brand.launchSymbol,
                label: "Missions",
                value: "\(store.watchlist.filter { $0.kind == .mission }.count)",
                detail: "launches and spacecraft",
                accent: Brand.primary,
                epistemic: .predicted
            )
            MetricTile(
                icon: "doc.text",
                label: "Research",
                value: "\(store.watchlist.filter { $0.kind == .paper }.count)",
                detail: "preprints saved",
                accent: Brand.preliminaryViolet,
                epistemic: .preliminary
            )
            Spacer(minLength: 0)
            SecondaryActionButton("Export archive", icon: "square.and.arrow.up") {
                Task { await store.exportArchive() }
            }
        }
    }

    private var topicsCard: some View {
        GlassCard(padding: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "tag")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(Brand.primary)
                    Text("Watch topics")
                        .font(BrandFont.display(12, weight: .semibold))
                        .foregroundStyle(Brand.onSurface)
                    Text("\(store.settings.watchTopics.count)")
                        .font(BrandFont.mono(7.5))
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.65))
                    Spacer()
                    Text("DETERMINISTIC MATCH · LOCAL ALERTS")
                        .font(BrandFont.body(6.8, weight: .semibold))
                        .tracking(0.7)
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.55))
                }
                Text("A topic raises the priority of any new record that mentions it and can fire an in-app / macOS alert. Matching is case-insensitive phrase containment on the title and summary.")
                    .font(BrandFont.body(8.5))
                    .foregroundStyle(Brand.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 7) {
                    TextField("Add a topic, e.g. Europa Clipper", text: $topicDraft)
                        .textFieldStyle(.plain)
                        .font(BrandFont.body(10))
                        .foregroundStyle(Brand.onSurface)
                        .padding(.horizontal, 9)
                        .frame(height: 28)
                        .background(RoundedRectangle(cornerRadius: 7).fill(Brand.surfaceLowest.opacity(0.65)))
                        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Brand.outlineVariant.opacity(0.4), lineWidth: 0.8))
                        .onSubmit(addTopic)
                    Button("Add") { addTopic() }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(topicDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                if store.settings.watchTopics.isEmpty {
                    Text("No topic watches yet. Object-level watches below still resolve against the latest feeds.")
                        .font(BrandFont.body(8.5))
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.65))
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 6)], alignment: .leading, spacing: 6) {
                        ForEach(store.settings.watchTopics, id: \.self) { topic in
                            HStack(spacing: 5) {
                                Image(systemName: "number")
                                    .font(.system(size: 7, weight: .bold))
                                    .foregroundStyle(Brand.primary)
                                Text(topic)
                                    .font(BrandFont.body(9, weight: .medium))
                                    .foregroundStyle(Brand.onSurface)
                                    .lineLimit(1)
                                Spacer(minLength: 2)
                                Button {
                                    store.removeWatchTopic(topic)
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 7, weight: .bold))
                                        .foregroundStyle(Brand.onSurfaceVariant)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 8)
                            .frame(height: 24)
                            .background(Capsule().fill(Brand.primaryContainer.opacity(0.1)))
                            .overlay(Capsule().strokeBorder(Brand.primary.opacity(0.22), lineWidth: 0.7))
                        }
                    }
                }
            }
        }
    }

    private func addTopic() {
        let trimmed = topicDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        store.addWatchTopic(trimmed)
        topicDraft = ""
    }

    private var suggestions: some View {
        let items = Array(Catalog.blackHoleItems().prefix(3))
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("Suggested targets")
                    .font(BrandFont.display(12, weight: .semibold))
                    .foregroundStyle(Brand.onSurface)
                Spacer()
                Text("CONFIRMED OBJECTS")
                    .font(BrandFont.body(7, weight: .semibold))
                    .tracking(0.8)
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.55))
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 9)], spacing: 9) {
                ForEach(items) { item in
                    HStack(spacing: 8) {
                        Image(systemName: "circle.circle")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Brand.preliminaryViolet)
                            .frame(width: 28, height: 28)
                            .background(RoundedRectangle(cornerRadius: 7).fill(Brand.preliminaryViolet.opacity(0.10)))
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.title)
                                .font(BrandFont.body(10, weight: .semibold))
                                .foregroundStyle(Brand.onSurface)
                                .lineLimit(1)
                            Text(item.metrics.first.map { "\($0.label): \($0.value)" } ?? item.source)
                                .font(BrandFont.mono(7.5))
                                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.8))
                                .lineLimit(1)
                        }
                        Spacer(minLength: 2)
                        Button {
                            store.toggleWatch(item: item)
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: "plus")
                                    .font(.system(size: 7, weight: .bold))
                                Text("Monitor")
                                    .font(BrandFont.body(8, weight: .medium))
                            }
                            .foregroundStyle(Brand.primary)
                            .padding(.horizontal, 7)
                            .frame(height: 22)
                            .background(Capsule().fill(Brand.primaryContainer.opacity(0.12)))
                            .overlay(Capsule().strokeBorder(Brand.primary.opacity(0.25), lineWidth: 0.7))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(9)
                    .background(RoundedRectangle(cornerRadius: 9).fill(Brand.surface.opacity(0.38)))
                    .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Brand.outlineVariant.opacity(0.28), lineWidth: 0.8))
                }
            }
        }
    }

    private func section(kind: WatchKind, entries: [WatchEntry]) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Image(systemName: kind.icon)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(Brand.primary)
                Text(kind.label.uppercased())
                    .font(BrandFont.body(8, weight: .semibold))
                    .tracking(1.0)
                    .foregroundStyle(Brand.onSurfaceVariant)
                Text("\(entries.count)")
                    .font(BrandFont.mono(7.5))
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.6))
                Hairline().opacity(0.5)
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 10)], spacing: 10) {
                ForEach(entries) { entry in
                    WatchCard(entry: entry)
                }
            }
        }
    }
}

private struct WatchCard: View {
    var entry: WatchEntry
    @EnvironmentObject private var store: SpaceZeroStore
    @State private var hovered = false

    private var item: IntelItem? { store.item(for: entry) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: entry.kind.icon)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Brand.primary)
                    .frame(width: 26, height: 26)
                    .background(RoundedRectangle(cornerRadius: 7).fill(Brand.primaryContainer.opacity(0.12)))
                VStack(alignment: .leading, spacing: 1) {
                    Text(entry.title)
                        .font(BrandFont.body(11, weight: .semibold))
                        .foregroundStyle(Brand.onSurface)
                        .lineLimit(2)
                    Text(entry.kind.label)
                        .font(BrandFont.body(8))
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.75))
                }
                Spacer(minLength: 2)
                if let item {
                    EpistemicBadge(item.epistemic, compact: true)
                }
            }

            HStack(spacing: 6) {
                StatusDot(color: item == nil ? Brand.outline : Brand.secondary, size: 5)
                Text(store.watchStatus(for: entry))
                    .font(BrandFont.mono(8.5))
                    .foregroundStyle(Brand.onSurfaceVariant)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }

            HStack(spacing: 6) {
                if let item {
                    Button("Inspect") { store.select(item) }
                        .buttonStyle(.plain)
                        .font(BrandFont.body(8.5, weight: .medium))
                        .foregroundStyle(Brand.primary)
                }
                if let url = entry.sourceURL {
                    Button("Source") { store.openURL(url) }
                        .buttonStyle(.plain)
                        .font(BrandFont.body(8.5, weight: .medium))
                        .foregroundStyle(Brand.onSurfaceVariant)
                }
                Spacer()
                Text("ADDED \(SpaceFormat.relative(entry.added).uppercased())")
                    .font(BrandFont.mono(7))
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.55))
                Button {
                    store.removeWatch(entry: entry)
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(Brand.onSurfaceVariant)
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(Brand.surfaceHigh.opacity(0.6)))
                }
                .buttonStyle(.plain)
                .help("Remove from watchlist")
            }
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(hovered ? Brand.surfaceHigh.opacity(0.5) : Brand.surface.opacity(0.4))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(hovered ? Brand.primary.opacity(0.3) : Brand.outlineVariant.opacity(0.32), lineWidth: 0.8)
        )
        .onHover { hovered = $0 }
        .animation(Brand.Motion.state, value: hovered)
        .contextMenu {
            if let item { Button("Inspect") { store.select(item) } }
            Button("Remove from watchlist") { store.removeWatch(entry: entry) }
        }
    }
}
