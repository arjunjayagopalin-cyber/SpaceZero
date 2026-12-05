import SwiftUI

public struct SidebarView: View {
    @EnvironmentObject private var store: SpaceZeroStore

    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear.frame(height: 26)

            brand
                .padding(.horizontal, 4)
                .padding(.bottom, 22)

            VStack(alignment: .leading, spacing: 18) {
                ForEach(AppSection.Group.allCases) { group in
                    navGroup(group)
                }
            }

            Spacer(minLength: 18)

            telemetryFooter
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 12)
        .frame(width: Brand.sidebarWidth)
        .frame(maxHeight: .infinity)
        .background {
            ZStack {
                VisualEffectView(material: .sidebar, blendingMode: .behindWindow)
                Brand.surfaceLowest.opacity(0.42)
            }
        }
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(Brand.outlineVariant.opacity(0.35))
                .frame(width: 1)
        }
    }

    private var brand: some View {
        HStack(spacing: 10) {
            LogoMark(size: 32)
            VStack(alignment: .leading, spacing: 1) {
                (Text("Space").foregroundColor(Brand.onSurface) + Text("Zero").foregroundColor(Brand.primary))
                    .font(BrandFont.display(16, weight: .semibold))
                Text("SPACE INTELLIGENCE")
                    .font(BrandFont.body(7, weight: .semibold))
                    .tracking(1.4)
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.8))
            }
            Spacer(minLength: 0)
        }
    }

    private func navGroup(_ group: AppSection.Group) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(group.rawValue.uppercased())
                .font(BrandFont.body(7.5, weight: .semibold))
                .tracking(1.1)
                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.65))
                .padding(.horizontal, 8)

            ForEach(group.sections) { section in
                navRow(section)
            }
        }
    }

    private func navRow(_ section: AppSection) -> some View {
        let selected = store.section == section
        let badge: Int? = {
            switch section {
            case .alerts: return store.unseenAlerts.count
            case .watchlist: return store.watchlist.count
            default: return nil
            }
        }()

        return Button {
            store.go(section)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: section.icon)
                    .font(.system(size: 11, weight: .medium))
                    .frame(width: 16)
                    .foregroundStyle(selected ? Brand.primary : Brand.onSurfaceVariant.opacity(0.8))
                Text(section.title)
                    .font(BrandFont.body(11, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? Brand.onSurface : Brand.onSurfaceVariant)
                    .lineLimit(1)
                Spacer(minLength: 4)
                if let badge, badge > 0 {
                    Text("\(min(badge, 99))")
                        .font(BrandFont.body(8, weight: .semibold))
                        .foregroundStyle(section == .alerts ? Brand.onPrimaryContainer : Brand.onSecondary)
                        .padding(.horizontal, 5)
                        .frame(minWidth: 16, minHeight: 15)
                        .background(Capsule().fill(section == .alerts ? Brand.primaryContainer : Brand.secondaryContainer.opacity(0.9)))
                        .monospacedDigit()
                } else if let shortcut = section.shortcut {
                    KeyCap("⌘\(shortcut)")
                }
            }
            .padding(.horizontal, 8)
            .frame(height: 31)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Brand.primaryContainer.opacity(0.15))
                }
            }
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Brand.primary.opacity(0.3), lineWidth: 0.8)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(section.title), \(section.subtitle)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var telemetryFooter: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                StatusDot(color: store.isSyncing ? Brand.primary : (store.onlineSourceCount > 0 ? Brand.secondary : Brand.error))
                Text("\(store.onlineSourceCount) / \(SourceID.allCases.count) feeds nominal")
                    .font(BrandFont.body(9, weight: .semibold))
                    .foregroundStyle(Brand.onSurface)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if store.isSyncing {
                    ProgressView().controlSize(.mini).tint(Brand.primary)
                }
            }

            Text(store.lastSync.map { "Sync \(SpaceFormat.utc($0))" } ?? "Awaiting first sync")
                .font(BrandFont.mono(7.5))
                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.8))
                .lineLimit(1)

            Button {
                store.go(.sources)
            } label: {
                HStack(spacing: 4) {
                    Text("Source health")
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 6, weight: .bold))
                }
                .font(BrandFont.body(8, weight: .medium))
                .foregroundStyle(Brand.primary.opacity(0.9))
            }
            .buttonStyle(.plain)
        }
        .padding(9)
        .background {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Brand.surface.opacity(0.55))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(Brand.outlineVariant.opacity(0.35), lineWidth: 0.8)
        }
    }
}
