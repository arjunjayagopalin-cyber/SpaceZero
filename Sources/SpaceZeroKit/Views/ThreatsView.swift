import SwiftUI

public struct ThreatsView: View {
    @EnvironmentObject private var store: SpaceZeroStore
    @State private var closeOnly = false
    @State private var sortByDistance = false
    @State private var showAll = false

    public init() {}

    private var upcomingApproaches: [CloseApproach] {
        var list = store.closeApproaches.filter { $0.date >= Date().addingTimeInterval(-3600) }
        if closeOnly { list = list.filter { $0.isClosePass } }
        if sortByDistance {
            list.sort { $0.distanceAU < $1.distanceAU }
        } else {
            list.sort { $0.date < $1.date }
        }
        return list
    }

    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                scaleRow

                HStack(alignment: .top, spacing: 14) {
                    kpCard
                    xrayCard
                }

                neoTable

                HStack(alignment: .top, spacing: 14) {
                    scoutCard
                        .frame(maxWidth: .infinity)
                    fireballCard
                        .frame(maxWidth: .infinity)
                }

                HStack(alignment: .top, spacing: 14) {
                    sentryCard
                        .frame(maxWidth: .infinity)
                    advisoryCard
                        .frame(width: 340)
                }
            }
            .padding(20)
        }
    }

    // MARK: Scales

    private var scaleRow: some View {
        HStack(spacing: 10) {
            scaleTile("R", title: "Radio blackouts", level: store.scales?.radioBlackouts, color: Brand.tertiary)
            scaleTile("S", title: "Solar radiation", level: store.scales?.solarRadiation, color: Brand.solarGold)
            scaleTile("G", title: "Geomagnetic", level: store.scales?.geomagnetic, color: Brand.neoOrange)
            windTile
            MetricTile(
                icon: "globe.americas.fill",
                label: "Close passes",
                value: "\(store.closeApproaches.filter { $0.isClosePass }.count)",
                detail: "inside 0.05 AU",
                accent: Brand.neoOrange,
                epistemic: .predicted
            )
        }
    }

    private func scaleTile(_ letter: String, title: String, level: ScaleLevel?, color: Color) -> some View {
        let active = (level?.value ?? 0) > 0
        return HStack(spacing: 9) {
            Text("\(letter)\(level?.value ?? 0)")
                .font(BrandFont.display(19, weight: .semibold))
                .foregroundStyle(active ? color : Brand.onSurfaceVariant.opacity(0.65))
                .frame(width: 42, height: 40)
                .background(RoundedRectangle(cornerRadius: 8).fill((active ? color : Brand.outlineVariant).opacity(0.1)))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder((active ? color : Brand.outlineVariant).opacity(0.25), lineWidth: 0.8))
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(BrandFont.body(8.5, weight: .medium))
                    .foregroundStyle(Brand.onSurfaceVariant)
                Text(level?.shortLabel ?? "No data")
                    .font(BrandFont.body(10, weight: .semibold))
                    .foregroundStyle(active ? color : Brand.onSurface)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(9)
        .frame(maxWidth: .infinity)
        .frame(height: 60)
        .background(RoundedRectangle(cornerRadius: 11).fill(Brand.surface.opacity(0.5)))
        .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(Brand.outlineVariant.opacity(0.33), lineWidth: 0.8))
    }

    private var windTile: some View {
        HStack(spacing: 9) {
            Image(systemName: "wind")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Brand.primary)
                .frame(width: 42, height: 40)
                .background(RoundedRectangle(cornerRadius: 8).fill(Brand.primaryContainer.opacity(0.1)))
            VStack(alignment: .leading, spacing: 1) {
                Text("Solar wind")
                    .font(BrandFont.body(8.5, weight: .medium))
                    .foregroundStyle(Brand.onSurfaceVariant)
                Text(store.wind.map { "\(Int($0.speedKMS.rounded())) km/s" } ?? "—")
                    .font(BrandFont.mono(11, weight: .medium))
                    .foregroundStyle(Brand.onSurface)
                Text(store.wind?.bzGSM.map { String(format: "Bz %.1f nT", $0) } ?? "Bz —")
                    .font(BrandFont.mono(7))
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.8))
            }
            Spacer(minLength: 0)
        }
        .padding(9)
        .frame(maxWidth: .infinity)
        .frame(height: 60)
        .background(RoundedRectangle(cornerRadius: 11).fill(Brand.surface.opacity(0.5)))
        .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(Brand.outlineVariant.opacity(0.33), lineWidth: 0.8))
    }

    // MARK: Charts

    private var kpCard: some View {
        let series = [ChartSeries(
            id: "kp",
            name: "Planetary K index",
            color: Brand.solarGold,
            style: .filled,
            points: Analysis.kpSeries(store.kp, hours: 168),
            unit: "Kp"
        )]
        return GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Geomagnetic activity")
                            .font(BrandFont.display(13, weight: .semibold))
                            .foregroundStyle(Brand.onSurface)
                        Text("NOAA SWPC planetary K index · 7 days")
                            .font(BrandFont.body(9))
                            .foregroundStyle(Brand.onSurfaceVariant)
                    }
                    Spacer()
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(store.latestKp.map { String(format: "%.2f", $0.kp) } ?? "—")
                            .font(BrandFont.display(20, weight: .semibold))
                            .foregroundStyle(Brand.onSurface)
                        Text(store.latestKp?.stormLabel ?? "No sample")
                            .font(BrandFont.body(9, weight: .medium))
                            .foregroundStyle(Brand.solarGold)
                    }
                }
                TelemetryChart(
                    series: series,
                    scale: .linear(min: 0, max: 9),
                    height: 156,
                    dimNonConfirmed: store.filter == .confirmed,
                    valueFormatter: { String(format: "%.0f", $0) }
                )
                HStack(spacing: 6) {
                    Text("G1")
                    Text("G2")
                    Text("G3")
                    Spacer()
                    Text("CONFIRMED · NOAA")
                }
                .font(BrandFont.mono(7))
                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.55))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 252)
    }

    private var xrayCard: some View {
        let points = Analysis.xraySeries(store.xray, hours: 24, bucketMinutes: 10)
        let series = [ChartSeries(
            id: "xray",
            name: "GOES X-ray",
            color: Brand.tertiary,
            style: .solid,
            points: points,
            unit: "W/m²"
        )]
        let maxFlux = max(points.map(\.value).max() ?? 1e-5, 1e-4) * 2
        return GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Solar X-ray flux")
                            .font(BrandFont.display(13, weight: .semibold))
                            .foregroundStyle(Brand.onSurface)
                        Text("GOES 0.1–0.8 nm · 24 hours · log scale")
                            .font(BrandFont.body(9))
                            .foregroundStyle(Brand.onSurfaceVariant)
                    }
                    Spacer()
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(store.latestFlare?.classification ?? "—")
                            .font(BrandFont.display(20, weight: .semibold))
                            .foregroundStyle(store.latestFlare?.isMajor == true ? Brand.tertiary : Brand.onSurface)
                        Text("latest flare")
                            .font(BrandFont.body(9, weight: .medium))
                            .foregroundStyle(Brand.onSurfaceVariant)
                    }
                }
                TelemetryChart(
                    series: series,
                    scale: .log(min: 1e-8, max: maxFlux),
                    height: 156,
                    dimNonConfirmed: store.filter == .confirmed,
                    valueFormatter: { String(format: "%.0e", $0) }
                )
                HStack(spacing: 6) {
                    Text("A · B · C · M · X")
                    Spacer()
                    Text("DERIVED FROM GOES FLUX")
                }
                .font(BrandFont.mono(7))
                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.55))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 252)
    }

    // MARK: NEO table

    private var neoTable: some View {
        GlassCard(padding: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text("Near-Earth close approaches")
                        .font(BrandFont.display(13, weight: .semibold))
                        .foregroundStyle(Brand.onSurface)
                    Text("\(upcomingApproaches.count)")
                        .font(BrandFont.mono(8))
                        .foregroundStyle(Brand.onSurfaceVariant)
                    EpistemicBadge(.predicted)
                    Spacer()
                    ChipButton("All passes", selected: !closeOnly) { closeOnly = false }
                    ChipButton("< 0.05 AU", selected: closeOnly, accent: Brand.neoOrange) { closeOnly = true }
                    Button {
                        sortByDistance.toggle()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.up.arrow.down").font(.system(size: 7, weight: .bold))
                            Text(sortByDistance ? "Distance" : "Date").font(BrandFont.body(9, weight: .medium))
                        }
                        .foregroundStyle(Brand.onSurfaceVariant)
                        .padding(.horizontal, 7)
                        .frame(height: 24)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Brand.surfaceHigh.opacity(0.4)))
                    }
                    .buttonStyle(.plain)
                }

                HStack(spacing: 8) {
                    Text("OBJECT").frame(maxWidth: .infinity, alignment: .leading)
                    Text("CLOSE APPROACH (UTC)").frame(width: 130, alignment: .leading)
                    Text("DISTANCE").frame(width: 82, alignment: .trailing)
                    Text("LD").frame(width: 46, alignment: .trailing)
                    Text("V REL").frame(width: 56, alignment: .trailing)
                    Text("Ø EST.").frame(width: 58, alignment: .trailing)
                    Color.clear.frame(width: 22)
                }
                .font(BrandFont.body(7.4, weight: .semibold))
                .tracking(0.5)
                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.55))
                .padding(.horizontal, 7)

                HStack(spacing: 6) {
                    Text("PREDICTED EPHEMERIS")
                    Spacer()
                    Text("NASA JPL CNEOS · ALL ROWS PREDICTED")
                }
                .font(BrandFont.mono(7))
                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.55))
                .padding(.horizontal, 7)

                Hairline().opacity(0.5)

                if upcomingApproaches.isEmpty {
                    EmptyPanel(icon: "globe.americas", title: "No approaches in the window", message: "CNEOS returned no close approaches inside 0.2 AU for the next 60 days.")
                } else {
                    ForEach(Array(upcomingApproaches.prefix(showAll ? upcomingApproaches.count : 12))) { approach in
                        neoRow(approach)
                    }
                    if upcomingApproaches.count > 12 {
                        HStack {
                            Spacer()
                            Button(showAll ? "Show fewer" : "Show all \(upcomingApproaches.count) approaches") {
                                showAll.toggle()
                            }
                            .buttonStyle(.plain)
                            .font(BrandFont.body(8.5, weight: .medium))
                            .foregroundStyle(Brand.primary)
                            Spacer()
                        }
                        .padding(.top, 3)
                    }
                }
            }
        }
    }

    private func neoRow(_ approach: CloseApproach) -> some View {
        let item = store.items.first { $0.id == "neo:\(approach.id)" } ?? Analysis.approachItem(approach)
        return HStack(spacing: 8) {
            HStack(spacing: 5) {
                StatusDot(color: approach.isClosePass ? Brand.error : Brand.neoOrange, size: 4)
                Text(approach.displayName)
                    .font(BrandFont.body(9.5, weight: .medium))
                    .foregroundStyle(Brand.onSurface)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(SpaceFormat.utcTimestamp.string(from: approach.date))
                .font(BrandFont.mono(8.5))
                .foregroundStyle(Brand.onSurfaceVariant)
                .frame(width: 130, alignment: .leading)

            Text(String(format: "%.4f AU", approach.distanceAU))
                .font(BrandFont.mono(8.5, weight: .medium))
                .foregroundStyle(approach.isClosePass ? Brand.neoOrange : Brand.onSurface)
                .frame(width: 82, alignment: .trailing)

            Text(String(format: "%.2f", approach.lunarDistance))
                .font(BrandFont.mono(8.5))
                .foregroundStyle(Brand.onSurfaceVariant)
                .frame(width: 46, alignment: .trailing)

            Text(String(format: "%.1f", approach.relativeVelocityKMS))
                .font(BrandFont.mono(8.5))
                .foregroundStyle(Brand.onSurfaceVariant)
                .frame(width: 56, alignment: .trailing)

            Text(approach.estimatedDiameterKM.map { String(format: "%.0f m", $0 * 1000) } ?? "—")
                .font(BrandFont.mono(8.5))
                .foregroundStyle(Brand.onSurfaceVariant)
                .frame(width: 58, alignment: .trailing)

            Button {
                store.toggleWatch(item: item)
            } label: {
                Image(systemName: store.isWatched(item.id) ? "bookmark.fill" : "bookmark")
                    .font(.system(size: 8, weight: .medium))
                    .foregroundStyle(store.isWatched(item.id) ? Brand.secondary : Brand.onSurfaceVariant.opacity(0.6))
                    .frame(width: 22, height: 20)
            }
            .buttonStyle(.plain)
            .help(store.isWatched(item.id) ? "Remove from watchlist" : "Add to watchlist")
        }
        .padding(.horizontal, 7)
        .frame(height: 29)
        .background(RoundedRectangle(cornerRadius: 6).fill(Color.clear))
        .contentShape(Rectangle())
        .onTapGesture { store.select(item) }
        .opacity(store.isDimmed(item.epistemic) ? 0.45 : 1)
    }

    // MARK: Scout

    private var scoutCard: some View {
        let objects = store.scoutObjects
            .sorted { ($0.moidAU ?? 1) < ($1.moidAU ?? 1) }
            .prefix(7)
        return GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass.circle")
                        .font(.system(size: 11))
                        .foregroundStyle(Brand.tertiary)
                    Text("Scout · new candidates")
                        .font(BrandFont.display(13, weight: .semibold))
                        .foregroundStyle(Brand.onSurface)
                    EpistemicBadge(.preliminary)
                    Spacer()
                    Text("NASA JPL")
                        .font(BrandFont.body(7, weight: .semibold))
                        .tracking(0.7)
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.55))
                }
                Text("Recently discovered objects with Scout's own MOID and arc assessment. Preliminary orbits are not impact predictions.")
                    .font(BrandFont.body(8.5))
                    .foregroundStyle(Brand.onSurfaceVariant)
                    .lineLimit(2)

                HStack(spacing: 8) {
                    Text("OBJECT").frame(maxWidth: .infinity, alignment: .leading)
                    Text("MOID").frame(width: 68, alignment: .trailing)
                    Text("CLOSE").frame(width: 68, alignment: .trailing)
                    Text("H").frame(width: 34, alignment: .trailing)
                    Text("ARC").frame(width: 62, alignment: .trailing)
                }
                .font(BrandFont.body(7, weight: .semibold))
                .tracking(0.5)
                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.5))

                if objects.isEmpty {
                    Text("Scout returned no candidates.")
                        .font(BrandFont.body(9.5))
                        .foregroundStyle(Brand.onSurfaceVariant)
                        .padding(.vertical, 8)
                } else {
                    ForEach(Array(objects)) { object in
                        HStack(spacing: 8) {
                            HStack(spacing: 5) {
                                StatusDot(color: object.isPriorityCandidate ? Brand.tertiary : Brand.outline, size: 4)
                                Text(object.objectName)
                                    .font(BrandFont.body(9.5, weight: .medium))
                                    .foregroundStyle(Brand.onSurface)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Text(object.moidLabel)
                                .font(BrandFont.mono(8))
                                .foregroundStyle(object.isPriorityCandidate ? Brand.tertiary : Brand.onSurfaceVariant)
                                .frame(width: 68, alignment: .trailing)
                            Text(object.closeApproachAU.map { String(format: "%.3f", $0) } ?? "—")
                                .font(BrandFont.mono(8))
                                .foregroundStyle(Brand.onSurfaceVariant)
                                .frame(width: 68, alignment: .trailing)
                            Text(object.absoluteMagnitude.map { String(format: "%.1f", $0) } ?? "—")
                                .font(BrandFont.mono(8))
                                .foregroundStyle(Brand.onSurfaceVariant)
                                .frame(width: 34, alignment: .trailing)
                            Text(object.arcDays.map { String(format: "%.1f d", $0) } ?? "—")
                                .font(BrandFont.mono(8))
                                .foregroundStyle(Brand.onSurfaceVariant)
                                .frame(width: 62, alignment: .trailing)
                        }
                        .frame(height: 22)
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .frame(height: 254)
    }

    // MARK: Fireballs

    private var fireballCard: some View {
        let events = store.fireballs.prefix(7)
        return GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "flame")
                        .font(.system(size: 11))
                        .foregroundStyle(Brand.neoOrange)
                    Text("Atmospheric fireballs")
                        .font(BrandFont.display(13, weight: .semibold))
                        .foregroundStyle(Brand.onSurface)
                    EpistemicBadge(.confirmed)
                    Spacer()
                    Text("US GOV SENSORS")
                        .font(BrandFont.body(7, weight: .semibold))
                        .tracking(0.7)
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.55))
                }
                Text("Radiated energy from JPL's fireball feed. These are atmospheric impacts already detected, not a forecast.")
                    .font(BrandFont.body(8.5))
                    .foregroundStyle(Brand.onSurfaceVariant)
                    .lineLimit(2)

                HStack(spacing: 8) {
                    Text("UTC").frame(width: 92, alignment: .leading)
                    Text("ENERGY").frame(width: 58, alignment: .trailing)
                    Text("LOCATION").frame(maxWidth: .infinity, alignment: .leading)
                    Text("ALTITUDE").frame(width: 66, alignment: .trailing)
                }
                .font(BrandFont.body(7, weight: .semibold))
                .tracking(0.5)
                .foregroundStyle(Brand.onSurfaceVariant.opacity(0.5))

                if events.isEmpty {
                    Text("JPL returned no fireball detections.")
                        .font(BrandFont.body(9.5))
                        .foregroundStyle(Brand.onSurfaceVariant)
                        .padding(.vertical, 8)
                } else {
                    ForEach(Array(events)) { event in
                        HStack(spacing: 8) {
                            Text(SpaceFormat.utcTimestamp.string(from: event.date))
                                .font(BrandFont.mono(7.8))
                                .foregroundStyle(Brand.onSurfaceVariant)
                                .frame(width: 92, alignment: .leading)
                            Text(event.energyLabel)
                                .font(BrandFont.mono(8))
                                .foregroundStyle(Brand.neoOrange)
                                .frame(width: 58, alignment: .trailing)
                            Text(event.locationLabel)
                                .font(BrandFont.mono(7.8))
                                .foregroundStyle(Brand.onSurface)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .lineLimit(1)
                            Text(event.altitudeKM.map { String(format: "%.0f km", $0) } ?? "—")
                                .font(BrandFont.mono(8))
                                .foregroundStyle(Brand.onSurfaceVariant)
                                .frame(width: 66, alignment: .trailing)
                        }
                        .frame(height: 22)
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .frame(height: 254)
    }

    // MARK: Sentry

    private var sentryCard: some View {
        let risks = store.risks.filter { $0.palermoScale > -6 }.prefix(7)
        return GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: "shield.lefthalf.filled")
                        .font(.system(size: 11))
                        .foregroundStyle(Brand.secondary)
                    Text("Impact risk · Sentry")
                        .font(BrandFont.display(13, weight: .semibold))
                        .foregroundStyle(Brand.onSurface)
                    EpistemicBadge(.predicted)
                    Spacer()
                    Text("PALERMO / TORINO")
                        .font(BrandFont.body(7.4, weight: .semibold))
                        .tracking(0.7)
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.55))
                }
                Text("Predicted impact risk from CNEOS. Negative Palermo scales are below background risk; every row is model output, not an observation.")
                    .font(BrandFont.body(8.5))
                    .foregroundStyle(Brand.onSurfaceVariant)
                    .lineLimit(2)

                if risks.isEmpty {
                    Text("Sentry returned no risk entries.")
                        .font(BrandFont.body(9.5))
                        .foregroundStyle(Brand.onSurfaceVariant)
                } else {
                    ForEach(Array(risks)) { risk in
                        HStack(spacing: 8) {
                            Text(risk.fullname)
                                .font(BrandFont.body(9.5, weight: .medium))
                                .foregroundStyle(Brand.onSurface)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text(risk.impactWindow ?? SpaceFormat.dayAndMonth(risk.impactDate))
                                .font(BrandFont.mono(8))
                                .foregroundStyle(Brand.onSurfaceVariant)
                                .frame(width: 78, alignment: .trailing)
                                .lineLimit(1)
                            Text(String(format: "%.1e", risk.impactProbability))
                                .font(BrandFont.mono(8))
                                .foregroundStyle(Brand.onSurfaceVariant)
                                .frame(width: 58, alignment: .trailing)
                            Text(String(format: "%.2f", risk.palermoScale))
                                .font(BrandFont.mono(8, weight: .medium))
                                .foregroundStyle(risk.palermoScale > -3 ? Brand.tertiary : Brand.onSurfaceVariant)
                                .frame(width: 40, alignment: .trailing)
                            Text("\(risk.torinoScale)")
                                .font(BrandFont.mono(8))
                                .foregroundStyle(Brand.onSurfaceVariant)
                                .frame(width: 14, alignment: .trailing)
                        }
                        .frame(height: 23)
                    }
                }

                HStack {
                    Spacer()
                    Button("Open Sentry") { store.openURL("https://cneos.jpl.nasa.gov/sentry/") }
                        .buttonStyle(.plain)
                        .font(BrandFont.body(8.5, weight: .medium))
                        .foregroundStyle(Brand.primary)
                }
            }
        }
        .frame(height: 242)
    }

    private var advisoryCard: some View {
        GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Latest advisories")
                        .font(BrandFont.display(13, weight: .semibold))
                        .foregroundStyle(Brand.onSurface)
                    Spacer()
                    Button("All alerts") { store.go(.alerts) }
                        .buttonStyle(.plain)
                        .font(BrandFont.body(8.5, weight: .medium))
                        .foregroundStyle(Brand.primary)
                }
                if store.alerts.isEmpty {
                    Text("No SWPC advisories in the current window.")
                        .font(BrandFont.body(9.5))
                        .foregroundStyle(Brand.onSurfaceVariant)
                } else {
                    ForEach(store.alerts.prefix(4)) { alert in
                        HStack(alignment: .top, spacing: 6) {
                            StatusDot(color: alert.severity.color, size: 5)
                                .padding(.top, 3)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(alert.title)
                                    .font(BrandFont.body(9.5, weight: .medium))
                                    .foregroundStyle(Brand.onSurface)
                                    .lineLimit(1)
                                Text("\(alert.source) · \(SpaceFormat.relative(alert.issued))")
                                    .font(BrandFont.mono(7.5))
                                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.75))
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .frame(height: 242)
    }
}
