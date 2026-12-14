import XCTest
@testable import SpaceZeroKit

final class IntelligenceEngineTests: XCTestCase {
    private let now = DateParsing.parse("2026-12-05T09:00:00Z")!

    func testGazetteerCoversThePlan() {
        XCTAssertGreaterThanOrEqual(IntelligenceEngine.gazetteerEntryCount, 250)
        let hits = Gazetteer.matches(in: "The Event Horizon Telescope measured the M87 black hole shadow.")
        XCTAssertTrue(hits.contains { $0.domain == .blackHole })
        XCTAssertTrue(hits.contains { $0.entity == "Event Horizon Telescope" })
    }

    func testBlackHoleNewsIsClassifiedAndExplained() {
        let item = IntelItem(
            id: "news:test-bh",
            title: "Event Horizon Telescope resolves the black hole shadow in Sagittarius A*",
            summary: "New millimetre observations constrain the accretion disk around the Milky Way's supermassive black hole.",
            source: "NASA",
            published: now.addingTimeInterval(-3600),
            domain: .news,
            epistemic: .confirmed
        )
        let enriched = IntelligenceEngine.enrich([item], now: now)
        XCTAssertEqual(enriched.count, 1)
        XCTAssertEqual(enriched[0].domain, .blackHole)
        XCTAssertNotNil(enriched[0].reason)
        XCTAssertTrue(enriched[0].reason?.localizedCaseInsensitiveContains("black hole") == true)
        XCTAssertNotNil(enriched[0].payloadHash)
        XCTAssertEqual(enriched[0].payloadHash?.count, 16)
    }

    func testSolarAndMissionSourcePrior() {
        let solar = IntelItem(
            id: "news:solar",
            title: "X-class solar flare triggers geomagnetic storm watch",
            summary: "NOAA SWPC warns of coronal mass ejection effects and aurora.",
            source: "NASA",
            published: now,
            domain: .news,
            epistemic: .confirmed
        )
        let mission = IntelItem(
            id: "news:mission",
            title: "SpaceX Falcon 9 launches Europa Clipper toward Jupiter",
            summary: "The spacecraft begins its cruise after an orbital launch from Kennedy Space Center.",
            source: "NASA",
            published: now,
            domain: .news,
            epistemic: .confirmed
        )
        let enriched = IntelligenceEngine.enrich([solar, mission], now: now)
        XCTAssertEqual(enriched.first { $0.id == "news:solar" }?.domain, .solar)
        XCTAssertEqual(enriched.first { $0.id == "news:mission" }?.domain, .mission)
    }

    func testDeduplicationMergesSameStoryAndKeepsProvenance() {
        let first = IntelItem(
            id: "news:one",
            title: "NASA confirms water ice in a lunar polar crater",
            summary: "The agency reported the measurement from an orbiting instrument.",
            source: "NASA",
            url: "https://www.nasa.gov/story",
            published: now,
            domain: .news,
            epistemic: .confirmed
        )
        let second = IntelItem(
            id: "snapi:two",
            title: "NASA confirms water ice in a lunar polar crater",
            summary: "Secondary coverage of the same announcement.",
            source: "SNAPI · Example",
            url: "https://example.org/story",
            published: now.addingTimeInterval(600),
            domain: .news,
            epistemic: .confirmed,
            tags: ["aggregator"]
        )
        let result = IntelligenceEngine.deduplicate([first, second])
        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result[0].id, "news:one")
        XCTAssertTrue(result[0].alsoReportedBy?.contains("SNAPI · Example") == true)
        XCTAssertTrue(result[0].metrics.contains { $0.label == "Also reported by" })
    }

    func testCanonicalURLAndSimHashStability() {
        XCTAssertEqual(
            IntelligenceEngine.canonicalURL("https://www.Example.org/a/b/?utm_source=x#frag"),
            "example.org/a/b"
        )
        let a = IntelligenceEngine.simHash("A measured black hole shadow")
        let b = IntelligenceEngine.simHash("A measured black hole shadow")
        XCTAssertEqual(a, b)
        XCTAssertEqual(IntelligenceEngine.hamming(a, b), 0)
    }

    func testWatchTopicBoostsAndTags() {
        let item = IntelItem(
            id: "news:topic",
            title: "Europa Clipper completes a trajectory correction",
            summary: "The mission fired its thrusters en route to Jupiter.",
            source: "NASA",
            published: now,
            domain: .news,
            epistemic: .confirmed
        )
        let plain = IntelligenceEngine.enrich([item], now: now)[0]
        let watched = IntelligenceEngine.enrich([item], watchTopics: ["Europa Clipper"], now: now)[0]
        XCTAssertGreaterThan(watched.priority, plain.priority)
        XCTAssertTrue(watched.tags.contains("topic: Europa Clipper"))
        XCTAssertTrue(watched.reason?.contains("watch topic") == true)
    }

    func testPriorityDecaysWithAge() {
        let recent = IntelItem(id: "news:recent", title: "A new black hole measurement", summary: "", source: "NASA", published: now, domain: .news, epistemic: .confirmed)
        let old = IntelItem(id: "news:old", title: "A new black hole measurement", summary: "", source: "NASA", published: now.addingTimeInterval(-14 * 86_400), domain: .news, epistemic: .confirmed)
        let recentResult = IntelligenceEngine.classify(recent, now: now)
        let oldResult = IntelligenceEngine.classify(old, now: now)
        XCTAssertGreaterThan(recentResult.priority, oldResult.priority)
    }
}

