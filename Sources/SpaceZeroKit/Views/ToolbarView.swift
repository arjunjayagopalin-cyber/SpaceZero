import SwiftUI

public struct ToolbarView: View {
    @EnvironmentObject private var store: SpaceZeroStore

    public init() {}

    public var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(store.section.title)
                    .font(BrandFont.display(17, weight: .semibold))
                    .foregroundStyle(Brand.onSurface)
                    .lineLimit(1)
                Text(store.section.subtitle)
                    .font(BrandFont.body(10))
                    .foregroundStyle(Brand.onSurfaceVariant)
                    .lineLimit(1)
            }
            .layoutPriority(1)

            Spacer(minLength: 8)

            searchButton

            filterControl

            syncPill

            refreshButton

            IconControl(
                icon: "sidebar.right",
                help: store.showInspector ? "Hide inspector (⌘I)" : "Show inspector (⌘I)",
                active: store.showInspector
            ) {
                store.setInspectorVisible(!store.showInspector)
            }
        }
        .padding(.horizontal, 18)
        .frame(height: 62)
        .background {
            ZStack {
                VisualEffectView(material: .headerView, blendingMode: .behindWindow)
                Brand.surfaceLowest.opacity(0.58)
            }
        }
        .overlay(alignment: .bottom) { Hairline() }
    }

    private var searchButton: some View {
        Button {
            store.searchPresented = true
        } label: {
            HStack(spacing: 7) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Brand.onSurfaceVariant)
                Text("Search objects, missions…")
                    .font(BrandFont.body(10.5))
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.85))
                    .lineLimit(1)
                Spacer(minLength: 4)
                KeyCap("⌘K")
            }
            .padding(.horizontal, 9)
            .frame(width: 218, height: 28)
            .background(RoundedRectangle(cornerRadius: 8).fill(Brand.surface.opacity(0.6)))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Brand.outlineVariant.opacity(0.5), lineWidth: 0.8))
        }
        .buttonStyle(.plain)
        .help("Search SpaceZero (⌘K)")
    }

    private var filterControl: some View {
        HStack(spacing: 1) {
            filterButton("All data", active: store.filter == nil) {
                store.setFilter(nil)
            }
            filterButton("Confirmed", active: store.filter == .confirmed) {
                store.setFilter(.confirmed)
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: 8).fill(Brand.surface.opacity(0.5)))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Brand.outlineVariant.opacity(0.4), lineWidth: 0.8))
        .help("Dim predictions and preliminary findings to focus on confirmed measurements")
    }

    private func filterButton(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(BrandFont.body(9, weight: .medium))
                .foregroundStyle(active ? Brand.onSurface : Brand.onSurfaceVariant.opacity(0.75))
                .padding(.horizontal, 7)
                .frame(height: 22)
                .background(RoundedRectangle(cornerRadius: 6).fill(active ? Brand.surfaceHigh : Color.clear))
        }
        .buttonStyle(.plain)
    }

    private var syncPill: some View {
        Button {
            Task { await store.refresh(force: true, announce: true) }
        } label: {
            HStack(spacing: 6) {
                StatusDot(color: store.isSyncing ? Brand.primary : (store.onlineSourceCount > 0 ? Brand.secondary : Brand.error), size: 5)
                Text(store.isSyncing ? "SYNCING" : (store.onlineSourceCount > 0 ? "LIVE SYNC" : "OFFLINE"))
                    .font(BrandFont.body(8, weight: .semibold))
                    .tracking(0.5)
                    .foregroundStyle(Brand.onSurface.opacity(0.85))
                if let lastSync = store.lastSync, !store.isSyncing {
                    Text(SpaceFormat.utcClock.string(from: lastSync))
                        .font(BrandFont.mono(8))
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.8))
                        .monospacedDigit()
                }
            }
            .padding(.horizontal, 8)
            .frame(height: 28)
            .background(RoundedRectangle(cornerRadius: 8).fill(Brand.surface.opacity(0.5)))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Brand.outlineVariant.opacity(0.4), lineWidth: 0.8))
        }
        .buttonStyle(.plain)
        .help("Refresh all scientific feeds now (⌘R)")
    }

    private var refreshButton: some View {
        Button {
            Task { await store.refresh(force: true, announce: true) }
        } label: {
            Group {
                if store.isSyncing {
                    ProgressView().controlSize(.small).tint(Brand.primary)
                } else {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Brand.onSurfaceVariant)
                }
            }
            .frame(width: 30, height: 30)
            .background(RoundedRectangle(cornerRadius: 8).fill(Brand.surface.opacity(0.45)))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Brand.outlineVariant.opacity(0.45), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(store.isSyncing)
        .help("Refresh feeds (⌘R)")
    }
}
