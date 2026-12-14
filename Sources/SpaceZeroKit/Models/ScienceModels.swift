import SwiftUI

// MARK: - Navigation

public enum AppSection: String, CaseIterable, Identifiable, Codable, Sendable {
    case overview, liveFeed, alerts, blackHoles, threats, missions, research, watchlist, sources, archive

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .overview: return "Overview"
        case .liveFeed: return "Live Feed"
        case .alerts: return "Alerts"
        case .blackHoles: return "Black Holes"
        case .threats: return "Space Threats"
        case .missions: return "Missions"
        case .research: return "Research"
        case .watchlist: return "Watchlist"
        case .sources: return "Sources"
        case .archive: return "Archive & Settings"
        }
    }

    public var subtitle: String {
        switch self {
        case .overview: return "Global space intelligence"
        case .liveFeed: return "Verified source stream"
        case .alerts: return "Threshold breaches and advisories"
        case .blackHoles: return "Event horizon observations"
        case .threats: return "NEOs, solar weather and impact risk"
        case .missions: return "Launches and spacecraft"
        case .research: return "New astrophysics preprints"
        case .watchlist: return "Your monitored objects"
        case .sources: return "Feed integrity and licensing"
        case .archive: return "History, export and preferences"
        }
    }

    public var icon: String {
        switch self {
        case .overview: return "square.grid.2x2.fill"
        case .liveFeed: return "dot.radiowaves.left.and.right"
        case .alerts: return "bell.badge.fill"
        case .blackHoles: return "circle.dotted"
        case .threats: return "exclamationmark.triangle.fill"
        case .missions: return Brand.launchSymbol
        case .research: return "atom"
        case .watchlist: return "bookmark.fill"
        case .sources: return "antenna.radiowaves.left.and.right"
        case .archive: return "archivebox.fill"
        }
    }

    public var shortcut: Character? {
        switch self {
        case .overview: return "1"
        case .liveFeed: return "2"
        case .alerts: return "3"
        case .blackHoles: return "4"
        case .threats: return "5"
        case .missions: return "6"
        case .research: return "7"
        case .watchlist: return "8"
        case .sources: return "9"
        case .archive: return "0"
        }
    }

    public enum Group: String, CaseIterable, Identifiable {
        case command = "Command"
        case domains = "Domains"
        case personal = "Personal & System"
        public var id: String { rawValue }

        public var sections: [AppSection] {
            switch self {
            case .command: return [.overview, .liveFeed, .alerts]
            case .domains: return [.blackHoles, .threats, .missions, .research]
            case .personal: return [.watchlist, .sources, .archive]
            }
        }
    }
}

// MARK: - Epistemic status

/// The trust layer. SpaceZero never presents a projection as a measurement.
public enum Epistemic: String, CaseIterable, Identifiable, Codable, Sendable {
    case confirmed, predicted, preliminary

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .confirmed: return "Confirmed"
        case .predicted: return "Predicted"
        case .preliminary: return "Preliminary"
        }
    }

    public var icon: String {
        switch self {
        case .confirmed: return "checkmark.seal.fill"
        case .predicted: return "chart.line.uptrend.xyaxis"
        case .preliminary: return "flask.fill"
        }
    }

    public var color: Color {
        switch self {
        case .confirmed: return Brand.secondary
        case .predicted: return Brand.tertiary
        case .preliminary: return Brand.preliminaryViolet
        }
    }

    public var explanation: String {
        switch self {
        case .confirmed: return "Direct measurement or official confirmation from the issuing agency."
        case .predicted: return "Model output or future ephemeris. Not yet observed."
        case .preliminary: return "Preprint or unverified candidate. Awaiting independent review."
        }
    }
}

public enum Domain: String, CaseIterable, Identifiable, Codable, Sendable {
    case solar, neo, blackHole, mission, research, news, general

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .solar: return "Solar"
        case .neo: return "Near-Earth"
        case .blackHole: return "Black Holes"
        case .mission: return "Missions"
        case .research: return "Research"
        case .news: return "News"
        case .general: return "General"
        }
    }

    public var icon: String {
        switch self {
        case .solar: return "sun.max.fill"
        case .neo: return "globe.americas.fill"
        case .blackHole: return "circle.dotted"
        case .mission: return Brand.launchSymbol
        case .research: return "atom"
        case .news: return "newspaper"
        case .general: return "sparkles"
        }
    }

    public var color: Color {
        switch self {
        case .solar: return Brand.solarGold
        case .neo: return Brand.neoOrange
        case .blackHole: return Brand.preliminaryViolet
        case .mission: return Brand.primaryContainer
        case .research: return Brand.researchIndigo
        case .news: return Brand.mint
        case .general: return Brand.primary
        }
    }
}

