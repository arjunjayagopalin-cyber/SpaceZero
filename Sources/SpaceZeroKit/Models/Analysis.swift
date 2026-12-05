import Foundation

/// Deterministic derivations applied to the official feeds. Nothing here invents data:
/// it classifies, aggregates and joins source-provided measurements.
public enum Analysis {

    // MARK: Solar flares from GOES X-ray flux

    public static func detectFlares(from samples: [XraySample]) -> [FlareEvent] {
        guard samples.count > 2 else { return [] }
        let sorted = samples.sorted { $0.time < $1.time }
        var peaks: [(time: Date, flux: Double)] = []

        for index in 1..<(sorted.count - 1) {
            let flux = sorted[index].flux
            guard flux >= 1e-6 else { continue }
            if flux >= sorted[index - 1].flux && flux > sorted[index + 1].flux {
                peaks.append((sorted[index].time, flux))
            }
        }

        // Merge multiple samples belonging to the same flare.
        var merged: [(time: Date, flux: Double)] = []
        for peak in peaks {
            if let last = merged.last, peak.time.timeIntervalSince(last.time) < 90 * 60 {
                if peak.flux > last.flux { merged[merged.count - 1] = peak }
            } else {
                merged.append(peak)
            }
        }

        return merged
            .sorted { $0.time > $1.time }
            .prefix(16)
            .map { FlareEvent(time: $0.time, peakFlux: $0.flux, classification: Astronomy.flareClass(flux: $0.flux)) }
    }

    // MARK: Chart series

    public static func kpSeries(_ samples: [KpSample], hours: Int = 168) -> [ChartDatum] {
        let cutoff = Date().addingTimeInterval(-Double(hours) * 3600)
        return samples.filter { $0.time >= cutoff }.map { ChartDatum(date: $0.time, value: $0.kp) }
    }

    public static func xraySeries(_ samples: [XraySample], hours: Int = 24, bucketMinutes: Int = 10) -> [ChartDatum] {
        let cutoff = Date().addingTimeInterval(-Double(hours) * 3600)
        var buckets: [Date: Double] = [:]
        let interval = Double(bucketMinutes * 60)
        for sample in samples where sample.time >= cutoff {
            let bucket = Date(timeIntervalSince1970: (sample.time.timeIntervalSince1970 / interval).rounded(.down) * interval)
            buckets[bucket] = max(buckets[bucket] ?? 0, sample.flux)
        }
        return buckets.map { ChartDatum(date: $0.key, value: $0.value) }.sorted { $0.date < $1.date }
    }

