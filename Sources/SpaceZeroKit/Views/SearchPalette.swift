import SwiftUI

private struct PaletteResult: Identifiable {
    var id: String
    var title: String
    var subtitle: String
    var icon: String
    var color: Color
    var kind: String
    var action: () -> Void
}

/// ⌘K command palette. Searches every cached intelligence record, the black-hole
/// catalog and flagship missions, and navigates all sections by keyboard.
public struct SearchPalette: View {
    @EnvironmentObject private var store: SpaceZeroStore
    @State private var query = ""
    @State private var index = 0
    @State private var archiveHits: [IntelItem] = []
    @State private var searchTask: Task<Void, Never>?
    @FocusState private var focused: Bool

    public init() {}

    public var body: some View {
        VStack(spacing: 0) {
            searchHeader
            Hairline()
            resultList
            Hairline()
            footer
        }
        .frame(width: 620)
        .background {
            ZStack {
                VisualEffectView(material: .popover, blendingMode: .behindWindow)
                Brand.surfaceLowest.opacity(0.82)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Brand.primary.opacity(0.22), lineWidth: 1)
        }
        .shadow(color: Color.black.opacity(0.5), radius: 32, y: 18)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { focused = true }
        }
        .onChange(of: query) { _, newValue in
            index = 0
            scheduleArchiveSearch(newValue)
        }
        .onChange(of: results.count) { _, count in
            if index >= count { index = max(count - 1, 0) }
        }
        .onDisappear { searchTask?.cancel() }
    }

    private var searchHeader: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Brand.primary)
            TextField("Search objects, missions, papers, sections…", text: $query)
                .textFieldStyle(.plain)
                .font(BrandFont.body(16))
                .foregroundStyle(Brand.onSurface)
                .focused($focused)
                .onSubmit { activateCurrent() }
                .onKeyPress(.downArrow) { move(1); return .handled }
                .onKeyPress(.upArrow) { move(-1); return .handled }
                .onKeyPress(.escape) {
                    store.searchPresented = false
                    return .handled
                }
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(Brand.onSurfaceVariant)
                }
                .buttonStyle(.plain)
            }
            KeyCap("esc")
        }
        .padding(.horizontal, 16)
        .frame(height: 56)
    }

    private var resultList: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                if results.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "sparkle.magnifyingglass")
                            .font(.system(size: 26, weight: .thin))
                            .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
                        Text("No intelligence matches “\(query)”")
                            .font(BrandFont.body(12, weight: .medium))
                            .foregroundStyle(Brand.onSurfaceVariant)
                        Text("Try an object name, mission, arXiv title or section.")
                            .font(BrandFont.body(9.5))
                            .foregroundStyle(Brand.onSurfaceVariant.opacity(0.65))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 46)
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(results.enumerated()), id: \.element.id) { offset, result in
                            row(result, selected: offset == index)
                                .id(result.id)
                                .onHover { hovering in
                                    if hovering { index = offset }
                                }
                        }
                    }
                    .padding(6)
                }
            }
            .frame(maxHeight: 360)
            .onChange(of: index) { _, newValue in
                guard results.indices.contains(newValue) else { return }
                withAnimation(Brand.Motion.state) {
                    proxy.scrollTo(results[newValue].id, anchor: .center)
                }
            }
        }
    }

    private func row(_ result: PaletteResult, selected: Bool) -> some View {
        Button {
            activate(result)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: result.icon)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(selected ? Brand.primary : result.color)
                    .frame(width: 30, height: 30)
                    .background(RoundedRectangle(cornerRadius: 7).fill((selected ? Brand.primary : result.color).opacity(0.1)))
                VStack(alignment: .leading, spacing: 1) {
                    Text(result.title)
                        .font(BrandFont.body(11.5, weight: selected ? .semibold : .medium))
                        .foregroundStyle(Brand.onSurface)
                        .lineLimit(1)
                    Text(result.subtitle)
                        .font(BrandFont.body(8.5))
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.8))
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Text(result.kind)
                    .font(BrandFont.body(7, weight: .semibold))
                    .tracking(0.7)
                    .foregroundStyle(selected ? Brand.primary : Brand.onSurfaceVariant.opacity(0.55))
                Image(systemName: "return")
                    .font(.system(size: 8, weight: .medium))
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(selected ? 0.8 : 0))
                    .frame(width: 14)
            }
            .padding(.horizontal, 9)
            .frame(height: 44)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Brand.primaryContainer.opacity(0.16))
                }
            }
            .overlay(alignment: .leading) {
                if selected {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Brand.primary)
                        .frame(width: 2, height: 20)
                        .padding(.leading, 2)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var footer: some View {
        HStack(spacing: 12) {
            hint("↑↓", "Navigate")
            hint("↵", "Open")
            hint("esc", "Close")
            Spacer()
            Text("SPACEZERO COMMAND")
                .font(BrandFont.body(7, weight: .semibold))
                .tracking(1.2)
                .foregroundStyle(Brand.primary.opacity(0.65))
            Text("\(results.count) results")
                .font(BrandFont.mono(7.5))
                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.55))
        }
        .padding(.horizontal, 14)
        .frame(height: 34)
        .background(Brand.surfaceLowest.opacity(0.4))
    }

    private func hint(_ key: String, _ label: String) -> some View {
        HStack(spacing: 4) {
            KeyCap(key)
            Text(label)
                .font(BrandFont.body(8))
                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
        }
    }

    // MARK: Results

    private var results: [PaletteResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return quickResults
        }
        let needle = trimmed.lowercased()
        var output: [PaletteResult] = []

        let itemMatches = store.allItems.filter { item in
            item.title.lowercased().contains(needle) ||
            item.summary.lowercased().contains(needle) ||
            item.source.lowercased().contains(needle) ||
            item.tags.contains { $0.lowercased().contains(needle) }
        }
        .sorted {
            if $0.priority == $1.priority { return $0.published > $1.published }
            return $0.priority > $1.priority
        }
        .prefix(10)

        // FTS5/BM25 archive hits come first; the in-memory feed adds current
        // records and avoids a round trip for the freshest items. Deduplicate
        // by data id, not by row id, because the same story can appear in both.
        var seenIDs: Set<String> = []
        for item in archiveHits + Array(itemMatches) where seenIDs.insert(item.id).inserted {
            output.append(PaletteResult(
                id: "item:\(item.id)",
                title: item.title,
                subtitle: "\(item.source) · \(item.publicationYear.map(String.init) ?? SpaceFormat.relative(item.published))",
                icon: item.domain.icon,
                color: item.domain.color,
                kind: item.domain.label.uppercased()
            ) {
                store.select(item)
            })
        }

        for hole in Catalog.blackHoles where hole.name.lowercased().contains(needle) || hole.kind.lowercased().contains(needle) {
            output.append(PaletteResult(
                id: "hole:\(hole.id)",
                title: hole.name,
                subtitle: "\(hole.kind) · \(hole.massLabel) · \(hole.distanceLabel)",
                icon: "circle.circle",
                color: Brand.preliminaryViolet,
                kind: "BLACK HOLE"
            ) {
                store.go(.blackHoles)
                if let item = Catalog.blackHoleItems().first(where: { $0.id == "bh:\(hole.id)" }) {
                    store.select(item)
                }
            })
        }

        for mission in Catalog.missions where mission.name.lowercased().contains(needle) || mission.target.lowercased().contains(needle) {
            output.append(PaletteResult(
                id: "mission:\(mission.id)",
                title: mission.name,
                subtitle: "\(mission.agency) · \(mission.target) · \(mission.status)",
                icon: "antenna.radiowaves.left.and.right",
                color: Brand.primary,
                kind: "MISSION"
            ) {
                store.go(.missions)
            })
        }

        return Array(output.prefix(12))
    }

    private func scheduleArchiveSearch(_ raw: String) {
        searchTask?.cancel()
        archiveHits = []
        let term = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return }
        searchTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 180_000_000)
            guard !Task.isCancelled else { return }
            let hits = await store.searchArchive(term, limit: 30)
            guard !Task.isCancelled,
                  query.trimmingCharacters(in: .whitespacesAndNewlines) == term else { return }
            archiveHits = hits
        }
    }

    private var quickResults: [PaletteResult] {
        var output: [PaletteResult] = AppSection.allCases.map { section in
            PaletteResult(
                id: "section:\(section.rawValue)",
                title: section.title,
                subtitle: section.subtitle,
                icon: section.icon,
                color: Brand.primary,
                kind: "NAVIGATE"
            ) {
                store.go(section)
            }
        }
        output.append(contentsOf: Catalog.blackHoles.prefix(3).map { hole in
            PaletteResult(
                id: "quick:\(hole.id)",
                title: hole.name,
                subtitle: "\(hole.kind) · \(hole.massLabel)",
                icon: "circle.circle",
                color: Brand.preliminaryViolet,
                kind: "BLACK HOLE"
            ) {
                store.go(.blackHoles)
                if let item = Catalog.blackHoleItems().first(where: { $0.id == "bh:\(hole.id)" }) {
                    store.select(item)
                }
            }
        })
        return Array(output.prefix(12))
    }

    private func move(_ delta: Int) {
        guard !results.isEmpty else { return }
        index = (index + delta + results.count) % results.count
    }

    private func activateCurrent() {
        guard results.indices.contains(index) else { return }
        activate(results[index])
    }

    private func activate(_ result: PaletteResult) {
        store.searchPresented = false
        result.action()
    }
}
