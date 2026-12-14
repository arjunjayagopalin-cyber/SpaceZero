import Foundation

@MainActor
public extension SpaceZeroStore {

    // MARK: - Launch sequence

    func bootstrap() async {
        guard !didBootstrap else { return }
        didBootstrap = true
        isBootstrapping = true
        defer { isBootstrapping = false }

        launchAtLoginSupported = LaunchAtLogin.isSupported
        if launchAtLoginSupported {
            let actual = LaunchAtLogin.isEnabled
            if settings.launchAtLogin != actual {
                settings.launchAtLogin = actual
                persistSettings()
            }
        } else if settings.launchAtLogin {
            settings.launchAtLogin = false
            persistSettings()
        }

        if database == nil {
            database = try? ArchiveDatabase()
        }

        if let database {
            if let data = try? await database.loadCache(key: "settings.v1"),
               let stored = try? decoder.decode(AppSettings.self, from: data) {
                settings = stored
            }
            if let data = try? await database.loadCache(key: "alerts.seen.v1"),
               let ids = try? decoder.decode([String].self, from: data) {
                seenAlerts = Set(ids)
            }
            if let data = try? await database.loadCache(key: "alerts.primed.v1"),
               let primed = try? decoder.decode(Bool.self, from: data) {
                primedAlerts = primed
            }
            if let data = try? await database.loadCache(key: "alerts.firstSeen.v1"),
               let firstSeen = try? decoder.decode([String: Date].self, from: data) {
                alertFirstSeen = firstSeen
            }
            domainOverrides = (try? await database.loadItemOverrides()) ?? [:]
            if let data = try? await database.loadCache(key: "snapshot.v2"),
               let cache = try? decoder.decode(SnapshotCache.self, from: data) {
                apply(cache)
            }
            watchlist = (try? await database.loadWatchlist()) ?? []
            archiveCount = (try? await database.itemCount()) ?? 0
        }

        showInspector = settings.showInspector
        beginMonitoring()
        await refresh(force: true)
        await loadArchive()
    }

    // MARK: - Refresh

    func refresh(force: Bool = false, announce: Bool = false) async {
        guard !isSyncing else { return }
        if !force, let lastSync, Date().timeIntervalSince(lastSync) < 45 { return }

        isSyncing = true
        defer { isSyncing = false }

        async let solar: Void = refreshSolar(force: force)
        async let threats: Void = refreshThreats(force: force)
        async let missions: Void = refreshMissions(force: force)
        async let research: Void = refreshResearch(force: force)
        async let newsroom: Void = refreshNews(force: force)
        async let holes: Void = refreshBlackHoles(force: force)
        _ = await (solar, threats, missions, research, newsroom, holes)

        rebuildIntelligence()
        rebuildAlerts()
        lastSync = statuses.values.compactMap(\.lastSuccess).max() ?? lastSync
        await refreshUptime()

        let online = statuses.values.filter { $0.state == .online }.count
        if announce {
            if isOffline {
                showToast("No network path. Showing the local archive.", kind: .error)
            } else if online == 0 {
                showToast("All sources unreachable. Showing the local archive.", kind: .error)
            } else {
                showToast("Intelligence refreshed from \(online) sources.", kind: .success)
            }
        }

        await persistSnapshot()
        await processNotifications()
    }

    // MARK: - Solar and space weather

    private func refreshSolar(force: Bool) async {
        if let value = await timed(.swpcKp, force: force, count: { $0.count }, { try await api.fetchKp() }) {
            kp = value
        }
        if let value = await timed(.swpcWind, force: force, count: { _ in 1 }, { try await api.fetchSolarWind() }) {
            wind = value
        }
        if let samples = await timed(.swpcXray, force: force, count: { $0.count }, { try await api.fetchXray() }) {
            xray = samples
            flares = Analysis.detectFlares(from: samples)
        }
        if let value = await timed(.swpcScales, force: force, count: { _ in 1 }, { try await api.fetchScales() }) {
            scales = value
        }
        if let value = await timed(.swpcAlerts, force: force, count: { $0.count }, { try await api.fetchSWPCAlerts() }) {
            swpcAlerts = value
        }
        if let value = await timed(.swpcProton, force: force, count: { $0.count }, { try await api.fetchProtonFlux() }) {
            protons = value
        }
    }