    public static func activitySeries(
        closeApproaches: [CloseApproach],
        papers: [Paper],
        days: Int = 14,
        now: Date = Date(),
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> [ChartSeries] {
        var utcCalendar = calendar
        utcCalendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        let todayStart = utcCalendar.startOfDay(for: now)
        let start = utcCalendar.date(byAdding: .day, value: -(days / 2 - 1), to: todayStart) ?? todayStart
        let dayList = (0..<days).compactMap { utcCalendar.date(byAdding: .day, value: $0, to: start) }

        var confirmed: [ChartDatum] = []
        var predicted: [ChartDatum] = []
        var preliminary: [ChartDatum] = []

        for dayStart in dayList {
            guard let dayEnd = utcCalendar.date(byAdding: .day, value: 1, to: dayStart) else { continue }
            let approaches = closeApproaches.filter { $0.date >= dayStart && $0.date < dayEnd }
            let past = approaches.filter { $0.date <= now }.count
            let future = approaches.filter { $0.date > now }.count
            let preprints = papers.filter {
                $0.published >= dayStart && $0.published < dayEnd &&
                ($0.primaryCategory.contains("EP") || $0.categories.contains { $0.contains("EP") })
            }.count

            confirmed.append(ChartDatum(date: dayStart, value: Double(past)))
            predicted.append(ChartDatum(date: dayStart, value: Double(future)))
            preliminary.append(ChartDatum(date: dayStart, value: Double(preprints)))
        }

        return [
            ChartSeries(id: "confirmed", name: "Confirmed passes", color: Brand.electricBlue, style: .solid, points: confirmed, unit: "objects"),
            ChartSeries(id: "predicted", name: "Predicted passes", color: Brand.tertiary, style: .dashed, points: predicted, unit: "objects"),
            ChartSeries(id: "preliminary", name: "Preliminary papers", color: Brand.preliminaryViolet, style: .dotted, points: preliminary, unit: "preprints")
        ]
    }

    // MARK: Alerts

    public static func buildAlerts(
        kp: [KpSample],
        flares: [FlareEvent],
        closeApproaches: [CloseApproach],
        risks: [SentryRisk],
        swpc: [SWPCAlert],
        settings: AppSettings,
        launches: [Launch] = [],
        scout: [ScoutObject] = [],
        protons: [ProtonSample] = [],
        gw: [GravitationalWaveEvent] = [],
        items: [IntelItem] = [],
        topics: [String] = [],
        now: Date = Date()
    ) -> [SpaceAlert] {
        var alerts: [SpaceAlert] = []

        // Cap each rule family so one feed cannot crowd the cross-domain alert
        // centre. The Sources view still exposes the complete feed.
        for raw in swpc.sorted(by: { $0.issued > $1.issued }).prefix(6) {
            guard now.timeIntervalSince(raw.issued) < 7 * 86_400 else { continue }
            let text = raw.message
            let upper = text.uppercased()
            let title = swpcTitle(text)
            var severity: AlertSeverity
            if upper.contains("ALERT:") {
                severity = (upper.contains("G4") || upper.contains("G5") || upper.contains("SEVERE")) ? .critical : .warning
            } else if upper.contains("WARNING:") {
                severity = .advisory
            } else if upper.contains("WATCH:") {
                severity = .info
            } else {
                severity = .info
            }
            if upper.contains("CME"), upper.contains("EARTH") {
                severity = max(severity, .warning)
            }
            alerts.append(SpaceAlert(
                id: "swpc-\(raw.id)",
                title: title,
                message: String(TextSanitizer.collapse(text.replacingOccurrences(of: "\r", with: " ")).prefix(700)),
                issued: raw.issued,
                severity: severity,
                domain: .solar,
                source: "NOAA SWPC · \(raw.productID)",
                url: "https://www.swpc.noaa.gov/products/alerts-watches-and-warnings",
                epistemic: .confirmed
            ))
        }

        if let latest = kp.last, now.timeIntervalSince(latest.time) < 36 * 3600, latest.kp >= settings.notifyKpThreshold {
            let scale = latest.gScale
            alerts.append(SpaceAlert(
                id: "kp-\(Int(latest.time.timeIntervalSince1970))-\(Int(latest.kp * 10))",
                title: scale > 0 ? "Geomagnetic storm G\(scale)" : "Elevated geomagnetic activity",
                message: "Planetary K index reached \(String(format: "%.2f", latest.kp)) (\(latest.stormLabel)). Threshold \(String(format: "%.1f", settings.notifyKpThreshold)).",
                issued: latest.time,
                severity: scale >= 4 ? .critical : (scale >= 2 ? .warning : .advisory),
                domain: .solar,
                source: "NOAA SWPC · Planetary K",
                url: "https://www.swpc.noaa.gov/products/planetary-k-index",
                epistemic: .confirmed,
                metrics: [Metric(label: "Kp", value: String(format: "%.2f", latest.kp)), Metric(label: "G-scale", value: "\(scale)")]
            ))
        }

        if let major = flares.first(where: { $0.isMajor && now.timeIntervalSince($0.time) < 36 * 3600 }) {
            alerts.append(SpaceAlert(
                id: "flare-\(Int(major.time.timeIntervalSince1970))-\(major.classification)",
                title: "\(major.classification) solar flare",
                message: "GOES 0.1–0.8 nm flux peaked at \(String(format: "%.2e", major.peakFlux)) W/m² on \(SpaceFormat.utc(major.time)).",
                issued: major.time,
                severity: major.classification.hasPrefix("X") ? .critical : .warning,
                domain: .solar,
                source: "NOAA SWPC · GOES X-ray",
                url: "https://www.swpc.noaa.gov/products/goes-x-ray-flux",
                epistemic: .confirmed,
                metrics: [Metric(label: "Class", value: major.classification), Metric(label: "Peak flux", value: String(format: "%.2e W/m²", major.peakFlux))],
                relatedItemID: "flare:\(major.id)"
            ))
        }

        // Approved rule: within the distance threshold AND physically
        // significant (absolute magnitude H ≤ 22). A small faint object that
        // happens to pass close is not a paging event.
        let close = closeApproaches
            .filter { approach in
                approach.date >= now &&
                approach.date < now.addingTimeInterval(30 * 86_400) &&
                approach.distanceAU < settings.notifyCloseApproachAU &&
                (approach.absoluteMagnitude ?? 99) <= 22
            }
            .sorted { $0.distanceAU < $1.distanceAU }
            .prefix(6)

        for approach in close {
            alerts.append(SpaceAlert(
                id: "neo-\(approach.id)",
                title: "Close approach: \(approach.displayName)",
                message: "Nominal miss distance \(approach.distanceLabel) (\(String(format: "%.2f", approach.lunarDistance)) LD) on \(SpaceFormat.utc(approach.date)), relative velocity \(String(format: "%.1f", approach.relativeVelocityKMS)) km/s.",
                issued: min(now, approach.date.addingTimeInterval(-86_400)),
                severity: approach.distanceAU < 0.01 ? .critical : (approach.distanceAU < 0.03 ? .warning : .advisory),
                domain: .neo,
                source: "NASA JPL CNEOS · Close approach",
                url: "https://cneos.jpl.nasa.gov/ca/",
                epistemic: .predicted,
                metrics: [Metric(label: "Distance", value: approach.distanceLabel), Metric(label: "LD", value: String(format: "%.2f", approach.lunarDistance))],
                relatedItemID: "neo:\(approach.id)"
            ))
        }

        // Approved rule: cumulative impact probability above 1e-4. Rank the
        // list by probability so the most consequential risks survive the
        // global alert cap.
        let sentryRisks = risks
            .filter { $0.impactProbability > 1e-4 }
            .sorted { $0.impactProbability > $1.impactProbability }
        for risk in sentryRisks.prefix(6) {
            let window = risk.impactWindow ?? SpaceFormat.dayAndMonth(risk.impactDate)
            alerts.append(SpaceAlert(
                id: "sentry-\(risk.id)",
                title: "Sentry risk: \(risk.fullname)",
                message: "Cumulative impact probability \(String(format: "%.2e", risk.impactProbability)) for \(window). Palermo scale \(String(format: "%.2f", risk.palermoScale)); Torino \(risk.torinoScale).",
                issued: now.addingTimeInterval(-3600),
                severity: risk.impactProbability >= 1e-3 || risk.palermoScale > 0 ? .critical : .advisory,
                domain: .neo,
                source: "NASA JPL CNEOS · Sentry",
                url: "https://cneos.jpl.nasa.gov/sentry/",
                epistemic: .predicted,
                metrics: [
                    Metric(label: "Impact probability", value: String(format: "%.2e", risk.impactProbability)),
                    Metric(label: "Palermo", value: String(format: "%.2f", risk.palermoScale)),
                    Metric(label: "Torino", value: "\(risk.torinoScale)")
                ]
            ))
        }

        if sentryRisks.count > 6 {
            alerts.append(SpaceAlert(
                id: "sentry-summary",
                title: "Sentry: \(sentryRisks.count) risks above threshold",
                message: "Showing the six highest impact probabilities here. The full risk board stays in Space Threats; a cumulative probability above 1e-4 is the approved alert rule.",
                issued: now.addingTimeInterval(-3600),
                severity: .warning,
                domain: .neo,
                source: "NASA JPL CNEOS · Sentry",
                url: "https://cneos.jpl.nasa.gov/sentry/",
                epistemic: .predicted,
                metrics: [
                    Metric(label: "Above threshold", value: "\(sentryRisks.count)"),
                    Metric(label: "Shown", value: "6")
                ]
            ))
        }

        // Newly discovered candidates that Scout itself places inside the
        // configured MOID threshold.
        for object in scout
            .filter({ ($0.moidAU ?? 1) <= settings.notifyScoutMOIDAU })
            .sorted(by: { ($0.moidAU ?? 1) < ($1.moidAU ?? 1) })
            .prefix(4) {
            alerts.append(SpaceAlert(
                id: "scout-\(object.id)-\(Int((object.moidAU ?? 0) * 100_000))",
                title: "Scout candidate: \(object.objectName)",
                message: "JPL Scout reports a minimum orbit intersection distance of \(object.moidLabel) from a \(object.arcLabel) fit. This is a preliminary orbit, not an impact prediction.",
                issued: object.lastRun ?? now,
                severity: (object.moidAU ?? 1) < settings.notifyScoutMOIDAU / 2 ? .warning : .advisory,
                domain: .neo,
                source: "NASA JPL CNEOS · Scout",
                url: "https://cneos.jpl.nasa.gov/scout/",
                epistemic: .preliminary,
                metrics: [Metric(label: "MOID", value: object.moidLabel), Metric(label: "Close approach", value: object.closeApproachLabel)]
            ))
        }

        // NOAA S-scale radiation storms are driven by ≥10 MeV integral protons.
        if let latest = protons.last,
           now.timeIntervalSince(latest.time) < 6 * 3600,
           latest.fluxPFU >= settings.notifyProtonPFU {
            let scale = latest.radiationStormScale
            alerts.append(SpaceAlert(
                id: "proton-\(Int(latest.time.timeIntervalSince1970))-\(Int(latest.fluxPFU))",
                title: scale > 0 ? "Solar radiation storm S\(scale)" : "Elevated proton flux",
                message: "GOES ≥10 MeV integral proton flux reached \(String(format: "%.1f", latest.fluxPFU)) pfu. NOAA S1 begins at 10 pfu; threshold \(String(format: "%.0f", settings.notifyProtonPFU)) pfu.",
                issued: latest.time,
                severity: scale >= 3 ? .critical : (scale >= 2 ? .warning : .advisory),
                domain: .solar,
                source: "NOAA SWPC · GOES proton flux",
                url: "https://www.swpc.noaa.gov/products/goes-proton-flux",
                epistemic: .confirmed,
                metrics: [Metric(label: "≥10 MeV flux", value: String(format: "%.1f pfu", latest.fluxPFU)), Metric(label: "S-scale", value: "\(scale)")]
            ))
        }

        // Launch windows inside the configurable lead time.
        let lead = TimeInterval(max(1, settings.notifyLaunchHours) * 3600)
        for launch in launches
            .filter({ $0.net > now && $0.net <= now.addingTimeInterval(lead) })
            .sorted(by: { $0.net < $1.net })
            .prefix(4) {
            alerts.append(SpaceAlert(
                id: "launch-\(launch.id)-\(Int(launch.net.timeIntervalSince1970))",
                title: "Launch in \(SpaceFormat.countdown(to: launch.net, now: now)): \(launch.name)",
                message: "\(launch.provider) · \(launch.vehicle) · \(launch.pad). NET \(SpaceFormat.utc(launch.net)); status \(launch.status). Launch times are provider predictions.",
                issued: now,
                severity: launch.net.timeIntervalSince(now) < 6 * 3600 ? .warning : .advisory,
                domain: .mission,
                source: "Launch Library 2 · The Space Devs",
                url: launch.url,
                epistemic: .predicted,
                metrics: [Metric(label: "NET", value: SpaceFormat.utc(launch.net)), Metric(label: "Probability", value: launch.probability.map { "\($0)%" } ?? "Not published")],
                relatedItemID: "launch:\(launch.id)"
            ))
        }

        // Production gravitational-wave superevents only; MDC simulations are
        // filtered at the query boundary in SpaceZeroAPI.
        for event in gw
            .filter({ now.timeIntervalSince($0.created) < 7 * 86_400 })
            .sorted(by: { $0.created > $1.created })
            .prefix(4) {
            alerts.append(SpaceAlert(
                id: "gw-\(event.id)",
                title: "Gravitational-wave event \(event.id)",
                message: "LIGO–Virgo–KAGRA production superevent with \(event.farLabel), \(event.instrumentsLabel). Category Production; simulated MDC events are excluded.",
                issued: event.created,
                severity: .advisory,
                domain: .blackHole,
                source: "LIGO–Virgo–KAGRA · GraceDB",
                url: event.gracedbURL,
                epistemic: .confirmed,
                metrics: [Metric(label: "FAR", value: event.farLabel), Metric(label: "Pipeline", value: event.pipeline)],
                relatedItemID: "gw:\(event.id)"
            ))
        }

        // Watched-topic matches. Only recent records, capped so one broad topic
        // cannot flood the alert centre.
        for topic in topics {
            let needle = topic.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !needle.isEmpty else { continue }
            let matches = items.filter { item in
                item.published <= now.addingTimeInterval(86_400) &&
                now.timeIntervalSince(item.published) < 14 * 86_400 &&
                (item.title + " " + item.summary).localizedCaseInsensitiveContains(needle)
            }
            for item in matches.prefix(3) {
                alerts.append(SpaceAlert(
                    id: "topic-\(needle.lowercased())-\(item.id)",
                    title: "Watch topic: \(needle)",
                    message: item.title,
                    issued: item.published,
                    severity: .info,
                    domain: item.domain,
                    source: item.source,
                    url: item.url ?? item.sourceURL,
                    epistemic: item.epistemic,
                    relatedItemID: item.id
                ))
            }
        }

        return alerts
            .sorted { lhs, rhs in
                if lhs.severity == rhs.severity { return lhs.issued > rhs.issued }
                return lhs.severity > rhs.severity
            }
            .prefix(80)
            .map { $0 }
    }

    /// Interleave eligible alerts by domain so a burst in one domain cannot
    /// consume the whole notification budget.
    public static func notificationSelection(_ alerts: [SpaceAlert], limit: Int = 6) -> [SpaceAlert] {
        guard limit > 0 else { return [] }
        var buckets: [Domain: [SpaceAlert]] = [:]
        for alert in alerts where !buckets[alert.domain, default: []].contains(where: { $0.id == alert.id }) {
            buckets[alert.domain, default: []].append(alert)
        }
        let order = Domain.allCases.filter { buckets[$0] != nil }
        var selected: [SpaceAlert] = []
        var round = 0
        while selected.count < limit {
            var added = false
            for domain in order {
                guard let list = buckets[domain], round < list.count else { continue }
                selected.append(list[round])
                added = true
                if selected.count == limit { break }
            }
            if !added { break }
            round += 1
        }
        return selected
    }

    private static func swpcTitle(_ message: String) -> String {
        let lines = message.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
        for line in lines {
            let upper = line.uppercased()
            for key in ["EXTENDED WARNING:", "WARNING:", "ALERT:", "WATCH:", "SUMMARY:"] where upper.hasPrefix(key) {
                let title = line.dropFirst(key.count).trimmingCharacters(in: .whitespaces)
                if !title.isEmpty { return title }
            }
        }
        return "Space weather advisory"
    }

    // MARK: Unified intelligence feed

    public static func intelligence(
        news: [IntelItem],
        closeApproaches: [CloseApproach],
        launches: [Launch],
        papers: [Paper],
        blackHolePapers: [Paper],
        flares: [FlareEvent],
        scout: [ScoutObject] = [],
        fireballs: [FireballEvent] = [],
        gw: [GravitationalWaveEvent] = [],
        snapi: [IntelItem] = [],
        now: Date = Date()
    ) -> [IntelItem] {
        var items: [IntelItem] = news + snapi

        for object in scout {
            items.append(IntelItem(
                id: "scout:\(object.id)",
                title: "\(object.objectName) · Scout candidate",
                summary: "JPL Scout reports a \(object.arcLabel) arc with MOID \(object.moidLabel) and \(object.closeApproachLabel). Preliminary orbit — not an impact prediction.",
                source: "NASA JPL CNEOS · Scout",
                sourceURL: "https://cneos.jpl.nasa.gov/scout/",
                url: "https://cneos.jpl.nasa.gov/scout/",
                published: object.lastRun ?? now,
                domain: .neo,
                epistemic: .preliminary,
                tags: ["scout", "candidate", object.objectName],
                metrics: [
                    Metric(label: "MOID", value: object.moidLabel),
                    Metric(label: "Close approach", value: object.closeApproachLabel),
                    Metric(label: "Orbit fit", value: object.arcLabel),
                    Metric(label: "Absolute magnitude", value: object.absoluteMagnitudeLabel)
                ],
                priority: 48 + ((object.moidAU ?? 1) <= 0.01 ? 28 : 0)
            ))
        }

        for event in fireballs {
            items.append(IntelItem(
                id: "fireball:\(event.id)",
                title: "Atmospheric fireball · \(event.energyLabel)",
                summary: "JPL CNEOS recorded a \(event.energyLabel) atmospheric impact at \(event.locationLabel), \(event.altitudeLabel). Radiated energy is a US Government sensor estimate.",
                source: "NASA JPL CNEOS · Fireball",
                sourceURL: "https://cneos.jpl.nasa.gov/fireballs/",
                url: "https://cneos.jpl.nasa.gov/fireballs/",
                published: event.date,
                domain: .neo,
                epistemic: .confirmed,
                tags: ["fireball", "airburst", "atmosphere"],
                metrics: [
                    Metric(label: "Radiated energy", value: event.energyLabel),
                    Metric(label: "Location", value: event.locationLabel),
                    Metric(label: "Altitude", value: event.altitudeLabel),
                    Metric(label: "Velocity", value: event.velocityKMS.map { String(format: "%.1f km/s", $0) } ?? "Not published")
                ],
                priority: 56
            ))
        }

        for event in gw {
            items.append(IntelItem(
                id: "gw:\(event.id)",
                title: "\(event.id) · gravitational-wave superevent",
                summary: "LIGO–Virgo–KAGRA published a Production superevent with \(event.farLabel) and \(event.instrumentsLabel). Simulated MDC events are excluded before this record is created.",
                source: "LIGO–Virgo–KAGRA · GraceDB",
                sourceURL: "https://gracedb.ligo.org/",
                url: event.gracedbURL,
                published: event.created,
                domain: .blackHole,
                epistemic: .confirmed,
                tags: ["gravitational wave", "merger", event.group.lowercased(), event.id],
                metrics: [
                    Metric(label: "FAR", value: event.farLabel),
                    Metric(label: "Instruments", value: event.instrumentsLabel),
                    Metric(label: "Pipeline", value: event.pipeline),
                    Metric(label: "Category", value: "Production")
                ],
                priority: 88
            ))
        }

        for approach in closeApproaches {
            items.append(approachItem(approach))
        }

        for launch in launches {
            let summaryText: String
            if let description = launch.missionDescription, !description.isEmpty {
                summaryText = TextSanitizer.excerpt(description, limit: 280)
            } else {
                summaryText = "\(launch.provider) · \(launch.vehicle) · \(launch.location). NET \(SpaceFormat.utc(launch.net))."
            }
            items.append(IntelItem(
                id: "launch:\(launch.id)",
                title: launch.name,
                summary: summaryText,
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
                    Metric(label: "Orbit", value: launch.orbit ?? "TBD"),
                    Metric(label: "Probability", value: launch.probability.map { "\($0)%" } ?? "Not published")
                ],
                imageURL: launch.imageURL,
                priority: 50 + (launch.net.timeIntervalSince(now) < 7 * 86_400 ? 20 : 0)
            ))
        }

        for flare in flares {
            items.append(IntelItem(
                id: "flare:\(flare.id)",
                title: "\(flare.classification) solar flare",
                summary: "GOES soft X-ray flux peaked at \(String(format: "%.2e", flare.peakFlux)) W/m². Classification derived from the 0.1–0.8 nm channel.",
                source: "NOAA SWPC · GOES",
                sourceURL: "https://www.swpc.noaa.gov/products/goes-x-ray-flux",
                url: "https://www.swpc.noaa.gov/products/goes-x-ray-flux",
                published: flare.time,
                domain: .solar,
                epistemic: .confirmed,
                tags: ["flare", flare.classification],
                metrics: [Metric(label: "Class", value: flare.classification), Metric(label: "Peak flux", value: String(format: "%.2e W/m²", flare.peakFlux))],
                priority: flare.classification.hasPrefix("X") ? 70 : 56
            ))
        }

        for paper in papers {
            items.append(paperItem(paper, domain: .research, priority: 42))
        }
        for paper in blackHolePapers {
            items.append(paperItem(paper, domain: .blackHole, priority: 46))
        }

        var seen: Set<String> = []
        let unique = items.filter { seen.insert($0.id).inserted }
        return unique.sorted { $0.published > $1.published }
    }