// MARK: - Intelligence item

public struct Metric: Codable, Hashable, Identifiable {
    public var id: String { label }
    public var label: String
    public var value: String
    public var unit: String?

    public init(label: String, value: String, unit: String? = nil) {
        self.label = label
        self.value = value
        self.unit = unit
    }
}

public struct IntelItem: Identifiable, Codable, Hashable {
    public var id: String
    public var title: String
    public var summary: String
    public var source: String
    public var sourceURL: String?
    public var url: String?
    public var published: Date
    /// Set when the source only publishes a year (curated catalogue records).
    /// The UI must show the year rather than inventing a day and time.
    public var publicationYear: Int?
    public var domain: Domain
    public var epistemic: Epistemic
    public var tags: [String]
    public var metrics: [Metric]
    public var imageURL: String?
    public var priority: Double
    /// Provenance captured at ingest. Optional so archives written by earlier
    /// builds continue to decode.
    public var fetchedAt: Date?
    public var payloadHash: String?
    /// Human-readable account of the deterministic evidence that placed this
    /// record in its domain and priority band.
    public var reason: String?
    /// Populated by the SimHash deduplicator when several outlets carry one story.
    public var alsoReportedBy: [String]?

    public init(
        id: String,
        title: String,
        summary: String,
        source: String,
        sourceURL: String? = nil,
        url: String? = nil,
        published: Date,
        publicationYear: Int? = nil,
        domain: Domain,
        epistemic: Epistemic,
        tags: [String] = [],
        metrics: [Metric] = [],
        imageURL: String? = nil,
        priority: Double = 50,
        fetchedAt: Date? = nil,
        payloadHash: String? = nil,
        reason: String? = nil,
        alsoReportedBy: [String]? = nil
    ) {
        self.id = id
        self.title = title
        self.summary = summary
        self.source = source
        self.sourceURL = sourceURL
        self.url = url
        self.published = published
        self.publicationYear = publicationYear
        self.domain = domain
        self.epistemic = epistemic
        self.tags = tags
        self.metrics = metrics
        self.imageURL = imageURL
        self.priority = priority
        self.fetchedAt = fetchedAt
        self.payloadHash = payloadHash
        self.reason = reason
        self.alsoReportedBy = alsoReportedBy
    }

    public var accent: Color { domain.color }
    public var sourceHost: String {
        guard let sourceURL, let host = URL(string: sourceURL)?.host() else { return source }
        return host.replacingOccurrences(of: "www.", with: "")
    }

    public var isAggregator: Bool {
        tags.contains("aggregator") || source.hasPrefix("SNAPI")
    }
}

// MARK: - Alerts

public enum AlertSeverity: String, Codable, CaseIterable, Comparable, Sendable {
    case info, advisory, warning, critical

    public var label: String {
        switch self {
        case .info: return "Info"
        case .advisory: return "Advisory"
        case .warning: return "Warning"
        case .critical: return "Critical"
        }
    }

    public var color: Color {
        switch self {
        case .info: return Brand.primary
        case .advisory: return Brand.tertiary
        case .warning: return Brand.neoOrange
        case .critical: return Brand.error
        }
    }

    public var icon: String {
        switch self {
        case .info: return "info.circle.fill"
        case .advisory: return "exclamationmark.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .critical: return "exclamationmark.octagon.fill"
        }
    }

    private var rank: Int {
        switch self {
        case .info: return 0
        case .advisory: return 1
        case .warning: return 2
        case .critical: return 3
        }
    }

    public static func < (lhs: AlertSeverity, rhs: AlertSeverity) -> Bool { lhs.rank < rhs.rank }
}

public struct SpaceAlert: Identifiable, Codable, Hashable {
    public var id: String
    public var title: String
    public var message: String
    public var issued: Date
    public var severity: AlertSeverity
    public var domain: Domain
    public var source: String
    public var url: String?
    public var epistemic: Epistemic
    public var metrics: [Metric]
    /// Intelligence record opened when the alert is clicked.
    public var relatedItemID: String?

    public init(
        id: String,
        title: String,
        message: String,
        issued: Date,
        severity: AlertSeverity,
        domain: Domain,
        source: String,
        url: String? = nil,
        epistemic: Epistemic = .confirmed,
        metrics: [Metric] = [],
        relatedItemID: String? = nil
    ) {
        self.id = id
        self.title = title
        self.message = message
        self.issued = issued
        self.severity = severity
        self.domain = domain
        self.source = source
        self.url = url
        self.epistemic = epistemic
        self.metrics = metrics
        self.relatedItemID = relatedItemID
    }
}

