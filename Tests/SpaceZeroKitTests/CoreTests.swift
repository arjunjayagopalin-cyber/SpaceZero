import XCTest
@testable import SpaceZeroKit

final class AstronomyTests: XCTestCase {
    func testPlanetaryEphemerisAtJ2000() {
        let j2000 = Astronomy.date(julianDate: Astronomy.j2000)
        let positions = Astronomy.planetaryPositions(at: j2000)
        XCTAssertEqual(positions.count, 8)
        guard let earth = positions.first(where: { $0.name == "Earth" }) else {
            return XCTFail("Earth missing from ephemeris")
        }
        XCTAssertGreaterThan(earth.distanceAU, 0.97)
        XCTAssertLessThan(earth.distanceAU, 1.02)
        XCTAssertTrue(earth.longitudeDeg.isFinite)

        guard let mercury = positions.first(where: { $0.name == "Mercury" }) else {
            return XCTFail("Mercury missing from ephemeris")
        }
        XCTAssertGreaterThan(mercury.distanceAU, 0.30)
        XCTAssertLessThan(mercury.distanceAU, 0.48)

        guard let neptune = positions.first(where: { $0.name == "Neptune" }) else {
            return XCTFail("Neptune missing from ephemeris")
        }
        XCTAssertGreaterThan(neptune.distanceAU, 29)
        XCTAssertLessThan(neptune.distanceAU, 31)
    }

    func testOrbitPropagationStaysBetweenPerihelionAndAphelion() {
        let orbit = OrbitElements(
            name: "433",
            semiMajorAxisAU: 1.458,
            eccentricity: 0.223,
            inclinationDeg: 10.8,
            ascendingNodeDeg: 304.3,
            argumentOfPerihelionDeg: 178.9,
            meanAnomalyDeg: 320.2,
            epochJulianDate: 2_460_000.5
        )
        let position = Astronomy.position(for: orbit, at: Astronomy.date(julianDate: orbit.epochJulianDate))
        let radius = sqrt(position.x * position.x + position.y * position.y + position.z * position.z)
        let perihelion = orbit.semiMajorAxisAU * (1 - orbit.eccentricity)
        let aphelion = orbit.semiMajorAxisAU * (1 + orbit.eccentricity)
        XCTAssertGreaterThanOrEqual(radius, perihelion - 1e-6)
        XCTAssertLessThanOrEqual(radius, aphelion + 1e-6)
    }

    func testFlareClassification() {
        XCTAssertEqual(Astronomy.flareClass(flux: 1e-5), "M1.0")
        XCTAssertEqual(Astronomy.flareClass(flux: 1.2e-4), "X1.2")
        XCTAssertEqual(Astronomy.flareClass(flux: 3e-7), "B3.0")
        XCTAssertEqual(Astronomy.flareClass(flux: 5e-9), "A1.0")
    }

    func testGeomagneticScale() {
        XCTAssertEqual(Astronomy.gScale(kp: 3.33), 0)
        XCTAssertEqual(Astronomy.gScale(kp: 5), 1)
        XCTAssertEqual(Astronomy.gScale(kp: 6.5), 2)
        XCTAssertEqual(Astronomy.gScale(kp: 7), 3)
        XCTAssertEqual(Astronomy.gScale(kp: 8.5), 4)
        XCTAssertEqual(Astronomy.gScale(kp: 9), 5)
    }

    func testBlackHoleShadowScalesWithMassAndDistance() {
        guard let sgr = Catalog.blackHoles.first(where: { $0.id == "sgr-a" }),
              let m87 = Catalog.blackHoles.first(where: { $0.id == "m87" }) else {
            return XCTFail("Catalog missing reference black holes")
        }
        XCTAssertEqual(sgr.shadowMicroarcseconds, 53.3, accuracy: 0.4)
        XCTAssertEqual(m87.shadowMicroarcseconds, 39.7, accuracy: 0.6)
        XCTAssertEqual(Catalog.blackHoles.first(where: { $0.id == "cygnus-x1" })?.shadowValue, "0.0010")
    }