final class AlertRuleTests: XCTestCase {
    private let now = DateParsing.parse("2026-12-05T09:00:00Z")!

    private func build(
        launches: [Launch] = [],
        scout: [ScoutObject] = [],
        protons: [ProtonSample] = [],
        gw: [GravitationalWaveEvent] = [],
        risks: [SentryRisk] = [],
        items: [IntelItem] = [],
        topics: [String] = []
    ) -> [SpaceAlert] {
        Analysis.buildAlerts(
            kp: [],
            flares: [],
            closeApproaches: [],
            risks: risks,
            swpc: [],
            settings: AppSettings(),
            launches: launches,
            scout: scout,
            protons: protons,
            gw: gw,
            items: items,
            topics: topics,
            now: now
        )
    }

    func testSentryRollupCapsTheFirehose() {
        let risks = (0..<10).map { index in
            SentryRisk(
                id: "rollup-\(index)",
                designation: "2026 R\(index)",
                fullname: "2026 R\(index)",
                impactDate: now,
                impactWindow: "2069–2122",
                impactProbability: 2e-4 + Double(index) * 1e-6,
                palermoScale: -1,
                torinoScale: 0,
                energyMegatons: nil
            )
        }
        let alerts = build(risks: risks)
        XCTAssertEqual(alerts.filter { $0.id.hasPrefix("sentry-rollup-") }.count, 6)
        XCTAssertTrue(alerts.contains { $0.id == "sentry-summary" })
    }

    func testNotificationSelectionInterleavesDomains() {
        let neo = (0..<8).map { index in
            SpaceAlert(
                id: "neo-\(index)",
                title: "NEO \(index)",
                message: "",
                issued: now,
                severity: .warning,
                domain: .neo,
                source: "Test"
            )
        }
        let solar = SpaceAlert(
            id: "solar-one",
            title: "Solar",
            message: "",
            issued: now,
            severity: .critical,
            domain: .solar,
            source: "Test"
        )
        let selected = Analysis.notificationSelection(neo + [solar], limit: 6)
        XCTAssertEqual(selected.count, 6)
        XCTAssertTrue(selected.contains { $0.id == "solar-one" })
    }

    func testLaunchLeadTimeAlert() {
        let launch = Launch(
            id: "launch-1",
            name: "Test flight",
            net: now.addingTimeInterval(12 * 3600),
            status: "Go for launch",
            statusAbbrev: "Go",
            provider: "Test provider",
            vehicle: "Test vehicle",
            pad: "Pad 1",
            location: "Earth"
        )
        let alerts = build(launches: [launch])
        XCTAssertTrue(alerts.contains { $0.id.hasPrefix("launch-launch-1") })
        XCTAssertEqual(alerts.first { $0.id.hasPrefix("launch-") }?.relatedItemID, "launch:launch-1")
    }

