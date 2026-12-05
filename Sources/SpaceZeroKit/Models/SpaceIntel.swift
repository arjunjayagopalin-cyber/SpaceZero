import Foundation

// MARK: - JPL Scout

/// A recently discovered candidate from JPL's Scout hazard-assessment system.
/// Scout publishes its own MOID and close-approach estimates; nothing here is
/// re-derived or extrapolated.
public struct ScoutObject: Identifiable, Codable, Hashable {
    public var objectName: String
    public var moidAU: Double?
    public var closeApproachAU: Double?
    public var absoluteMagnitude: Double?
    public var arcDays: Double?
    public var observations: Int
    public var lastRun: Date?
    public var ephemerisDate: Date?
    public var neoScore: Int
    public var rating: Int

    public var id: String { objectName }

    public init(
        objectName: String,
        moidAU: Double? = nil,
        closeApproachAU: Double? = nil,
        absoluteMagnitude: Double? = nil,
        arcDays: Double? = nil,
        observations: Int = 0,
        lastRun: Date? = nil,
        ephemerisDate: Date? = nil,
        neoScore: Int = 0,
        rating: Int = 0
    ) {
        self.objectName = objectName
        self.moidAU = moidAU
        self.closeApproachAU = closeApproachAU
        self.absoluteMagnitude = absoluteMagnitude
        self.arcDays = arcDays
        self.observations = observations
        self.lastRun = lastRun
        self.ephemerisDate = ephemerisDate
        self.neoScore = neoScore
        self.rating = rating
    }

    public var moidLabel: String {
        guard let moidAU else { return "MOID pending" }
        if moidAU < 0.001 { return String(format: "%.5f AU", moidAU) }
        return String(format: "%.3f AU", moidAU)
    }

    public var closeApproachLabel: String {
        guard let closeApproachAU else { return "No close approach in fit" }
        return String(format: "%.3f AU · %.2f LD", closeApproachAU, closeApproachAU * 389.172)
    }

    public var arcLabel: String {
        guard let arcDays else { return "\(observations) obs" }
        return String(format: "%.1f d arc · %d obs", arcDays, observations)
    }

    public var absoluteMagnitudeLabel: String {
        absoluteMagnitude.map { String(format: "H %.1f", $0) } ?? "H —"
    }

    /// Scout's own NEO score is used as the confidence signal; the UI does not
    /// turn it into a probability.
    public var isPriorityCandidate: Bool {
        (moidAU ?? 1) <= 0.05 && neoScore >= 50
    }
}

// MARK: - JPL Fireball

public struct FireballEvent: Identifiable, Codable, Hashable {
    public var date: Date
    public var energyKilotons: Double?
    public var impactEnergyKilotons: Double?
    public var latitude: Double?
    public var longitude: Double?
    public var altitudeKM: Double?
    public var velocityKMS: Double?

    public var id: String {
        "\(date.timeIntervalSince1970)-\(latitude ?? 0)-\(longitude ?? 0)"
    }

    public init(
        date: Date,
        energyKilotons: Double? = nil,
        impactEnergyKilotons: Double? = nil,
        latitude: Double? = nil,
        longitude: Double? = nil,
        altitudeKM: Double? = nil,
        velocityKMS: Double? = nil
    ) {
        self.date = date
        self.energyKilotons = energyKilotons
        self.impactEnergyKilotons = impactEnergyKilotons
        self.latitude = latitude
        self.longitude = longitude
        self.altitudeKM = altitudeKM
        self.velocityKMS = velocityKMS
    }

    public var energyLabel: String {
        guard let energyKilotons else { return "Energy not published" }
        if energyKilotons >= 1 { return String(format: "%.1f kt", energyKilotons) }
        return String(format: "%.2f kt", energyKilotons)
    }

    public var locationLabel: String {
        guard let latitude, let longitude else { return "Location not published" }
        return String(format: "%.1f°%@  %.1f°%@",
                      abs(latitude), latitude >= 0 ? "N" : "S",
                      abs(longitude), longitude >= 0 ? "E" : "W")
    }

    public var altitudeLabel: String {
        altitudeKM.map { String(format: "%.0f km altitude", $0) } ?? "Altitude —"
    }
}

// MARK: - GOES proton flux

public struct ProtonSample: Identifiable, Codable, Hashable {
    public var time: Date
    public var fluxPFU: Double

    public var id: Date { time }

    public init(time: Date, fluxPFU: Double) {
        self.time = time
        self.fluxPFU = fluxPFU
    }

    /// NOAA S-scale onset for ≥10 MeV integral protons.
    public var radiationStormScale: Int {
        if fluxPFU >= 100_000 { return 5 }
        if fluxPFU >= 10_000 { return 4 }
        if fluxPFU >= 1_000 { return 3 }
        if fluxPFU >= 100 { return 2 }
        if fluxPFU >= 10 { return 1 }
        return 0
    }
}

// MARK: - GraceDB

/// A LIGO–Virgo–KAGRA production superevent. `category == Production` is
/// enforced at the query level; simulated MDC events never enter this type.
public struct GravitationalWaveEvent: Identifiable, Codable, Hashable {
    public var id: String
    public var created: Date
    public var far: Double
    public var group: String
    public var pipeline: String
    public var instruments: String
    public var isOffline: Bool
    public var labels: [String]

    public init(
        id: String,
        created: Date,
        far: Double,
        group: String,
        pipeline: String,
        instruments: String,
        isOffline: Bool,
        labels: [String] = []
    ) {
        self.id = id
        self.created = created
        self.far = far
        self.group = group
        self.pipeline = pipeline
        self.instruments = instruments
        self.isOffline = isOffline
        self.labels = labels
    }

    public var farPerYear: Double { far * 31_557_600 }

    public var farLabel: String {
        if far <= 0 { return "FAR —" }
        if farPerYear < 1 { return String(format: "FAR %.2f /yr", farPerYear) }
        return String(format: "FAR %.0f /yr", farPerYear)
    }

    public var instrumentsLabel: String {
        instruments.isEmpty ? "Detector network not published" : instruments.replacingOccurrences(of: ",", with: " · ")
    }

    public var gracedbURL: String { "https://gracedb.ligo.org/superevents/\(id)/" }
}

// MARK: - Crossref

public struct CrossrefRecord: Codable, Hashable {
    public var doi: String
    public var title: String
    public var container: String
    public var citationCount: Int
    public var published: Date?

    public init(doi: String, title: String, container: String, citationCount: Int, published: Date? = nil) {
        self.doi = doi
        self.title = title
        self.container = container
        self.citationCount = citationCount
        self.published = published
    }

    public var citationLabel: String {
        citationCount == 1 ? "1 citation" : "\(citationCount) citations"
    }
}

// MARK: - NASA image library

public struct ImageryRecord: Codable, Hashable {
    public var id: String
    public var title: String
    public var imageURL: String
    public var pageURL: String
    public var center: String

    public init(id: String, title: String, imageURL: String, pageURL: String, center: String) {
        self.id = id
        self.title = title
        self.imageURL = imageURL
        self.pageURL = pageURL
        self.center = center
    }
}

// MARK: - Exoplanet Archive

public struct ExoplanetCount: Codable, Hashable {
    public var confirmedPlanets: Int
    public var fetchedAt: Date

    public init(confirmedPlanets: Int, fetchedAt: Date = Date()) {
        self.confirmedPlanets = confirmedPlanets
        self.fetchedAt = fetchedAt
    }
}