    func testCatalogueUsesYearOnlyDatesAndReadableShadowMetric() {
        guard let cygnus = Catalog.blackHoleItems().first(where: { $0.id == "bh:cygnus-x1" }) else {
            return XCTFail("Catalogue missing Cygnus X-1 item")
        }
        XCTAssertEqual(cygnus.publicationYear, 2021)
        XCTAssertEqual(cygnus.metrics.first(where: { $0.label == "Shadow Ø (derived)" })?.value, "0.0010 μas")

        guard let lmc = Catalog.blackHoles.first(where: { $0.id == "lmc-x3" }) else {
            return XCTFail("Catalogue missing LMC X-3")
        }
        XCTAssertEqual(lmc.shadowValue, "<0.0001")
    }

    func testEverySourceHasADescriptor() {
        XCTAssertEqual(Catalog.sources.count, SourceID.allCases.count)
        XCTAssertTrue(Catalog.sources.contains { $0.id == .esaNews })
        XCTAssertTrue(Catalog.sources.contains { $0.id == .esoNews })
    }
}

final class ParserTests: XCTestCase {
    func testCADAndRSSDateFormats() {
        let cad = DateParsing.parse("2026-Dec-05 02:13")
        XCTAssertNotNil(cad)
        XCTAssertEqual(SpaceFormat.utcTimestamp.string(from: cad!), "2026-12-05 02:13")

        XCTAssertNotNil(DateParsing.parse("Fri, 04 Dec 2026 12:00:00 +0000"))
        XCTAssertNotNil(DateParsing.parse("2026-12-04T18:00:00Z"))
        XCTAssertNotNil(DateParsing.parse("2026-12-04"))
        XCTAssertNil(DateParsing.parse("not a date"))
    }

    func testArxivAtomParsing() throws {
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <feed xmlns="http://www.w3.org/2005/Atom">
          <entry>
            <id>http://arxiv.org/abs/2612.00001v1</id>
            <updated>2026-12-04T19:00:00Z</updated>
            <published>2026-12-04T18:00:00Z</published>
            <title>A test black hole in a synthetic sky</title>
            <summary>We report a synthetic measurement used to verify the SpaceZero parser.</summary>
            <author><name>Ada Lovelace</name></author>
            <author><name>Alan Turing</name></author>
            <link href="http://arxiv.org/abs/2612.00001v1" rel="alternate" type="text/html"/>
            <link title="pdf" href="http://arxiv.org/pdf/2612.00001v1" rel="related" type="application/pdf"/>
            <category term="astro-ph.HE" scheme="http://arxiv.org/schemas/atom"/>
          </entry>
        </feed>
        """
        let entries = try ArxivFeedParser().parse(Data(xml.utf8))
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries[0].title, "A test black hole in a synthetic sky")
        XCTAssertEqual(entries[0].authors, ["Ada Lovelace", "Alan Turing"])
        XCTAssertEqual(entries[0].primaryCategory, "astro-ph.HE")
        XCTAssertEqual(entries[0].url, "http://arxiv.org/abs/2612.00001v1")
        XCTAssertEqual(entries[0].pdfURL, "http://arxiv.org/pdf/2612.00001v1")
        XCTAssertEqual(entries[0].published, DateParsing.parse("2026-12-04T18:00:00Z"))
    }

    func testRSSParsing() throws {
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <rss version="2.0">
          <channel>
            <title>NASA</title>
            <item>
              <title>Test release</title>
              <link>https://example.org/release</link>
              <description><![CDATA[<p>A verified release.</p><img src="https://example.org/image.jpg">]]></description>
              <pubDate>Fri, 04 Dec 2026 12:00:00 +0000</pubDate>
              <category>Science</category>
            </item>
          </channel>
        </rss>
        """
        let entries = try RSSFeedParser().parse(Data(xml.utf8))
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries[0].title, "Test release")
        XCTAssertEqual(entries[0].link, "https://example.org/release")
        XCTAssertEqual(entries[0].imageURL, "https://example.org/image.jpg")
        XCTAssertEqual(entries[0].category, "Science")
        XCTAssertNotNil(entries[0].pubDate)
    }

    func testTextSanitizerStripsMarkupAndDetectsImages() {
        let html = "<p>Hello <strong>world</strong></p><img src=\"https://example.org/a.jpg\">"
        XCTAssertEqual(TextSanitizer.plainText(html), "Hello world")
        XCTAssertEqual(TextSanitizer.firstImage(in: html), "https://example.org/a.jpg")
        XCTAssertTrue(TextSanitizer.containsBlackHoleKeywords("A new black hole shadow"))
        XCTAssertFalse(TextSanitizer.containsBlackHoleKeywords("A new exoplanet atmosphere"))
    }
}