// MARK: - Sources

public enum SourceID: String, Codable, CaseIterable, Identifiable, Sendable {
    case swpcKp, swpcWind, swpcXray, swpcScales, swpcAlerts, swpcProton
    case jplCad, jplSentry, jplScout, jplFireball, jplSbdb
    case launchLibrary, arxiv, arxivBlackHole, nasaNews, esaNews, esoNews
    case snapi, gracedb, exoplanet

    public var id: String { rawValue }

    /// Per-source monitoring cadence from the approved plan. The scheduler
    /// wakes every minute and only fetches a source once its cadence has
    /// elapsed, so a single global timer cannot hammer a slow endpoint.
    public var cadenceSeconds: TimeInterval {
        switch self {
        case .swpcKp, .swpcWind, .swpcXray, .swpcScales, .swpcProton: return 5 * 60
        case .swpcAlerts: return 10 * 60
        case .jplCad: return 60 * 60
        case .jplSentry, .jplFireball, .jplSbdb, .exoplanet: return 6 * 60 * 60
        case .jplScout, .launchLibrary, .nasaNews, .esaNews, .esoNews, .snapi: return 30 * 60
        case .arxiv, .arxivBlackHole: return 60 * 60
        case .gracedb: return 15 * 60
        }
    }

    public var cadenceLabel: String {
        let minutes = Int(cadenceSeconds / 60)
        if minutes < 60 { return "\(minutes) min" }
        return minutes == 60 ? "60 min" : "\(minutes / 60) h"
    }

    
}

public enum SourceState: String, Codable, Sendable {
    case online, degraded, offline, idle

    public var label: String {
        switch self {
        case .online: return "Online"
        case .degraded: return "Cached"
        case .offline: return "Offline"
        case .idle: return "Standby"
        }
    }

    public var color: Color {
        switch self {
        case .online: return Brand.secondary
        case .degraded: return Brand.tertiary
        case .offline: return Brand.error
        case .idle: return Brand.outline
        }
    }
}

public struct SourceStatus: Identifiable, Codable, Hashable {
    public var id: SourceID
    public var state: SourceState
    public var lastSuccess: Date?
    public var latencyMilliseconds: Double?
    public var recordCount: Int
    public var message: String?
    public var lastAttempt: Date?
    public var consecutiveFailures: Int
    public var nextAttempt: Date?
    /// Seven-day success ratio computed from the local fetch log.
    public var uptime7d: Double?

    public init(
        id: SourceID,
        state: SourceState = .idle,
        lastSuccess: Date? = nil,
        latencyMilliseconds: Double? = nil,
        recordCount: Int = 0,
        message: String? = nil,
        lastAttempt: Date? = nil,
        consecutiveFailures: Int = 0,
        nextAttempt: Date? = nil,
        uptime7d: Double? = nil
    ) {
        self.id = id
        self.state = state
        self.lastSuccess = lastSuccess
        self.latencyMilliseconds = latencyMilliseconds
        self.recordCount = recordCount
        self.message = message
        self.lastAttempt = lastAttempt
        self.consecutiveFailures = consecutiveFailures
        self.nextAttempt = nextAttempt
        self.uptime7d = uptime7d
    }
}

public struct SourceDescriptor: Identifiable, Hashable {
    public var id: SourceID
    public var name: String
    public var agency: String
    public var endpoint: String
    public var cadence: String
    public var license: String
    public var category: String
    public var detail: String
    /// Aggregators are labelled secondary in the reader and source list.
    public var isSecondary: Bool

    public init(
        id: SourceID,
        name: String,
        agency: String,
        endpoint: String,
        cadence: String,
        license: String,
        category: String,
        detail: String,
        isSecondary: Bool = false
    ) {
        self.id = id
        self.name = name
        self.agency = agency
        self.endpoint = endpoint
        self.cadence = cadence
        self.license = license
        self.category = category
        self.detail = detail
        self.isSecondary = isSecondary
    }
}

// MARK: - Solar science

public struct KpSample: Identifiable, Codable, Hashable {
    public var id: Date { time }
    public var time: Date
    public var kp: Double
    public var aRunning: Double

    public init(time: Date, kp: Double, aRunning: Double) {
        self.time = time
        self.kp = kp
        self.aRunning = aRunning
    }

    /// NOAA G-scale derived from the planetary K index.
    public var gScale: Int { Astronomy.gScale(kp: kp) }
    public var stormLabel: String {
        switch gScale {
        case 0: return kp >= 4 ? "Active" : "Quiet"
        case 1: return "G1 Minor"
        case 2: return "G2 Moderate"
        case 3: return "G3 Strong"
        case 4: return "G4 Severe"
        default: return "G5 Extreme"
        }
    }
}

