import SwiftUI

public struct MissionsView: View {
    @EnvironmentObject private var store: SpaceZeroStore

    public init() {}

    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                hero

                sectionHeader("Launch manifest", detail: "Live from Launch Library 2 · all times UTC", count: store.launches.count)
                if store.launches.isEmpty {
                    EmptyPanel(icon: Brand.launchSymbol, title: "Launch manifest standby", message: "The Space Devs feed returns upcoming orbital launches on the next sync.")
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 10)], spacing: 10) {
                        ForEach(store.launches.prefix(10)) { launch in
                            launchCard(launch)
                        }
                    }
                }

                sectionHeader("Flagship missions", detail: "Curated deep-space and observatory assets", count: Catalog.missions.count)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 248), spacing: 10)], spacing: 10) {
                    ForEach(Catalog.missions) { mission in
                        missionCard(mission)
                    }
                }

                Text("Launch data is provided by The Space Devs under CC BY 4.0. Mission pages link to the operating agency. SpaceZero flags all future launch times as predicted until the provider confirms them.")
                    .font(BrandFont.body(8.5))
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.6))
            }
            .padding(20)
        }
    }

    private func sectionHeader(_ title: String, detail: String, count: Int) -> some View {
        HStack(spacing: 7) {
            Text(title)
                .font(BrandFont.display(15, weight: .semibold))
                .foregroundStyle(Brand.onSurface)
            Text("\(count)")
                .font(BrandFont.mono(8))
                .foregroundStyle(Brand.onSurfaceVariant)
            Text(detail)
                .font(BrandFont.body(9))
                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
            Spacer()
        }
        .padding(.top, 2)
    }

    // MARK: Hero

    @ViewBuilder
    private var hero: some View {
        if let launch = store.nextLaunch {
            ZStack {
                launchBackdrop
                RemoteImage(url: launch.imageURL, placeholderIcon: Brand.launchSymbol, transparentPlaceholder: true)
                    .opacity(0.72)
                LinearGradient(
                    stops: [
                        .init(color: Brand.surfaceLowest.opacity(0.15), location: 0),
                        .init(color: Brand.surfaceLowest.opacity(0.82), location: 0.5),
                        .init(color: Brand.surfaceLowest.opacity(0.98), location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .frame(maxWidth: .infinity)
            .frame(height: 250)
            .overlay(alignment: .bottomLeading) {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 7) {
                        HStack(spacing: 6) {
                            Image(systemName: Brand.launchSymbol)
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(Brand.primary)
                            Text("NEXT ORBITAL LAUNCH")
                                .font(BrandFont.body(8, weight: .semibold))
                                .tracking(1.2)
                                .foregroundStyle(Brand.primary)
                            EpistemicBadge(.predicted)
                        }
                        Text(launch.name)
                            .font(BrandFont.display(24, weight: .semibold))
                            .foregroundStyle(Brand.onSurface)
                            .lineLimit(2)
                        Text("\(launch.provider) · \(launch.vehicle) · \(launch.location)")
                            .font(BrandFont.body(10))
                            .foregroundStyle(Brand.onSurfaceVariant)
                            .lineLimit(1)
                        HStack(spacing: 14) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text("NET")
                                    .font(BrandFont.body(7, weight: .semibold))
                                    .tracking(0.7)
                                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.6))
                                Text(SpaceFormat.utc(launch.net))
                                    .font(BrandFont.mono(9))
                                    .foregroundStyle(Brand.onSurfaceVariant)
                            }
                            VStack(alignment: .leading, spacing: 1) {
                                Text("PAD")
                                    .font(BrandFont.body(7, weight: .semibold))
                                    .tracking(0.7)
                                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.6))
                                Text(launch.pad)
                                    .font(BrandFont.mono(9))
                                    .foregroundStyle(Brand.onSurfaceVariant)
                                    .lineLimit(1)
                            }
                            VStack(alignment: .leading, spacing: 1) {
                                Text("STATUS")
                                    .font(BrandFont.body(7, weight: .semibold))
                                    .tracking(0.7)
                                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.6))
                                Text(launch.status)
                                    .font(BrandFont.mono(9))
                                    .foregroundStyle(launch.statusColor)
                                    .lineLimit(1)
                            }
                        }
                        HStack(spacing: 7) {
                            PrimaryActionButton("Mission page", icon: "arrow.up.right") {
                                store.openURL(launch.url)
                            }
                            SecondaryActionButton(
                                store.isWatched("launch:\(launch.id)") ? "Saved" : "Watch launch",
                                icon: store.isWatched("launch:\(launch.id)") ? "bookmark.fill" : "bookmark"
                            ) {
                                store.toggleWatch(item: launchItem(launch))
                            }
                        }
                        .padding(.top, 2)
                    }
                    Spacer()
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        VStack(alignment: .trailing, spacing: 3) {
                            Text("COUNTDOWN")
                                .font(BrandFont.body(7.5, weight: .semibold))
                                .tracking(1.0)
                                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.6))
                            Text(SpaceFormat.countdown(to: launch.net, now: context.date))
                                .font(BrandFont.mono(23, weight: .medium))
                                .foregroundStyle(Brand.onSurface)
                        }
                    }
                }
                .padding(18)
            }
            .clipShape(RoundedRectangle(cornerRadius: Brand.Radius.lg, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Brand.Radius.lg, style: .continuous).strokeBorder(Brand.outlineVariant.opacity(0.4), lineWidth: 1))
            .shadow(color: Color.black.opacity(0.22), radius: 10, y: 4)
        } else {
            EmptyPanel(icon: Brand.launchSymbol, title: "No upcoming launch in the window", message: "Launch Library 2 returned no future orbital launch. The manifest refreshes with every sync.")
                .frame(height: 180)
                .frame(maxWidth: .infinity)
                .background(RoundedRectangle(cornerRadius: Brand.Radius.lg).fill(Brand.surface.opacity(0.4)))
        }
    }

    private var launchBackdrop: some View {
        ZStack {
            LinearGradient(colors: [Brand.surfaceHigh, Brand.surfaceLowest], startPoint: .topLeading, endPoint: .bottomTrailing)
            ForEach(0..<5) { index in
                Circle()
                    .strokeBorder(Brand.primary.opacity(0.08 + Double(index) * 0.025), lineWidth: 1)
                    .frame(width: CGFloat(180 + index * 90), height: CGFloat(180 + index * 90))
                    .offset(x: 180, y: -10)
            }
            ForEach(0..<28) { index in
                Circle()
                    .fill(Color.white.opacity(index % 4 == 0 ? 0.4 : 0.16))
                    .frame(width: index % 5 == 0 ? 1.8 : 1)
                    .position(x: CGFloat((index * 137) % 900) + 20, y: CGFloat((index * 71) % 230) + 8)
            }
        }
    }

    // MARK: Launch card

    private func launchCard(_ launch: Launch) -> some View {
        let item = launchItem(launch)
        return HStack(spacing: 10) {
            RemoteImage(url: launch.imageURL, placeholderIcon: Brand.launchSymbol)
                .frame(width: 66, height: 66)
                .clipShape(RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Brand.outlineVariant.opacity(0.35), lineWidth: 0.8))

            VStack(alignment: .leading, spacing: 3) {
                Text(launch.name)
                    .font(BrandFont.body(10.5, weight: .semibold))
                    .foregroundStyle(Brand.onSurface)
                    .lineLimit(2)
                Text("\(launch.provider) · \(launch.vehicle)")
                    .font(BrandFont.body(8.5))
                    .foregroundStyle(Brand.onSurfaceVariant)
                    .lineLimit(1)
                HStack(spacing: 5) {
                    Text(SpaceFormat.dayAndMonth(launch.net))
                        .font(BrandFont.mono(8))
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.8))
                    Circle().fill(Brand.outlineVariant).frame(width: 2, height: 2)
                    Text(launch.status)
                        .font(BrandFont.mono(8))
                        .foregroundStyle(launch.statusColor)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 2)

            VStack(alignment: .trailing, spacing: 5) {
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    Text(SpaceFormat.countdown(to: launch.net, now: context.date))
                        .font(BrandFont.mono(8.5, weight: .medium))
                        .foregroundStyle(Brand.primary)
                }
                Button {
                    store.toggleWatch(item: item)
                } label: {
                    Image(systemName: store.isWatched(item.id) ? "bookmark.fill" : "bookmark")
                        .font(.system(size: 10))
                        .foregroundStyle(store.isWatched(item.id) ? Brand.secondary : Brand.onSurfaceVariant.opacity(0.6))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(10)
        .frame(height: 90)
        .background(RoundedRectangle(cornerRadius: 11).fill(Brand.surface.opacity(0.4)))
        .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(Brand.outlineVariant.opacity(0.3), lineWidth: 0.8))
        .contentShape(Rectangle())
        .onTapGesture { store.select(item) }
        .contextMenu {
            Button("Inspect") { store.select(item) }
            Button("Open mission page") { store.openURL(launch.url) }
            Button(store.isWatched(item.id) ? "Remove from watchlist" : "Add to watchlist") {
                store.toggleWatch(item: item)
            }
        }
    }

    private func launchItem(_ launch: Launch) -> IntelItem {
        if let existing = store.items.first(where: { $0.id == "launch:\(launch.id)" }) {
            return existing
        }
        return IntelItem(
            id: "launch:\(launch.id)",
            title: launch.name,
            summary: launch.missionDescription ?? "\(launch.provider) · \(launch.vehicle) · \(launch.location).",
            source: "Launch Library 2 · The Space Devs",
            sourceURL: "https://thespacedevs.com/llapi",
            url: launch.url,
            published: launch.net,
            domain: .mission,
            epistemic: .predicted,
            tags: [launch.provider, launch.vehicle, launch.orbit ?? "Orbit TBD"],
            metrics: [
                Metric(label: "NET", value: SpaceFormat.utc(launch.net)),
                Metric(label: "Pad", value: launch.pad),
                Metric(label: "Orbit", value: launch.orbit ?? "TBD")
            ],
            imageURL: launch.imageURL,
            priority: 72
        )
    }

    // MARK: Mission card

    private func missionCard(_ mission: MissionInfo) -> some View {
        let key = "mission:\(mission.id)"
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "antenna.radiowaves.left.and.right")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Brand.primary)
                    .frame(width: 28, height: 28)
                    .background(RoundedRectangle(cornerRadius: 7).fill(Brand.primaryContainer.opacity(0.11)))
                VStack(alignment: .leading, spacing: 1) {
                    Text(mission.name)
                        .font(BrandFont.body(11, weight: .semibold))
                        .foregroundStyle(Brand.onSurface)
                        .lineLimit(1)
                    Text(mission.agency)
                        .font(BrandFont.body(8))
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.75))
                }
                Spacer()
                EpistemicBadge(.confirmed, compact: true)
            }

            Text(mission.summary)
                .font(BrandFont.body(9))
                .foregroundStyle(Brand.onSurfaceVariant)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)

            HStack(spacing: 6) {
                Text(mission.target)
                    .font(BrandFont.mono(7.5))
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.8))
                    .lineLimit(1)
                Spacer()
                Text(mission.status.uppercased())
                    .font(BrandFont.body(6.5, weight: .semibold))
                    .tracking(0.5)
                    .foregroundStyle(Brand.secondary)
            }

            HStack(spacing: 8) {
                Button("Open") { store.openURL(mission.url) }
                    .buttonStyle(.plain)
                    .font(BrandFont.body(8.5, weight: .medium))
                    .foregroundStyle(Brand.primary)
                Button(store.isWatched(key) ? "Saved" : "Watch") {
                    store.toggleWatch(entry: WatchEntry(
                        key: key,
                        kind: .mission,
                        title: mission.name,
                        subtitle: mission.status,
                        sourceURL: mission.url
                    ))
                }
                .buttonStyle(.plain)
                .font(BrandFont.body(8.5, weight: .medium))
                .foregroundStyle(Brand.onSurfaceVariant)
                Spacer()
                Text(mission.launched)
                    .font(BrandFont.mono(7))
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.5))
            }
        }
        .padding(11)
        .frame(height: 174)
        .background(RoundedRectangle(cornerRadius: 11).fill(Brand.surface.opacity(0.4)))
        .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(Brand.outlineVariant.opacity(0.3), lineWidth: 0.8))
    }
}