final class AnalysisTests: XCTestCase {
    private let now = DateParsing.parse("2026-12-05T09:00:00Z")!

    func testFlarePeakDetection() {
        let samples = [
            XraySample(time: now.addingTimeInterval(-3600), flux: 2e-7),
            XraySample(time: now.addingTimeInterval(-1800), flux: 3e-6),
            XraySample(time: now.addingTimeInterval(-1200), flux: 1.2e-5),
            XraySample(time: now.addingTimeInterval(-600), flux: 4e-6),
            XraySample(time: now, flux: 2e-6)
        ]
        let flares = Analysis.detectFlares(from: samples)
        XCTAssertEqual(flares.count, 1)
        XCTAssertEqual(flares[0].classification, "M1.2")
    }

    func testAlertsRespectThresholds() {
        var settings = AppSettings()
        settings.notifyKpThreshold = 5
        settings.notifyCloseApproachAU = 0.05

        let kp = [KpSample(time: now.addingTimeInterval(-3600), kp: 5.67, aRunning: 12)]
        let approach = CloseApproach(
            id: "cad-test",
            designation: "2026 XF1",
            fullname: "(2026 XF1)",
            date: now.addingTimeInterval(8 * 3600),
            distanceAU: 0.0013,
            distanceMinAU: 0.0012,
            distanceMaxAU: 0.0014,
            relativeVelocityKMS: 10.4,
            absoluteMagnitude: 20
        )
        let alerts = Analysis.buildAlerts(
            kp: kp,
            flares: [],
            closeApproaches: [approach],
            risks: [],
            swpc: [],
            settings: settings,
            now: now
        )
        XCTAssertTrue(alerts.contains { $0.id.hasPrefix("kp-") })
        XCTAssertTrue(alerts.contains { $0.id.contains("cad-test") })
        XCTAssertTrue(alerts.contains { $0.severity == .critical })
    }

    func testFaintCloseApproachDoesNotAlert() {
        let approach = CloseApproach(
            id: "cad-faint",
            designation: "2026 FAINT",
            fullname: "(2026 FAINT)",
            date: now.addingTimeInterval(8 * 3600),
            distanceAU: 0.001,
            distanceMinAU: 0.001,
            distanceMaxAU: 0.001,
            relativeVelocityKMS: 8,
            absoluteMagnitude: 27
        )
        let alerts = Analysis.buildAlerts(
            kp: [], flares: [], closeApproaches: [approach], risks: [], swpc: [],
            settings: AppSettings(), now: now
        )
        XCTAssertFalse(alerts.contains { $0.id.contains("cad-faint") })
    }

    func testOnlyM5AndXFlareAreMajor() {
        XCTAssertFalse(FlareEvent(time: now, peakFlux: 1e-5, classification: "M1.2").isMajor)
        XCTAssertFalse(FlareEvent(time: now, peakFlux: 5e-5, classification: "M4.9").isMajor)
        XCTAssertTrue(FlareEvent(time: now, peakFlux: 1e-4, classification: "M5.0").isMajor)
        XCTAssertTrue(FlareEvent(time: now, peakFlux: 1e-3, classification: "X1.0").isMajor)
    }

    func testSentryBelowProbabilityThresholdDoesNotAlert() {
        let risk = SentryRisk(
            id: "sentry-below",
            designation: "2026 BELOW",
            fullname: "2026 BELOW",
            impactDate: now,
            impactWindow: "2069–2122",
            impactProbability: 9e-5,
            palermoScale: 0.4,
            torinoScale: 1,
            energyMegatons: 120
        )
        let alerts = Analysis.buildAlerts(
            kp: [], flares: [], closeApproaches: [], risks: [risk], swpc: [],
            settings: AppSettings(), now: now
        )
        XCTAssertFalse(alerts.contains { $0.id.hasPrefix("sentry-") })
    }