public struct SolarWind: Codable, Hashable {
    public var time: Date
    public var speedKMS: Double
    public var bzGSM: Double?
    public var bt: Double?

    public init(time: Date, speedKMS: Double, bzGSM: Double? = nil, bt: Double? = nil) {
        self.time = time
        self.speedKMS = speedKMS
        self.bzGSM = bzGSM
        self.bt = bt
    }
}

public struct ScaleLevel: Codable, Hashable {
    public var value: Int
    public var text: String

    public init(value: Int, text: String) {
        self.value = value
        self.text = text
    }

    public var shortLabel: String { value == 0 ? "None" : "\(text.capitalized) (\(value))" }
}

public struct SolarScales: Codable, Hashable {
    public var updated: Date
    public var radioBlackouts: ScaleLevel
    public var solarRadiation: ScaleLevel
    public var geomagnetic: ScaleLevel

    public init(updated: Date, radioBlackouts: ScaleLevel, solarRadiation: ScaleLevel, geomagnetic: ScaleLevel) {
        self.updated = updated
        self.radioBlackouts = radioBlackouts
        self.solarRadiation = solarRadiation
        self.geomagnetic = geomagnetic
    }
}

public struct FlareEvent: Identifiable, Codable, Hashable {
    public var id: String { "\(time.timeIntervalSince1970)-\(classification)" }
    public var time: Date
    public var peakFlux: Double
    public var classification: String

    public init(time: Date, peakFlux: Double, classification: String) {
        self.time = time
        self.peakFlux = peakFlux
        self.classification = classification
    }

    /// The alert contract is M5+ or X. M1–M4 events are still charted and
    /// labelled, but they must not page the user.
    public var isMajor: Bool {
        if classification.hasPrefix("X") { return true }
        guard classification.hasPrefix("M"),
              let value = Double(classification.dropFirst()) else { return false }
        return value >= 5
    }
}

public struct XraySample: Identifiable, Codable, Hashable {
    public var id: Date { time }
    public var time: Date
    public var flux: Double

    public init(time: Date, flux: Double) {
        self.time = time
        self.flux = flux
    }
}

public struct SWPCAlert: Identifiable, Codable, Hashable {
    public var id: String
    public var productID: String
    public var issued: Date
    public var message: String

    public init(id: String, productID: String, issued: Date, message: String) {
        self.id = id
        self.productID = productID
        self.issued = issued
        self.message = message
    }
}

// MARK: - Near-Earth objects

public struct CloseApproach: Identifiable, Codable, Hashable {
    public var id: String
    public var designation: String
    public var fullname: String
    public var date: Date
    public var distanceAU: Double
    public var distanceMinAU: Double
    public var distanceMaxAU: Double
    public var relativeVelocityKMS: Double
    public var absoluteMagnitude: Double?

    public init(
        id: String,
        designation: String,
        fullname: String,
        date: Date,
        distanceAU: Double,
        distanceMinAU: Double,
        distanceMaxAU: Double,
        relativeVelocityKMS: Double,
        absoluteMagnitude: Double?
    ) {
        self.id = id
        self.designation = designation
        self.fullname = fullname
        self.date = date
        self.distanceAU = distanceAU
        self.distanceMinAU = distanceMinAU
        self.distanceMaxAU = distanceMaxAU
        self.relativeVelocityKMS = relativeVelocityKMS
        self.absoluteMagnitude = absoluteMagnitude
    }

    public var lunarDistance: Double { distanceAU * 389.172 }
    public var estimatedDiameterKM: Double? {
        absoluteMagnitude.map { Astronomy.diameterKM(absoluteMagnitude: $0) }
    }
    public var distanceLabel: String {
        if distanceAU < 0.001 {
            return String(format: "%.0f km", distanceAU * Astronomy.auKM)
        }
        return String(format: "%.4f AU", distanceAU)
    }
    public var isClosePass: Bool { distanceAU < 0.05 }
    public var displayName: String {
        let trimmed = fullname.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? designation : trimmed
    }
}

public struct SentryRisk: Identifiable, Codable, Hashable {
    public var id: String
    public var designation: String
    public var fullname: String
    public var impactDate: Date
    public var impactWindow: String?
    public var impactProbability: Double
    public var palermoScale: Double
    public var torinoScale: Int
    public var energyMegatons: Double?