    // MARK: - Near-Earth objects and impact risk

    private func refreshThreats(force: Bool) async {
        if let value = await timed(.jplCad, force: force, count: { $0.count }, {
            try await api.fetchCloseApproaches(days: 60, maxDistanceAU: 0.2, limit: 250)
        }) {
            closeApproaches = value
        }
        if let value = await timed(.jplSentry, force: force, count: { $0.count }, { try await api.fetchSentryRisks() }) {
            risks = value
        }
        if let value = await timed(.jplScout, force: force, count: { $0.count }, { try await api.fetchScout() }) {
            scoutObjects = value
        }
        if let value = await timed(.jplFireball, force: force, count: { $0.count }, { try await api.fetchFireballs() }) {
            fireballs = value
        }

        guard shouldAttempt(.jplSbdb, force: force) else { return }
        let now = Date()
        let targets = Array(closeApproaches
            .filter { $0.date >= now }
            .prefix(10)
            .map(\.designation)
            .reduce(into: [String]()) { list, name in
                if !list.contains(name) { list.append(name) }
            }
            .prefix(8))

        let started = Date()
        var failures = 0
        var fetched = 0
        for name in targets {
            do {
                orbits[name] = try await api.fetchOrbit(designation: name)
                fetched += 1
            } catch {
                failures += 1
            }
        }
        record(
            .jplSbdb,
            started: started,
            count: orbits.count,
            error: (failures > 0 && fetched == 0) ? SpaceZeroAPIError.invalidPayload("Orbital elements unavailable for close approaches.") : nil
        )
    }

    // MARK: - Missions

    private func refreshMissions(force: Bool) async {
        guard let value = await timed(.launchLibrary, force: force, count: { $0.count }, {
            try await api.fetchLaunches(limit: 24)
        }) else { return }

        let previous = launchStatuses
        var changes: [SpaceAlert] = []
        for launch in value {
            guard let old = previous[launch.id], old != launch.status else { continue }
            changes.append(SpaceAlert(
                id: "launch-status-\(launch.id)-\(launch.statusAbbrev)-\(Int(launch.net.timeIntervalSince1970))",
                title: "Launch status changed: \(launch.name)",
                message: "Launch Library 2 now reports “\(launch.status)” (was “\(old)”). NET \(SpaceFormat.utc(launch.net)); provider \(launch.provider).",
                issued: Date(),
                severity: launch.status.lowercased().contains("hold") || launch.status.lowercased().contains("delay") ? .warning : .info,
                domain: .mission,
                source: "Launch Library 2 · The Space Devs",
                url: launch.url,
                epistemic: .predicted,
                metrics: [Metric(label: "Previous", value: old), Metric(label: "Current", value: launch.status)],
                relatedItemID: "launch:\(launch.id)"
            ))
        }
        if !changes.isEmpty {
            launchStatusAlerts = Array((changes + launchStatusAlerts).prefix(20))
        }
        launchStatuses = Dictionary(uniqueKeysWithValues: value.map { ($0.id, $0.status) })
        launches = value
    }

    // MARK: - Research

    private func refreshResearch(force: Bool) async {
        let query = "cat:astro-ph.HE+OR+cat:astro-ph.GA+OR+cat:astro-ph.EP+OR+cat:astro-ph.CO"
        if let value = await timed(.arxiv, force: force, count: { $0.count }, {
            try await api.fetchPapers(query: query, maxResults: 34)
        }) {
            papers = value
        }
        if let value = await timed(.arxivBlackHole, force: force, count: { $0.count }, {
            try await api.fetchPapers(query: "all:%22black+hole%22", maxResults: 22)
        }) {
            blackHolePapers = value
        }
        if let value = await timed(.exoplanet, force: force, count: { _ in 1 }, {
            try await api.fetchExoplanetCount()
        }) {
            exoplanetCount = value
        }
    }

