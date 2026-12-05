import SwiftUI

public struct LiveFeedView: View {
    @EnvironmentObject private var store: SpaceZeroStore
    @State private var domain: Domain?
    @State private var query = ""
    @State private var sort: FeedSort = .recent

    private enum FeedSort: String, CaseIterable {
        case recent = "Newest"
        case priority = "Priority"
    }

    public init() {}

    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            LazyVStack(alignment: .leading, spacing: 12) {
                controls

                if store.items.isEmpty {
                    EmptyPanel(
                        icon: "dot.radiowaves.left.and.right",
                        title: "Awaiting first intelligence",
                        message: "Connect to the internet and refresh. NASA, NOAA, JPL, arXiv and ESO feeds are free and keyless.",
                        actionTitle: "Refresh now"
                    ) {
                        Task { await store.refresh(force: true, announce: true) }
                    }
                } else if filtered.isEmpty {
                    EmptyPanel(icon: "line.3.horizontal.decrease", title: "No matching intelligence", message: "Try another domain or clear the search field.")
                } else {
                    ForEach(grouped, id: \.0) { group in
                        daySection(title: group.0, items: group.1)
                    }
                }

                footer
            }
            .padding(20)
        }
    }

    // MARK: Controls

    private var controls: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 5) {
                ChipButton("All", icon: "square.grid.2x2", selected: domain == nil) {
                    domain = nil
                }
                ForEach([Domain.solar, .neo, .blackHole, .mission, .research, .news]) { item in
                    ChipButton(item.label, icon: item.icon, selected: domain == item, accent: item.color) {
                        domain = domain == item ? nil : item
                    }
                }
                Spacer(minLength: 8)
                InlineSearchField(text: $query, placeholder: "Filter intelligence…", width: 200)
                sortButton
            }

            HStack(spacing: 8) {
                Text("\(filtered.count) items")
                    .font(BrandFont.mono(8.5))
                    .foregroundStyle(Brand.onSurfaceVariant)
                Circle().fill(Brand.outlineVariant).frame(width: 2, height: 2)
                Text("\(store.onlineSourceCount) sources contributing")
                    .font(BrandFont.mono(8.5))
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.8))
                if store.filter == .confirmed {
                    TagPill("Confirmed only", color: Brand.secondary)
                }
                Spacer()
                Text("ALL TIMES UTC")
                    .font(BrandFont.body(7, weight: .semibold))
                    .tracking(0.8)
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.5))
            }
        }
    }

    private var sortButton: some View {
        Button {
            sort = sort == .recent ? .priority : .recent
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "arrow.up.arrow.down")
                    .font(.system(size: 8, weight: .semibold))
                Text(sort.rawValue)
                    .font(BrandFont.body(9, weight: .medium))
            }
            .foregroundStyle(Brand.onSurfaceVariant)
            .padding(.horizontal, 8)
            .frame(height: 28)
            .background(RoundedRectangle(cornerRadius: 8).fill(Brand.surface.opacity(0.5)))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Brand.outlineVariant.opacity(0.4), lineWidth: 0.8))
        }
        .buttonStyle(.plain)
        .help("Sort by publication time or intelligence priority")
    }

    // MARK: Grouping

    private var filtered: [IntelItem] {
        var list = store.items
        if let domain { list = list.filter { $0.domain == domain } }
        if !query.trimmingCharacters(in: .whitespaces).isEmpty {
            let needle = query.lowercased()
            list = list.filter {
                $0.title.lowercased().contains(needle) ||
                $0.summary.lowercased().contains(needle) ||
                $0.source.lowercased().contains(needle) ||
                $0.tags.contains { $0.lowercased().contains(needle) }
            }
        }
        switch sort {
        case .recent:
            return list.sorted { $0.published > $1.published }
        case .priority:
            return list.sorted {
                if $0.priority == $1.priority { return $0.published > $1.published }
                return $0.priority > $1.priority
            }
        }
    }

    private var grouped: [(String, [IntelItem])] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        let today = calendar.startOfDay(for: Date())
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? today

        let past = filtered.filter { $0.published < tomorrow }
        let upcoming = filtered
            .filter { $0.published >= tomorrow }
            .sorted { $0.published < $1.published }

        let buckets = Dictionary(grouping: past) { calendar.startOfDay(for: $0.published) }
        var groups: [(String, [IntelItem])] = buckets.keys.sorted(by: >).map { day in
            (dayTitle(day), (buckets[day] ?? []).sorted {
                if sort == .priority { return $0.priority > $1.priority }
                return $0.published > $1.published
            })
        }
        if !upcoming.isEmpty {
            groups.append(("Upcoming", upcoming))
        }
        return groups
    }

    private func daySection(title: String, items: [IntelItem]) -> some View {
        LazyVStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(title)
                    .font(BrandFont.display(11, weight: .semibold))
                    .foregroundStyle(Brand.onSurface)
                Text("\(items.count)")
                    .font(BrandFont.mono(7.5))
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
                Hairline().opacity(0.6)
            }
            .padding(.top, 4)

            ForEach(items) { item in
                IntelligenceRow(item: item)
            }
        }
    }

    private func dayTitle(_ day: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        let today = calendar.startOfDay(for: Date())
        if day == today { return "Today" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: today), day == yesterday { return "Yesterday" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "EEEE, MMM d"
        return formatter.string(from: day)
    }

    private var footer: some View {
        HStack(spacing: 6) {
            StatusDot(size: 5)
            Text("Every item links to its issuing agency and carries a verification status.")
                .font(BrandFont.body(8.5))
            Spacer()
            Text("ARCHIVE \(store.archiveCount) RECORDS")
                .font(BrandFont.mono(7.5))
        }
        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.55))
        .padding(.top, 6)
    }
}