    public init(
        id: String,
        designation: String,
        fullname: String,
        impactDate: Date,
        impactWindow: String? = nil,
        impactProbability: Double,
        palermoScale: Double,
        torinoScale: Int,
        energyMegatons: Double?
    ) {
        self.id = id
        self.designation = designation
        self.fullname = fullname
        self.impactDate = impactDate
        self.impactWindow = impactWindow
        self.impactProbability = impactProbability
        self.palermoScale = palermoScale
        self.torinoScale = torinoScale
        self.energyMegatons = energyMegatons
    }

    public var riskLabel: String {
        if palermoScale >= 0 { return "Elevated" }
        if palermoScale >= -2 { return "Monitored" }
        return "Low"
    }
}

// MARK: - Missions

public struct Launch: Identifiable, Codable, Hashable {
    public var id: String
    public var name: String
    public var net: Date
    public var status: String
    public var statusAbbrev: String
    public var provider: String
    public var vehicle: String
    public var pad: String
    public var location: String
    public var missionName: String?
    public var missionDescription: String?
    public var missionType: String?
    public var orbit: String?
    public var imageURL: String?
    public var url: String?
    public var windowStart: Date?
    public var windowEnd: Date?
    public var probability: Int?

    public init(
        id: String,
        name: String,
        net: Date,
        status: String,
        statusAbbrev: String,
        provider: String,
        vehicle: String,
        pad: String,
        location: String,
        missionName: String? = nil,
        missionDescription: String? = nil,
        missionType: String? = nil,
        orbit: String? = nil,
        imageURL: String? = nil,
        url: String? = nil,
        windowStart: Date? = nil,
        windowEnd: Date? = nil,
        probability: Int? = nil
    ) {
        self.id = id
        self.name = name
        self.net = net
        self.status = status
        self.statusAbbrev = statusAbbrev
        self.provider = provider
        self.vehicle = vehicle
        self.pad = pad
        self.location = location
        self.missionName = missionName
        self.missionDescription = missionDescription
        self.missionType = missionType
        self.orbit = orbit
        self.imageURL = imageURL
        self.url = url
        self.windowStart = windowStart
        self.windowEnd = windowEnd
        self.probability = probability
    }

    public var isUpcoming: Bool { net > Date().addingTimeInterval(-3600) }
    public var statusColor: Color {
        let lower = status.lowercased()
        if lower.contains("success") { return Brand.secondary }
        if lower.contains("failure") { return Brand.error }
        if lower.contains("hold") || lower.contains("delay") { return Brand.tertiary }
        return Brand.primary
    }
    public var countdown: String { SpaceFormat.countdown(to: net) }
}

public struct MissionInfo: Identifiable, Codable, Hashable {
    public var id: String
    public var name: String
    public var agency: String
    public var target: String
    public var launched: String
    public var status: String
    public var summary: String
    public var url: String
    public var imageURL: String?

    public init(id: String, name: String, agency: String, target: String, launched: String, status: String, summary: String, url: String, imageURL: String? = nil) {
        self.id = id
        self.name = name
        self.agency = agency
        self.target = target
        self.launched = launched
        self.status = status
        self.summary = summary
        self.url = url
        self.imageURL = imageURL
    }
}

// MARK: - Research

public struct Paper: Identifiable, Codable, Hashable {
    public var id: String
    public var title: String
    public var summary: String
    public var authors: [String]
    public var published: Date
    public var updated: Date
    public var primaryCategory: String
    public var categories: [String]
    public var url: String
    public var pdfURL: String?
    public var doi: String?
    public var citationCount: Int?

    public init(
        id: String,
        title: String,
        summary: String,
        authors: [String],
        published: Date,
        updated: Date,
        primaryCategory: String,
        categories: [String],
        url: String,
        pdfURL: String? = nil,
        doi: String? = nil,
        citationCount: Int? = nil
    ) {
        self.id = id
        self.title = title
        self.summary = summary
        self.authors = authors
        self.published = published
        self.updated = updated
        self.primaryCategory = primaryCategory
        self.categories = categories
        self.url = url
        self.pdfURL = pdfURL
        self.doi = doi
        self.citationCount = citationCount
    }

    public var authorLine: String {
        if authors.count <= 2 { return authors.joined(separator: ", ") }
        return authors.prefix(2).joined(separator: ", ") + " +\(authors.count - 2)"
    }
}

// MARK: - Black holes

public struct BlackHole: Identifiable, Codable, Hashable {
    public var id: String
    public var name: String
    public var massSolar: Double
    public var distanceParsec: Double
    public var kind: String
    public var method: String
    public var year: Int
    public var summary: String
    public var source: String
    public var sourceURL: String
    public var epistemic: Epistemic