    // MARK: - Newsroom

    private func refreshNews(force: Bool) async {
        let nasa = await timed(.nasaNews, force: force, count: { $0.count }, { try await api.fetchNews(.nasa) })
        let esa = await timed(.esaNews, force: force, count: { $0.count }, { try await api.fetchNews(.esa) })
        let eso = await timed(.esoNews, force: force, count: { $0.count }, { try await api.fetchNews(.eso) })
        let snapi = await timed(.snapi, force: force, count: { $0.count }, { try await api.fetchSnapiNews(limit: 30) })

        var updated = news
        if let nasa {
            updated.removeAll { $0.source == "NASA" }
            updated.append(contentsOf: nasa)
        }
        if let esa {
            updated.removeAll { $0.source == "ESA" }
            updated.append(contentsOf: esa)
        }
        if let eso {
            updated.removeAll { $0.source == "ESO" }
            updated.append(contentsOf: eso)
        }
        news = updated.sorted { $0.published > $1.published }
        if let snapi {
            snapiNews = snapi
        }
    }

    // MARK: - Black holes

    private func refreshBlackHoles(force: Bool) async {
        if let value = await timed(.gracedb, force: force, count: { $0.count }, {
            try await api.fetchGWEvents(limit: 30)
        }) {
            gwEvents = value
        }
    }

    // MARK: - Derivations

    func rebuildIntelligence() {
        let base = Analysis.intelligence(
            news: news,
            closeApproaches: closeApproaches,
            launches: launches,
            papers: papers,
            blackHolePapers: blackHolePapers,
            flares: flares,
            scout: scoutObjects,
            fireballs: fireballs,
            gw: gwEvents,
            snapi: snapiNews
        )
        let enriched = IntelligenceEngine.enrich(base, watchTopics: settings.watchTopics)
        items = applyDomainOverrides(to: enriched.map { item in
            var copy = item
            // The source’s last successful fetch is the honest ingest time.
            // Re-running classification must not rewrite it to “now”.
            if let stamp = sourceFetchStamp(for: item) { copy.fetchedAt = stamp }
            return copy
        })
    }

    /// Maps a derived record back to the adapter that actually supplied it.
    /// This keeps the reader’s “Fetched” field tied to a successful HTTP
    /// fetch rather than to the local rebuild clock.
    private func sourceFetchStamp(for item: IntelItem) -> Date? {
        let source: SourceID?
        if item.id.hasPrefix("scout:") {
            source = .jplScout
        } else if item.id.hasPrefix("fireball:") {
            source = .jplFireball
        } else if item.id.hasPrefix("neo:") {
            source = .jplCad
        } else if item.id.hasPrefix("launch:") {
            source = .launchLibrary
        } else if item.id.hasPrefix("gw:") {
            source = .gracedb
        } else if item.id.hasPrefix("paper:") || item.id.hasPrefix("arxiv:") {
            source = .arxiv
        } else if item.id.hasPrefix("flare:") {
            source = .swpcXray
        } else if item.id.hasPrefix("snapi:") {
            source = .snapi
        } else if item.id.hasPrefix("news:") {
            let label = item.source.lowercased()
            if label.contains("esa") { source = .esaNews }
            else if label.contains("eso") { source = .esoNews }
            else if label.contains("snapi") { source = .snapi }
            else { source = .nasaNews }
        } else {
            source = nil
        }
        return source.flatMap { statuses[$0]?.lastSuccess }
    }

