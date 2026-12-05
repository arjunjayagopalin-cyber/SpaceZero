import SwiftUI

public struct IntelligenceRow: View {
    public var item: IntelItem
    public var showsImage: Bool
    public var showsSummary: Bool
    public var dense: Bool

    @EnvironmentObject private var store: SpaceZeroStore
    @State private var hovered = false

    public init(item: IntelItem, showsImage: Bool = true, showsSummary: Bool = true, dense: Bool = false) {
        self.item = item
        self.showsImage = showsImage
        self.showsSummary = showsSummary
        self.dense = dense
    }

    public var body: some View {
        Button {
            store.select(item)
        } label: {
            HStack(alignment: .top, spacing: 10) {
                if showsImage {
                    thumbnail
                } else {
                    iconTile
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(item.title)
                            .font(BrandFont.body(dense ? 11.5 : 12, weight: .semibold))
                            .foregroundStyle(Brand.onSurface)
                            .lineLimit(dense ? 1 : 2)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 4)
                        EpistemicBadge(item.epistemic, compact: true)
                    }

                    HStack(spacing: 6) {
                        DomainTag(item.domain)
                        Text(item.source)
                            .font(BrandFont.mono(8.5))
                            .foregroundStyle(Brand.onSurfaceVariant.opacity(0.9))
                            .lineLimit(1)
                        Circle().fill(Brand.outlineVariant).frame(width: 2, height: 2)
                        Text(item.publicationYear.map(String.init) ?? SpaceFormat.relative(item.published))
                            .font(BrandFont.mono(8.5))
                            .foregroundStyle(Brand.onSurfaceVariant.opacity(0.75))
                    }

                    if showsSummary && !dense {
                        Text(item.summary)
                            .font(BrandFont.body(10.5))
                            .foregroundStyle(Brand.onSurfaceVariant)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if !dense && !item.metrics.isEmpty {
                        MetricChips(item.metrics, limit: 2)
                    }
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(hovered ? Brand.surfaceHigh.opacity(0.55) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(hovered ? Brand.outlineVariant.opacity(0.5) : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .animation(Brand.Motion.state, value: hovered)
        .opacity(store.isDimmed(item.epistemic) ? 0.38 : 1)
        .contextMenu {
            Button("Inspect") { store.select(item) }
            Button(store.isWatched(item.id) ? "Remove from watchlist" : "Add to watchlist") {
                store.toggleWatch(item: item)
            }
            if let url = item.url {
                Button("Open source") { store.openURL(url) }
            }
            Button("Copy citation") { store.copyCitation(for: item) }
            Button("Export record…") { store.exportItem(item) }
        }
        .accessibilityLabel("\(item.title). \(item.source). \(item.epistemic.label).")
    }

    private var thumbnail: some View {
        Group {
            if let imageURL = item.imageURL {
                RemoteImage(url: imageURL, placeholderIcon: item.domain.icon)
                    .frame(width: dense ? 34 : 46, height: dense ? 34 : 46)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Brand.outlineVariant.opacity(0.45), lineWidth: 0.8))
            } else {
                iconTile
            }
        }
    }

    private var iconTile: some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(item.accent.opacity(0.12))
            .frame(width: dense ? 34 : 40, height: dense ? 34 : 40)
            .overlay(
                Image(systemName: item.domain.icon)
                    .font(.system(size: dense ? 12 : 14, weight: .medium))
                    .foregroundStyle(item.accent)
            )
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(item.accent.opacity(0.22), lineWidth: 0.8))
    }
}

public struct WatchButton: View {
    public var entry: WatchEntry
    @EnvironmentObject private var store: SpaceZeroStore

    public init(entry: WatchEntry) {
        self.entry = entry
    }

    public var body: some View {
        Button {
            store.toggleWatch(entry: entry)
        } label: {
            Image(systemName: store.isWatched(entry.key) ? "bookmark.fill" : "bookmark")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(store.isWatched(entry.key) ? Brand.secondary : Brand.onSurfaceVariant)
                .frame(width: 26, height: 26)
                .background(Circle().fill(Brand.surfaceHigh.opacity(0.5)))
                .overlay(Circle().strokeBorder(Brand.outlineVariant.opacity(0.4), lineWidth: 0.7))
        }
        .buttonStyle(.plain)
        .help(store.isWatched(entry.key) ? "Remove from watchlist" : "Add to watchlist")
    }
}