    public init(
        id: String,
        name: String,
        massSolar: Double,
        distanceParsec: Double,
        kind: String,
        method: String,
        year: Int,
        summary: String,
        source: String,
        sourceURL: String,
        epistemic: Epistemic = .confirmed
    ) {
        self.id = id
        self.name = name
        self.massSolar = massSolar
        self.distanceParsec = distanceParsec
        self.kind = kind
        self.method = method
        self.year = year
        self.summary = summary
        self.source = source
        self.sourceURL = sourceURL
        self.epistemic = epistemic
    }

    public var shadowMicroarcseconds: Double {
        Astronomy.shadowDiameterMicroarcseconds(massSolar: massSolar, distanceParsec: distanceParsec)
    }

    /// Stellar-mass horizons are fractions of a microarcsecond; keep meaningful digits
    /// instead of rendering them all as “0.0 μas”.
    public var shadowValue: String {
        let value = shadowMicroarcseconds
        if value < 0.0001 { return "<0.0001" }
        if value < 0.01 { return String(format: "%.4f", value) }
        if value < 1 { return String(format: "%.2f", value) }
        return String(format: "%.1f", value)
    }

    public var shadowLabel: String { shadowValue + " μas" }

    public var massLabel: String {
        if massSolar >= 1e9 { return SpaceFormat.decimal(massSolar / 1e9, 2) + " billion M☉" }
        if massSolar >= 1e6 { return SpaceFormat.decimal(massSolar / 1e6, 2) + " million M☉" }
        return SpaceFormat.decimal(massSolar, 1) + " M☉"
    }

    public var distanceLabel: String {
        if distanceParsec >= 1e6 { return SpaceFormat.decimal(distanceParsec / 1e6, 2) + " Mpc" }
        if distanceParsec >= 1e3 { return SpaceFormat.decimal(distanceParsec / 1e3, 2) + " kpc" }
        return SpaceFormat.decimal(distanceParsec, 0) + " pc"
    }
}

// MARK: - Orbital mechanics models

public struct OrbitElements: Codable, Hashable {
    public var name: String
    public var semiMajorAxisAU: Double
    public var eccentricity: Double
    public var inclinationDeg: Double
    public var ascendingNodeDeg: Double
    public var argumentOfPerihelionDeg: Double
    public var meanAnomalyDeg: Double
    public var epochJulianDate: Double
    public var perihelionJulianDate: Double?

    public init(
        name: String,
        semiMajorAxisAU: Double,
        eccentricity: Double,
        inclinationDeg: Double,
        ascendingNodeDeg: Double,
        argumentOfPerihelionDeg: Double,
        meanAnomalyDeg: Double,
        epochJulianDate: Double,
        perihelionJulianDate: Double? = nil
    ) {
        self.name = name
        self.semiMajorAxisAU = semiMajorAxisAU
        self.eccentricity = eccentricity
        self.inclinationDeg = inclinationDeg
        self.ascendingNodeDeg = ascendingNodeDeg
        self.argumentOfPerihelionDeg = argumentOfPerihelionDeg
        self.meanAnomalyDeg = meanAnomalyDeg
        self.epochJulianDate = epochJulianDate
        self.perihelionJulianDate = perihelionJulianDate
    }

    public var periodYears: Double { pow(max(semiMajorAxisAU, 0.0001), 1.5) }
}

public struct PlanetPosition: Identifiable, Hashable {
    public var id: String { name }
    public var name: String
    public var xAU: Double
    public var yAU: Double
    public var zAU: Double
    public var distanceAU: Double
    public var longitudeDeg: Double
}

public struct PlanetElements: Hashable {
    public var name: String
    public var a: Double
    public var e: Double
    public var i: Double
    public var meanLongitude: Double
    public var longitudeOfPerihelion: Double
    public var longitudeOfNode: Double
    public var aRate: Double
    public var eRate: Double
    public var iRate: Double
    public var meanLongitudeRate: Double
    public var perihelionRate: Double
    public var nodeRate: Double
}

public struct PlanetInfo: Identifiable, Hashable {
    public var id: String { name }
    public var name: String
    public var color: Color
    public var diameterKM: Double
    public var moons: Int
    public var dayLength: String
    public var yearLength: String
    public var meanTemperature: String
    public var fact: String
    public var elements: PlanetElements
}

// MARK: - Watchlist

public enum WatchKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case object, mission, paper, blackHole, item

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .object: return "Object"
        case .mission: return "Mission"
        case .paper: return "Paper"
        case .blackHole: return "Black Hole"
        case .item: return "Intelligence"
        }
    }

    public var icon: String {
        switch self {
        case .object: return "circle.dotted"
        case .mission: return Brand.launchSymbol
        case .paper: return "doc.text"
        case .blackHole: return "circle.circle"
        case .item: return "newspaper"
        }
    }
}