    public static func approachItem(_ approach: CloseApproach) -> IntelItem {
        let metrics = [
            Metric(label: "Miss distance", value: approach.distanceLabel),
            Metric(label: "Lunar distances", value: String(format: "%.2f LD", approach.lunarDistance)),
            Metric(label: "Relative velocity", value: String(format: "%.1f km/s", approach.relativeVelocityKMS)),
            Metric(label: "Estimated diameter", value: approach.estimatedDiameterKM.map { String(format: "%.0f m", $0 * 1000) } ?? "Unknown")
        ]
        return IntelItem(
            id: "neo:\(approach.id)",
            title: "\(approach.displayName) close approach",
            summary: "Nominal geocentric distance \(approach.distanceLabel) on \(SpaceFormat.dayAndMonth(approach.date)) at \(String(format: "%.1f", approach.relativeVelocityKMS)) km/s. Ephemeris computed by NASA JPL CNEOS.",
            source: "NASA JPL CNEOS",
            sourceURL: "https://cneos.jpl.nasa.gov/ca/",
            url: "https://cneos.jpl.nasa.gov/ca/",
            published: approach.date,
            domain: .neo,
            epistemic: .predicted,
            tags: ["close approach", approach.designation],
            metrics: metrics,
            priority: 52 + max(0, (0.2 - approach.distanceAU) / 0.2 * 30)
        )
    }

    private static func paperItem(_ paper: Paper, domain: Domain, priority: Double) -> IntelItem {
        IntelItem(
            id: paper.id,
            title: paper.title,
            summary: TextSanitizer.excerpt(paper.summary, limit: 300),
            source: "arXiv · \(paper.primaryCategory)",
            sourceURL: "https://arxiv.org",
            url: paper.url,
            published: paper.published,
            domain: domain,
            epistemic: .preliminary,
            tags: paper.categories,
            metrics: [Metric(label: "Authors", value: paper.authorLine), Metric(label: "Category", value: paper.primaryCategory)],
            priority: priority
        )
    }
}