    func testScoutProtonAndGWAlerts() {
        let scout = ScoutObject(objectName: "2026 AA", moidAU: 0.005, closeApproachAU: 0.01, lastRun: now)
        let proton = ProtonSample(time: now.addingTimeInterval(-600), fluxPFU: 25)
        let gw = GravitationalWaveEvent(id: "S261205a", created: now.addingTimeInterval(-3600), far: 1e-8, group: "CBC", pipeline: "pycbc", instruments: "H1,L1", isOffline: false)
        let alerts = build(scout: [scout], protons: [proton], gw: [gw])
        XCTAssertTrue(alerts.contains { $0.id.hasPrefix("scout-") })
        XCTAssertTrue(alerts.contains { $0.id.hasPrefix("proton-") })
        XCTAssertTrue(alerts.contains { $0.id.hasPrefix("gw-") })
    }

    func testWatchTopicAlertLinksToItem() {
        let item = IntelItem(
            id: "news:topic-item",
            title: "Europa Clipper adjusts course",
            summary: "A routine correction.",
            source: "NASA",
            published: now,
            domain: .mission,
            epistemic: .confirmed
        )
        let alerts = build(items: [item], topics: ["Europa Clipper"])
        XCTAssertTrue(alerts.contains { $0.relatedItemID == "news:topic-item" && $0.title.contains("Watch topic") })
    }

    func testQuietHoursAndDomainGate() {
        var settings = AppSettings()
        settings.notificationsEnabled = true
        settings.quietHoursEnabled = true
        settings.quietStartHour = 23
        settings.quietEndHour = 7
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let night = calendar.date(from: DateComponents(year: 2026, month: 12, day: 5, hour: 2))!
        let noon = calendar.date(from: DateComponents(year: 2026, month: 12, day: 5, hour: 12))!
        XCTAssertFalse(settings.allowsNotifications(for: .solar, at: night, calendar: calendar))
        XCTAssertTrue(settings.allowsNotifications(for: .solar, at: noon, calendar: calendar))
        settings.notifySolar = false
        XCTAssertFalse(settings.allowsNotifications(for: .solar, at: noon, calendar: calendar))
        XCTAssertTrue(settings.allowsNotifications(for: .neo, at: noon, calendar: calendar))
        settings.notifyNews = false
        XCTAssertFalse(settings.allowsNotifications(for: .news, at: noon, calendar: calendar))
        XCTAssertFalse(settings.allowsNotifications(for: .general, at: noon, calendar: calendar))
    }

    func testURLAllowlistRejectsNonWebSchemes() {
        XCTAssertNil(SpaceZeroStore.safeWebURL("file:///etc/passwd"))
        XCTAssertNil(SpaceZeroStore.safeWebURL("javascript:alert(1)"))
        XCTAssertNil(SpaceZeroStore.safeWebURL("example.com/story"))
        XCTAssertEqual(SpaceZeroStore.safeWebURL("https://example.com/story")?.host, "example.com")
        XCTAssertEqual(SpaceZeroStore.safeWebURL("http://example.com/story")?.scheme, "http")
    }

    func testGraceDBDateFormat() {
        let date = DateParsing.parse("2025-11-18 12:41:31 UTC")
        XCTAssertNotNil(date)
        XCTAssertEqual(SpaceFormat.utcTimestamp.string(from: date!), "2025-11-18 12:41")
    }

    @MainActor
    func testAlertFirstSeenSurvivesRuleRebuild() throws {
        let store = SpaceZeroStore(database: try ArchiveDatabase(path: ":memory:"), autostart: false)
        let launch = Launch(
            id: "first-seen",
            name: "First-seen flight",
            // rebuildAlerts() reads the wall clock, so anchor the NET to it.
            // A fixed date here goes stale once the calendar passes it.
            net: Date().addingTimeInterval(2 * 3600),
            status: "Go",
            statusAbbrev: "Go",
            provider: "Test",
            vehicle: "Test",
            pad: "Pad",
            location: "Earth"
        )
        store.launches = [launch]
        store.rebuildAlerts()
        guard let id = store.alerts.first?.id else { return XCTFail("launch alert missing") }
        let old = Date(timeIntervalSince1970: 1_700_000_000)
        store.alertFirstSeen[id] = old
        store.rebuildAlerts()
        XCTAssertEqual(store.alerts.first(where: { $0.id == id })?.issued, old)
    }
}