public struct WatchEntry: Identifiable, Codable, Hashable {
    public var id: String
    public var key: String
    public var kind: WatchKind
    public var title: String
    public var subtitle: String
    public var added: Date
    public var sourceURL: String?

    public init(id: String? = nil, key: String, kind: WatchKind, title: String, subtitle: String, added: Date = Date(), sourceURL: String? = nil) {
        self.id = id ?? "\(kind.rawValue):\(key)"
        self.key = key
        self.kind = kind
        self.title = title
        self.subtitle = subtitle
        self.added = added
        self.sourceURL = sourceURL
    }
}

// MARK: - Charts

public struct ChartDatum: Identifiable, Hashable {
    public var id: Date { date }
    public var date: Date
    public var value: Double

    public init(date: Date, value: Double) {
        self.date = date
        self.value = value
    }
}

public enum ChartStyle: String {
    case solid, dashed, dotted, filled
}

public struct ChartSeries: Identifiable {
    public var id: String
    public var name: String
    public var color: Color
    public var style: ChartStyle
    public var points: [ChartDatum]
    public var unit: String

    public init(id: String, name: String, color: Color, style: ChartStyle, points: [ChartDatum], unit: String = "") {
        self.id = id
        self.name = name
        self.color = color
        self.style = style
        self.points = points
        self.unit = unit
    }
}

// MARK: - Settings

public struct AppSettings: Codable, Equatable {
    public var notificationsEnabled: Bool = false
    public var notifyKpThreshold: Double = 5
    public var notifyCloseApproachAU: Double = 0.05
    public var notifyLaunchHours: Int = 24
    public var notifyScoutMOIDAU: Double = 0.01
    public var notifyProtonPFU: Double = 10
    public var notifySolar: Bool = true
    public var notifyNEO: Bool = true
    public var notifyMissions: Bool = true
    public var notifyBlackHoles: Bool = true
    public var notifyResearch: Bool = false
    public var notifyNews: Bool = true
    public var quietHoursEnabled: Bool = false
    public var quietStartHour: Int = 23
    public var quietEndHour: Int = 7
    public var watchTopics: [String] = []
    public var launchAtLogin: Bool = false
    public var retainDays: Int = 90
    public var reduceMotion: Bool = false
    public var showInspector: Bool = true

    public init() {}

    private enum CodingKeys: String, CodingKey {
        case notificationsEnabled, notifyKpThreshold, notifyCloseApproachAU
        case notifyLaunchHours, notifyScoutMOIDAU, notifyProtonPFU
        case notifySolar, notifyNEO, notifyMissions, notifyBlackHoles, notifyResearch, notifyNews
        case quietHoursEnabled, quietStartHour, quietEndHour, watchTopics
        case launchAtLogin
        case retainDays, reduceMotion, showInspector
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = AppSettings()
        notificationsEnabled = try c.decodeIfPresent(Bool.self, forKey: .notificationsEnabled) ?? defaults.notificationsEnabled
        notifyKpThreshold = try c.decodeIfPresent(Double.self, forKey: .notifyKpThreshold) ?? defaults.notifyKpThreshold
        notifyCloseApproachAU = try c.decodeIfPresent(Double.self, forKey: .notifyCloseApproachAU) ?? defaults.notifyCloseApproachAU
        notifyLaunchHours = try c.decodeIfPresent(Int.self, forKey: .notifyLaunchHours) ?? defaults.notifyLaunchHours
        notifyScoutMOIDAU = try c.decodeIfPresent(Double.self, forKey: .notifyScoutMOIDAU) ?? defaults.notifyScoutMOIDAU
        notifyProtonPFU = try c.decodeIfPresent(Double.self, forKey: .notifyProtonPFU) ?? defaults.notifyProtonPFU
        notifySolar = try c.decodeIfPresent(Bool.self, forKey: .notifySolar) ?? defaults.notifySolar
        notifyNEO = try c.decodeIfPresent(Bool.self, forKey: .notifyNEO) ?? defaults.notifyNEO
        notifyMissions = try c.decodeIfPresent(Bool.self, forKey: .notifyMissions) ?? defaults.notifyMissions
        notifyBlackHoles = try c.decodeIfPresent(Bool.self, forKey: .notifyBlackHoles) ?? defaults.notifyBlackHoles
        notifyResearch = try c.decodeIfPresent(Bool.self, forKey: .notifyResearch) ?? defaults.notifyResearch
        notifyNews = try c.decodeIfPresent(Bool.self, forKey: .notifyNews) ?? defaults.notifyNews
        quietHoursEnabled = try c.decodeIfPresent(Bool.self, forKey: .quietHoursEnabled) ?? defaults.quietHoursEnabled
        quietStartHour = try c.decodeIfPresent(Int.self, forKey: .quietStartHour) ?? defaults.quietStartHour
        quietEndHour = try c.decodeIfPresent(Int.self, forKey: .quietEndHour) ?? defaults.quietEndHour
        watchTopics = try c.decodeIfPresent([String].self, forKey: .watchTopics) ?? defaults.watchTopics
        launchAtLogin = try c.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? defaults.launchAtLogin
        retainDays = try c.decodeIfPresent(Int.self, forKey: .retainDays) ?? defaults.retainDays
        reduceMotion = try c.decodeIfPresent(Bool.self, forKey: .reduceMotion) ?? defaults.reduceMotion
        showInspector = try c.decodeIfPresent(Bool.self, forKey: .showInspector) ?? defaults.showInspector
    }