    func testSentryAlertUsesImpactWindowNotPlaceholderDate() {
        let risk = SentryRisk(
            id: "sentry-test",
            designation: "2026 TEST",
            fullname: "2026 TEST",
            impactDate: now,
            impactWindow: "2069–2122",
            impactProbability: 1.2e-4,
            palermoScale: 0.4,
            torinoScale: 1,
            energyMegatons: 120
        )
        let alerts = Analysis.buildAlerts(
            kp: [],
            flares: [],
            closeApproaches: [],
            risks: [risk],
            swpc: [],
            settings: AppSettings(),
            now: now
        )
        guard let alert = alerts.first(where: { $0.id.hasPrefix("sentry-") }) else {
            return XCTFail("Sentry alert missing")
        }
        XCTAssertTrue(alert.message.contains("2069–2122"))
        XCTAssertFalse(alert.message.contains(SpaceFormat.dayAndMonth(now)))
    }

    func testActivitySeriesCoversWindow() {
        let approach = CloseApproach(
            id: "cad-axis",
            designation: "2026 AA",
            fullname: "(2026 AA)",
            date: now.addingTimeInterval(2 * 86_400),
            distanceAU: 0.02,
            distanceMinAU: 0.02,
            distanceMaxAU: 0.02,
            relativeVelocityKMS: 12,
            absoluteMagnitude: 26
        )
        let paper = Paper(
            id: "arxiv:test",
            title: "An exoplanet test",
            summary: "Test",
            authors: ["Test"],
            published: now,
            updated: now,
            primaryCategory: "astro-ph.EP",
            categories: ["astro-ph.EP"],
            url: "https://arxiv.org/abs/test"
        )
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let series = Analysis.activitySeries(
            closeApproaches: [approach],
            papers: [paper],
            days: 14,
            now: now,
            calendar: utc
        )
        XCTAssertEqual(series.count, 3)
        XCTAssertEqual(series[0].points.count, 14)
        XCTAssertEqual(series[1].points.reduce(0) { $0 + $1.value }, 1)
        XCTAssertEqual(series[2].points.reduce(0) { $0 + $1.value }, 1)
    }
}

final class ArchiveTests: XCTestCase {
    func testArchiveRoundTrip() async throws {
        let database = try ArchiveDatabase(path: ":memory:")
        let item = IntelItem(
            id: "test:1",
            title: "A verified test object",
            summary: "Synthetic record for the archive test suite.",
            source: "Test source",
            sourceURL: "https://example.org",
            url: "https://example.org/record",
            published: Date(timeIntervalSince1970: 1_800_000_000),
            domain: .neo,
            epistemic: .confirmed,
            tags: ["test", "neo"],
            metrics: [Metric(label: "Distance", value: "0.01 AU")]
        )

        try await database.upsert([item])
        let countAfterInsert = try await database.itemCount()
        XCTAssertEqual(countAfterInsert, 1)
        let matches = try await database.searchItems("verified test")
        XCTAssertEqual(matches.first?.id, "test:1")

        let second = IntelItem(
            id: "test:2",
            title: "A newly cached object",
            summary: "Second record for archive ordering.",
            source: "Test source",
            sourceURL: "https://example.org",
            published: Date(timeIntervalSince1970: 1_700_000_000),
            domain: .mission,
            epistemic: .predicted
        )
        try await database.upsert([second])
        let ordered = try await database.loadItems()
        XCTAssertEqual(ordered.first?.id, "test:2")

        let watch = WatchEntry(key: "test:1", kind: .object, title: "Test object", subtitle: "0.01 AU")
        try await database.saveWatchlist([watch])
        let loaded = try await database.loadWatchlist()
        XCTAssertEqual(loaded.count, 1)
        XCTAssertEqual(loaded.first?.key, "test:1")

        let payload = Data("cache-payload".utf8)
        try await database.saveCache(payload, key: "test.cache")
        let cached = try await database.loadCache(key: "test.cache")
        XCTAssertEqual(cached, payload)

        try await database.clearItems()
        let countAfterClear = try await database.itemCount()
        XCTAssertEqual(countAfterClear, 0)
    }
}