    func rebuildAlerts(now: Date = Date()) {
        let generated = Analysis.buildAlerts(
            kp: kp,
            flares: flares,
            closeApproaches: closeApproaches,
            risks: risks,
            swpc: swpcAlerts,
            settings: settings,
            launches: launches,
            scout: scoutObjects,
            protons: protons,
            gw: gwEvents,
            items: allItems,
            topics: settings.watchTopics,
            now: now
        )
        var seen: Set<String> = []
        var combined = (launchStatusAlerts + generated)
            .filter { seen.insert($0.id).inserted }
            .sorted { lhs, rhs in
                if lhs.severity == rhs.severity { return lhs.issued > rhs.issued }
                return lhs.severity > rhs.severity
            }

        // Preserve the first observation time per stable alert id. Rule
        // rebuilds (every cadence) must not make a three-day-old approach look
        // like it fired this minute.
        var firstSeen = alertFirstSeen
        var learned = false
        for index in combined.indices {
            let id = combined[index].id
            if let first = firstSeen[id] {
                combined[index].issued = first
            } else {
                firstSeen[id] = combined[index].issued
                learned = true
            }
        }
        alertFirstSeen = Dictionary(uniqueKeysWithValues: combined.map { alert in
            (alert.id, firstSeen[alert.id] ?? alert.issued)
        })
        alerts = combined
        if learned { persistAlertFirstSeen() }
    }

    // MARK: - Scheduling and measurement

    private func shouldAttempt(_ id: SourceID, force: Bool) -> Bool {
        // Offline means offline even for a forced refresh: URLSession would
        // only burn every source's backoff and overwrite the cached picture.
        if isOffline { return false }
        let now = Date()
        let status = statuses[id] ?? SourceStatus(id: id)
        if let next = status.nextAttempt, next > now {
            // A 4xx contract failure is parked for six hours. A manual force
            // may retry ordinary transient backoff, but never this park.
            if status.message?.contains("Disabled after HTTP") == true { return false }
            if !force { return false }
        }
        if force { return true }
        if let last = status.lastAttempt, now.timeIntervalSince(last) < id.cadenceSeconds { return false }
        return true
    }

    private func timed<T>(
        _ id: SourceID,
        force: Bool,
        count: @escaping (T) -> Int,
        _ operation: () async throws -> T
    ) async -> T? {
        guard shouldAttempt(id, force: force) else { return nil }
        let started = Date()
        do {
            let value = try await operation()
            record(id, started: started, count: count(value), error: nil)
            return value
        } catch {
            record(id, started: started, count: 0, error: error)
            return nil
        }
    }

    private func record(_ id: SourceID, started: Date, count: Int, error: Error?) {
        var status = statuses[id] ?? SourceStatus(id: id)
        let now = Date()
        status.lastAttempt = now
        status.latencyMilliseconds = now.timeIntervalSince(started) * 1000
        if let error {
            status.consecutiveFailures += 1
            let exponent = min(status.consecutiveFailures - 1, 8)
            let base = min(60 * pow(2, Double(exponent)), 6 * 3600)
            let jitter = 0.85 + Double.random(in: 0 ... 0.3)
            status.nextAttempt = now.addingTimeInterval(base * jitter)
            status.state = status.consecutiveFailures >= 5 || status.lastSuccess == nil ? .offline : .degraded
            status.message = error.localizedDescription

            // A 4xx is a contract problem, not a transient network blip. Park the
            // source so one retired endpoint cannot burn a refresh cycle every
            // minute; the health view keeps the reason visible.
            if case SpaceZeroAPIError.badStatus(let code, _) = error,
               (400..<500).contains(code) {
                status.state = .offline
                status.nextAttempt = now.addingTimeInterval(6 * 3600)
                status.message = "Disabled after HTTP \(code). Retry is manual or after 6 h."
            }

            // Honour the server's Retry-After instead of guessing a backoff.
            if case SpaceZeroAPIError.rateLimited(let retryAfter) = error {
                let delay = max(30, retryAfter ?? base)
                status.nextAttempt = now.addingTimeInterval(delay)
                status.message = error.localizedDescription
            }
        } else {
            status.state = .online
            status.lastSuccess = now
            status.consecutiveFailures = 0
            status.nextAttempt = nil
            status.recordCount = count
            status.message = nil
        }
        statuses[id] = status

        let database = self.database
        let latency = status.latencyMilliseconds
        let message = error?.localizedDescription
        Task {
            try? await database?.recordFetch(
                source: id,
                ok: error == nil,
                latencyMilliseconds: latency,
                message: message,
                at: now
            )
        }
    }