final class ArchiveSearchTests: XCTestCase {
    func testFTSPrefixSearchAndUptimeLog() async throws {
        let database = try ArchiveDatabase(path: ":memory:")
        let blackHole = IntelItem(
            id: "test:fts:1",
            title: "A supermassive black hole shadow",
            summary: "Event Horizon Telescope measurement of M87.",
            source: "NASA",
            published: Date(timeIntervalSince1970: 1_800_000_000),
            domain: .blackHole,
            epistemic: .confirmed
        )
        let planet = IntelItem(
            id: "test:fts:2",
            title: "An exoplanet atmosphere survey",
            summary: "Transmission spectroscopy of a warm Neptune.",
            source: "arXiv",
            published: Date(timeIntervalSince1970: 1_800_000_100),
            domain: .research,
            epistemic: .preliminary
        )
        try await database.upsert([blackHole, planet])
        let hits = try await database.searchItems("black hole")
        XCTAssertEqual(hits.count, 1)
        XCTAssertEqual(hits[0].id, "test:fts:1")
        let prefix = try await database.searchItems("exopl")
        XCTAssertEqual(prefix.first?.id, "test:fts:2")

        try await database.recordFetch(source: .jplCad, ok: true, latencyMilliseconds: 120, message: nil)
        try await database.recordFetch(source: .jplCad, ok: false, latencyMilliseconds: 500, message: "HTTP 500")
        let uptime = try await database.uptime(days: 7)
        XCTAssertEqual(uptime[.jplCad] ?? 0, 50, accuracy: 0.01)
        let logCount = try await database.fetchLogCount()
        XCTAssertEqual(logCount, 2)
        let integrity = try await database.integrityCheck()
        XCTAssertTrue(integrity)

        try await database.setItemOverride(id: "test:fts:1", domain: .solar)
        let overrides = try await database.loadItemOverrides()
        XCTAssertEqual(overrides["test:fts:1"], .solar)
        try await database.clearItemOverride(id: "test:fts:1")
        let cleared = try await database.loadItemOverrides()
        XCTAssertTrue(cleared.isEmpty)
    }

    @MainActor
    func testStoreSearchArchiveUsesFTS() async throws {
        let database = try ArchiveDatabase(path: ":memory:")
        try await database.upsert([
            IntelItem(
                id: "test:store-search",
                title: "A supermassive black hole shadow",
                summary: "Event Horizon Telescope measurement.",
                source: "NASA",
                published: Date(),
                domain: .blackHole,
                epistemic: .confirmed
            )
        ])
        let store = SpaceZeroStore(database: database, autostart: false)
        let hits = await store.searchArchive("black hole")
        XCTAssertEqual(hits.first?.id, "test:store-search")
    }

    @MainActor
    func testStoreAppliesDomainOverrideImmediately() throws {
        let store = SpaceZeroStore(database: try ArchiveDatabase(path: ":memory:"), autostart: false)
        let item = IntelItem(
            id: "test:override",
            title: "A solar flare observation",
            summary: "An X-class event.",
            source: "NOAA",
            published: Date(),
            domain: .solar,
            epistemic: .confirmed
        )
        store.items = [item]
        store.selected = item
        store.setDomainOverride(.research, for: item)
        XCTAssertEqual(store.items.first?.domain, .research)
        XCTAssertEqual(store.selected?.domain, .research)
        XCTAssertEqual(store.selected?.reason, "User override · manually re-tagged as Research.")
        XCTAssertTrue(store.selected?.tags.contains("user-override") == true)
        store.clearDomainOverride(for: item)
        XCTAssertEqual(store.selected?.domain, .solar)
        XCTAssertFalse(store.hasDomainOverride(item.id))
    }
}
