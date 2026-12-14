import SwiftUI
import AppKit

/// The menu-bar companion: a compact status readout that keeps SpaceZero useful
/// while the main window is closed. It does not add a second poller; it reads the
/// same store that the background scheduler maintains.
public struct MenuBarView: View {
    @EnvironmentObject private var store: SpaceZeroStore
    @Environment(\.openWindow) private var openWindow

    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            header

            if let alert = store.alerts.first {
                latestAlert(alert)
            } else {
                Text("No active alerts. Thresholds are evaluated locally after every sync.")
                    .font(BrandFont.body(9))
                    .foregroundStyle(Brand.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let launch = store.nextLaunch {
                nextLaunch(launch)
            }

            if let approach = store.closestApproach {
                closestApproach(approach)
            }

            Hairline()

            HStack(spacing: 7) {
                Button {
                    open(.overview)
                } label: {
                    Label("Dashboard", systemImage: "square.grid.2x2")
                        .font(BrandFont.body(9.5, weight: .medium))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Brand.primaryContainer)

                Button {
                    open(.alerts)
                } label: {
                    Label("Alerts", systemImage: "bell")
                        .font(BrandFont.body(9.5, weight: .medium))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
            .controlSize(.small)

            HStack(spacing: 6) {
                Button {
                    Task { await store.refresh(force: true, announce: true) }
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                        .font(BrandFont.body(8.5, weight: .medium))
                }
                .buttonStyle(.plain)
                .foregroundStyle(Brand.primary)
                .disabled(store.isSyncing)

                Spacer()

                Text(store.lastSync.map { SpaceFormat.relative($0) } ?? "never synced")
                    .font(BrandFont.mono(7.5))
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.65))

                Button("Quit") { NSApp.terminate(nil) }
                    .buttonStyle(.plain)
                    .font(BrandFont.body(8.5, weight: .medium))
                    .foregroundStyle(Brand.onSurfaceVariant)
            }
        }
        .padding(13)
        .frame(width: 330)
        .background(Brand.surfaceLowest)
    }

    private var header: some View {
        HStack(spacing: 9) {
            LogoMark(size: 26)
            VStack(alignment: .leading, spacing: 0) {
                (Text("Space").foregroundColor(Brand.onSurface) + Text("Zero").foregroundColor(Brand.primary))
                    .font(BrandFont.display(13, weight: .semibold))
                Text(store.isOffline ? "OFFLINE · LOCAL ARCHIVE" : "\(store.onlineSourceCount)/\(SourceID.allCases.count) FEEDS · LOCAL ONLY")
                    .font(BrandFont.body(6.8, weight: .semibold))
                    .tracking(0.7)
                    .foregroundStyle(store.isOffline ? Brand.tertiary : Brand.onSurfaceVariant.opacity(0.75))
            }
            Spacer()
            if !store.unseenAlerts.isEmpty {
                Text("\(store.unseenAlerts.count)")
                    .font(BrandFont.mono(9, weight: .medium))
                    .foregroundStyle(Brand.onPrimaryContainer)
                    .padding(.horizontal, 6)
                    .frame(minWidth: 20, minHeight: 18)
                    .background(Capsule().fill(Brand.primaryContainer))
            }
        }
    }

    private func latestAlert(_ alert: SpaceAlert) -> some View {
        Button {
            openAlert(alert)
        } label: {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: alert.severity.icon)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(alert.severity.color)
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(alert.severity.color.opacity(0.1)))
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(alert.severity.label.uppercased())
                            .font(BrandFont.body(6.8, weight: .semibold))
                            .tracking(0.6)
                            .foregroundStyle(alert.severity.color)
                        Text(SpaceFormat.relative(alert.issued))
                            .font(BrandFont.mono(7))
                            .foregroundStyle(Brand.onSurfaceVariant.opacity(0.65))
                    }
                    Text(alert.title)
                        .font(BrandFont.body(10, weight: .semibold))
                        .foregroundStyle(Brand.onSurface)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Text(alert.source)
                        .font(BrandFont.mono(7))
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.75))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 9).fill(alert.severity.color.opacity(0.055)))
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(alert.severity.color.opacity(0.22), lineWidth: 0.8))
        }
        .buttonStyle(.plain)
    }

    private func nextLaunch(_ launch: Launch) -> some View {
        Button {
            store.go(.missions)
            if let item = store.items.first(where: { $0.id == "launch:\(launch.id)" }) {
                store.select(item)
            }
            activateWindow()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: Brand.launchSymbol)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Brand.primary)
                    .frame(width: 22)
                VStack(alignment: .leading, spacing: 1) {
                    Text(launch.name)
                        .font(BrandFont.body(9.5, weight: .medium))
                        .foregroundStyle(Brand.onSurface)
                        .lineLimit(1)
                    Text("\(launch.provider) · \(launch.status)")
                        .font(BrandFont.mono(7))
                        .foregroundStyle(Brand.onSurfaceVariant)
                        .lineLimit(1)
                }
                Spacer()
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(SpaceFormat.countdown(to: launch.net, now: context.date))
                        .font(BrandFont.mono(9, weight: .medium))
                        .foregroundStyle(Brand.primary)
                        .monospacedDigit()
                }
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
    }

    private func closestApproach(_ approach: CloseApproach) -> some View {
        Button {
            store.go(.threats)
            if let item = store.items.first(where: { $0.id == "neo:\(approach.id)" }) {
                store.select(item)
            }
            activateWindow()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "globe.americas")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Brand.neoOrange)
                    .frame(width: 22)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Closest approach · \(approach.displayName)")
                        .font(BrandFont.body(9, weight: .medium))
                        .foregroundStyle(Brand.onSurface)
                        .lineLimit(1)
                    Text(SpaceFormat.relative(approach.date))
                        .font(BrandFont.mono(7))
                        .foregroundStyle(Brand.onSurfaceVariant)
                }
                Spacer()
                Text(approach.distanceLabel)
                    .font(BrandFont.mono(8.5, weight: .medium))
                    .foregroundStyle(Brand.neoOrange)
            }
            .padding(.vertical, 3)
        }
        .buttonStyle(.plain)
    }

    private func openAlert(_ alert: SpaceAlert) {
        store.openAlert(alert.id)
        open(store.section)
    }

    private func open(_ section: AppSection) {
        store.go(section)
        activateWindow()
    }

    private func activateWindow() {
        NSApp.activate(ignoringOtherApps: true)
        openWindow(id: "main")
    }
}