    private func refreshUptime() async {
        guard let database, let values = try? await database.uptime(days: 7) else { return }
        for (id, value) in values {
            var status = statuses[id] ?? SourceStatus(id: id)
            status.uptime7d = value
            statuses[id] = status
        }
    }

    // MARK: - Cache

    private func apply(_ cache: SnapshotCache) {
        kp = cache.kp
        wind = cache.wind
        scales = cache.scales
        flares = cache.flares
        xray = cache.xray
        swpcAlerts = cache.swpcAlerts
        protons = cache.protons
        closeApproaches = cache.closeApproaches
        risks = cache.risks
        scoutObjects = cache.scout
        fireballs = cache.fireballs
        launches = cache.launches
        papers = cache.papers
        blackHolePapers = cache.blackHolePapers
        news = cache.news
        snapiNews = cache.snapiNews
        gwEvents = cache.gwEvents
        exoplanetCount = cache.exoplanetCount
        orbits = cache.orbits
        launchStatuses = cache.launchStatuses
        for status in cache.statuses { statuses[status.id] = status }
        lastSync = cache.savedAt
        if let intelligence = cache.intelligence {
            items = applyDomainOverrides(to: intelligence)
        } else {
            rebuildIntelligence()
        }
        rebuildAlerts()
    }

    private func persistSnapshot() async {
        guard let database else { return }
        let cache = SnapshotCache(
            savedAt: lastSync ?? Date(),
            kp: kp,
            wind: wind,
            scales: scales,
            flares: flares,
            xray: xray,
            swpcAlerts: swpcAlerts,
            protons: protons,
            closeApproaches: closeApproaches,
            risks: risks,
            scout: scoutObjects,
            fireballs: fireballs,
            launches: launches,
            papers: papers,
            blackHolePapers: blackHolePapers,
            news: news,
            snapiNews: snapiNews,
            gwEvents: gwEvents,
            exoplanetCount: exoplanetCount,
            orbits: orbits,
            statuses: SourceID.allCases.map { status(for: $0) },
            launchStatuses: launchStatuses,
            intelligence: items
        )
        if let data = try? encoder.encode(cache) {
            try? await database.saveCache(data, key: "snapshot.v2")
        }
        try? await database.upsert(items)
        let cutoff = Date().addingTimeInterval(-Double(max(1, settings.retainDays)) * 86_400)
        try? await database.pruneItems(olderThan: cutoff)
        archiveCount = (try? await database.itemCount()) ?? archiveCount
    }

    // MARK: - Notifications

    private func processNotifications() async {
        let now = Date()
        if !primedAlerts {
            seenAlerts.formUnion(alerts.filter { $0.issued < now.addingTimeInterval(-86_400) }.map(\.id))
            primedAlerts = true
            persistSeenAlerts()
            if let data = try? encoder.encode(true) {
                let database = self.database
                Task { try? await database?.saveCache(data, key: "alerts.primed.v1") }
            }
            return
        }

        guard settings.notificationsEnabled else { return }
        let eligible = alerts.filter {
            !seenAlerts.contains($0.id) &&
            now.timeIntervalSince($0.issued) < 86_400 &&
            settings.allowsNotifications(for: $0.domain, at: now)
        }
        guard !eligible.isEmpty else { return }

        for alert in Analysis.notificationSelection(eligible, limit: 6) {
            await NotificationService.shared.post(
                title: alert.title,
                body: alert.message,
                identifier: alert.id,
                domain: alert.domain
            )
            seenAlerts.insert(alert.id)
        }
        persistSeenAlerts()
    }
}

// MARK: - Render and test seam

@MainActor
public extension SpaceZeroStore {
    /// Applies a cached snapshot without touching the network. Used by the render tool and tests.
    func applySnapshotForTesting(_ cache: SnapshotCache) {
        apply(cache)
    }
}