    /// Per-domain delivery gate plus quiet hours. Alert generation is unaffected;
    /// this only controls whether macOS is allowed to interrupt the user.
    public func allowsNotifications(for domain: Domain, at date: Date, calendar: Calendar = .current) -> Bool {
        guard notificationsEnabled else { return false }
        switch domain {
        case .solar: guard notifySolar else { return false }
        case .neo: guard notifyNEO else { return false }
        case .mission: guard notifyMissions else { return false }
        case .blackHole: guard notifyBlackHoles else { return false }
        case .research: guard notifyResearch else { return false }
        case .news, .general: guard notifyNews else { return false }
        }
        guard quietHoursEnabled else { return true }
        let hour = calendar.component(.hour, from: date)
        if quietStartHour == quietEndHour { return true }
        if quietStartHour < quietEndHour {
            return !(hour >= quietStartHour && hour < quietEndHour)
        }
        return !(hour >= quietStartHour || hour < quietEndHour)
    }
}

public struct SnapshotCache: Codable {
    public var savedAt: Date
    public var kp: [KpSample]
    public var wind: SolarWind?
    public var scales: SolarScales?
    public var flares: [FlareEvent]
    public var xray: [XraySample]
    public var swpcAlerts: [SWPCAlert]
    public var protons: [ProtonSample]
    public var closeApproaches: [CloseApproach]
    public var risks: [SentryRisk]
    public var scout: [ScoutObject]
    public var fireballs: [FireballEvent]
    public var launches: [Launch]
    public var papers: [Paper]
    public var blackHolePapers: [Paper]
    public var news: [IntelItem]
    public var snapiNews: [IntelItem]
    public var gwEvents: [GravitationalWaveEvent]
    public var exoplanetCount: Int?
    public var orbits: [String: OrbitElements]
    public var statuses: [SourceStatus]
    public var launchStatuses: [String: String]
    /// Enriched records are cached alongside the raw arrays so a relaunch does
    /// not re-stamp provenance or re-run classification over old data.
    public var intelligence: [IntelItem]? = nil

    public init(
        savedAt: Date,
        kp: [KpSample],
        wind: SolarWind?,
        scales: SolarScales?,
        flares: [FlareEvent],
        xray: [XraySample],
        swpcAlerts: [SWPCAlert],
        protons: [ProtonSample] = [],
        closeApproaches: [CloseApproach],
        risks: [SentryRisk],
        scout: [ScoutObject] = [],
        fireballs: [FireballEvent] = [],
        launches: [Launch],
        papers: [Paper],
        blackHolePapers: [Paper],
        news: [IntelItem],
        snapiNews: [IntelItem] = [],
        gwEvents: [GravitationalWaveEvent] = [],
        exoplanetCount: Int? = nil,
        orbits: [String: OrbitElements],
        statuses: [SourceStatus],
        launchStatuses: [String: String] = [:],
        intelligence: [IntelItem]? = nil
    ) {
        self.savedAt = savedAt
        self.kp = kp
        self.wind = wind
        self.scales = scales
        self.flares = flares
        self.xray = xray
        self.swpcAlerts = swpcAlerts
        self.protons = protons
        self.closeApproaches = closeApproaches
        self.risks = risks
        self.scout = scout
        self.fireballs = fireballs
        self.launches = launches
        self.papers = papers
        self.blackHolePapers = blackHolePapers
        self.news = news
        self.snapiNews = snapiNews
        self.gwEvents = gwEvents
        self.exoplanetCount = exoplanetCount
        self.orbits = orbits
        self.statuses = statuses
        self.launchStatuses = launchStatuses
        self.intelligence = intelligence
    }
}
