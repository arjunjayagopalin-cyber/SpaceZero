import Foundation

public enum SpaceZeroAPIError: LocalizedError, Equatable {
    case badStatus(Int, String)
    case invalidPayload(String)
    case parsing(String)
    case transport(String)
    case rateLimited(retryAfter: TimeInterval?)

    public var errorDescription: String? {
        switch self {
        case .badStatus(let code, let host): return "HTTP \(code) from \(host)."
        case .invalidPayload(let detail): return detail
        case .parsing(let detail): return detail
        case .transport(let detail): return detail
        case .rateLimited(let retryAfter):
            if let retryAfter, retryAfter > 0 {
                return "Source rate limit reached. Retry in \(Int(retryAfter.rounded())) s. Cached data remains available."
            }
            return "Source rate limit reached. Cached data remains available."
        }
    }
}

/// Keyless, free scientific feeds. No API keys, no paid services.
public struct SpaceZeroAPI {
    private let session: URLSession

    public init() {
        // A private, cookie-free session. URLSession's protocol cache supplies
        // conditional revalidation (If-None-Match / If-Modified-Since), while
        // one connection per host keeps the client inside JPL's single-in-flight
        // fair-use rule and prevents accidental parallel crawls.
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 25
        config.timeoutIntervalForResource = 40
        config.httpMaximumConnectionsPerHost = 1
        config.requestCachePolicy = .useProtocolCachePolicy
        // Relative disk paths follow the process working directory. Resolve
        // an absolute caches path so Finder-launched and sandboxed builds use
        // the same durable cache.
        let cacheDirectory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        config.urlCache = URLCache(
            memoryCapacity: 12 * 1_024 * 1_024,
            diskCapacity: 64 * 1_024 * 1_024,
            diskPath: cacheDirectory.appendingPathComponent("SpaceZeroHTTP", isDirectory: true).path
        )
        config.httpShouldSetCookies = false
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.waitsForConnectivity = false
        self.session = URLSession(configuration: config)
    }

    // MARK: Endpoints

    private enum URLString {
        static let kp = "https://services.swpc.noaa.gov/products/noaa-planetary-k-index.json"
        static let windSpeed = "https://services.swpc.noaa.gov/products/summary/solar-wind-speed.json"
        static let windMag = "https://services.swpc.noaa.gov/products/summary/solar-wind-mag-field.json"
        static let xray = "https://services.swpc.noaa.gov/json/goes/primary/xrays-1-day.json"
        static let scales = "https://services.swpc.noaa.gov/products/noaa-scales.json"
        static let alerts = "https://services.swpc.noaa.gov/products/alerts.json"
        static let protons = "https://services.swpc.noaa.gov/json/goes/primary/integral-protons-6-hour.json"
        static let cad = "https://ssd-api.jpl.nasa.gov/cad.api"
        static let sentry = "https://ssd-api.jpl.nasa.gov/sentry.api"
        static let scout = "https://ssd-api.jpl.nasa.gov/scout.api"
        static let fireball = "https://ssd-api.jpl.nasa.gov/fireball.api"
        static let sbdb = "https://ssd-api.jpl.nasa.gov/sbdb.api"
        static let launches = "https://ll.thespacedevs.com/2.3.0/launches/upcoming/"
        static let arxiv = "https://export.arxiv.org/api/query"
        static let nasa = "https://www.nasa.gov/feed/"
        static let esa = "https://www.esa.int/rss/latest-news-homepage.rss"
        static let eso = "https://www.eso.org/public/news/feed/"
        static let snapi = "https://api.spaceflightnewsapi.net/v4/articles/"
        static let gracedb = "https://gracedb.ligo.org/api/superevents/"
        static let exoplanetTAP = "https://exoplanetarchive.ipac.caltech.edu/TAP/sync"
        static let nasaImages = "https://images-api.nasa.gov/search"
        static let nasaAsset = "https://images-api.nasa.gov/asset"
        static let crossref = "https://api.crossref.org/works"
    }

    // MARK: Public feeds

    public func fetchKp() async throws -> [KpSample] {
        let data = try await data(from: URLString.kp)
        let root = try json(data)
        let rows = arrayOfDictionaries(root)
        var samples: [KpSample] = []
        for row in rows {
            guard let time = DateParsing.parse(string(row["time_tag"])),
                  let kp = double(row["Kp"]) else { continue }
            samples.append(KpSample(time: time, kp: kp, aRunning: double(row["a_running"]) ?? 0))
        }
        guard !samples.isEmpty else { throw SpaceZeroAPIError.invalidPayload("SWPC Kp index returned no samples.") }
        return samples.sorted { $0.time < $1.time }
    }

    public func fetchSolarWind() async throws -> SolarWind {
        let speedData = try await data(from: URLString.windSpeed)
        let speedJSON = try json(speedData)
        let speedRows = arrayOfDictionaries(speedJSON)
        guard let latest = speedRows.last,
              let speed = double(latest["proton_speed"]),
              let time = DateParsing.parse(string(latest["time_tag"])) else {
            throw SpaceZeroAPIError.invalidPayload("SWPC solar wind summary returned no sample.")
        }

        var bz: Double?
        var bt: Double?
        if let magData = try? await data(from: URLString.windMag),
           let magJSON = try? json(magData),
           let mag = arrayOfDictionaries(magJSON).last {
            bz = double(mag["bz_gsm"])
            bt = double(mag["bt"])
        }
        return SolarWind(time: time, speedKMS: speed, bzGSM: bz, bt: bt)
    }

    public func fetchXray() async throws -> [XraySample] {
        let data = try await data(from: URLString.xray)
        let rows = arrayOfDictionaries(try json(data))
        var samples: [XraySample] = []
        for row in rows {
            guard (string(row["energy"]) ?? "") == "0.1-0.8nm" else { continue }
            let flux = double(row["observed_flux"]) ?? double(row["flux"])
            guard let flux, flux > 0, let time = DateParsing.parse(string(row["time_tag"])) else { continue }
            samples.append(XraySample(time: time, flux: flux))
        }
        guard !samples.isEmpty else { throw SpaceZeroAPIError.invalidPayload("GOES X-ray feed returned no 0.1–0.8 nm samples.") }
        // De-duplicate identical timestamps and sort.
        var unique: [Date: XraySample] = [:]
        for sample in samples { unique[sample.time] = sample }
        return unique.values.sorted { $0.time < $1.time }
    }

    public func fetchScales() async throws -> SolarScales {
        let data = try await data(from: URLString.scales)
        let root = dictionary(try json(data))
        guard let current = root["0"] as? [String: Any] else {
            throw SpaceZeroAPIError.invalidPayload("SWPC scales response has no current day.")
        }
        let updated = DateParsing.parse("\(string(current["DateStamp"]) ?? "") \(string(current["TimeStamp"]) ?? "")") ?? Date()
        return SolarScales(
            updated: updated,
            radioBlackouts: scaleLevel(current["R"]),
            solarRadiation: scaleLevel(current["S"]),
            geomagnetic: scaleLevel(current["G"])
        )
    }

    public func fetchSWPCAlerts() async throws -> [SWPCAlert] {
        let data = try await data(from: URLString.alerts)
        let rows = arrayOfDictionaries(try json(data))
        var alerts: [SWPCAlert] = []
        for row in rows {
            guard let product = string(row["product_id"]),
                  let issued = DateParsing.parse(string(row["issue_datetime"])),
                  let message = string(row["message"]), !message.isEmpty else { continue }
            let id = "swpc-\(product)-\(Int(issued.timeIntervalSince1970))"
            alerts.append(SWPCAlert(id: id, productID: product, issued: issued, message: message))
        }
        return alerts.sorted { $0.issued > $1.issued }
    }

    public func fetchCloseApproaches(days: Int = 60, maxDistanceAU: Double = 0.2, limit: Int = 250) async throws -> [CloseApproach] {
        // Use absolute calendar dates: a literal "+60" in the query string is decoded
        // as a space by the CNEOS API and rejected with HTTP 400.
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd"
        let start = Date()
        var components = URLComponents(string: URLString.cad)!
        components.queryItems = [
            URLQueryItem(name: "date-min", value: formatter.string(from: start)),
            URLQueryItem(name: "date-max", value: formatter.string(from: start.addingTimeInterval(Double(days) * 86_400))),
            URLQueryItem(name: "dist-max", value: String(maxDistanceAU)),
            URLQueryItem(name: "sort", value: "date"),
            URLQueryItem(name: "fullname", value: "true"),
            URLQueryItem(name: "limit", value: String(limit))
        ]
        guard let url = components.url else { throw SpaceZeroAPIError.invalidPayload("Unable to build CNEOS close-approach request.") }
        let data = try await data(from: url)
        let root = dictionary(try json(data))
        guard let fields = root["fields"] as? [String],
              let rows = root["data"] as? [[Any]] else {
            throw SpaceZeroAPIError.invalidPayload("CNEOS close approach payload is missing fields or data.")
        }
        let index = Dictionary(uniqueKeysWithValues: fields.enumerated().map { ($1, $0) })
        guard let desIndex = index["des"], let dateIndex = index["cd"], let distanceIndex = index["dist"] else {
            throw SpaceZeroAPIError.invalidPayload("CNEOS close approach payload changed schema.")
        }
        var results: [CloseApproach] = []
        for row in rows {
            guard row.count > max(desIndex, max(dateIndex, distanceIndex)),
                  let designation = row[desIndex] as? String,
                  let date = DateParsing.parse(row[dateIndex] as? String),
                  let distance = double(row[distanceIndex]), distance > 0 else { continue }
            let fullname = index["fullname"].flatMap { $0 < row.count ? (row[$0] as? String) : nil } ?? designation
            let jd = index["jd"].flatMap { $0 < row.count ? (row[$0] as? String) : nil } ?? "\(date.timeIntervalSince1970)"
            let minDistance = index["dist_min"].flatMap { $0 < row.count ? double(row[$0]) : nil } ?? distance
            let maxDistance = index["dist_max"].flatMap { $0 < row.count ? double(row[$0]) : nil } ?? distance
            let velocity = index["v_rel"].flatMap { $0 < row.count ? double(row[$0]) : nil } ?? 0
            let h = index["h"].flatMap { $0 < row.count ? double(row[$0]) : nil }
            results.append(CloseApproach(
                id: "cad-\(designation)-\(jd)",
                designation: designation,
                fullname: fullname.trimmingCharacters(in: .whitespacesAndNewlines),
                date: date,
                distanceAU: distance,
                distanceMinAU: minDistance,
                distanceMaxAU: maxDistance,
                relativeVelocityKMS: velocity,
                absoluteMagnitude: h
            ))
        }
        return results.sorted { $0.date < $1.date }
    }

    public func fetchScout() async throws -> [ScoutObject] {
        let data = try await data(from: URLString.scout)
        let root = dictionary(try json(data))
        guard let rows = root["data"] as? [[String: Any]] else {
            throw SpaceZeroAPIError.invalidPayload("JPL Scout returned no candidate list.")
        }
        var results: [ScoutObject] = []
        for row in rows {
            guard let name = string(row["objectName"]), !name.isEmpty else { continue }
            results.append(ScoutObject(
                objectName: name,
                moidAU: double(row["moid"]),
                closeApproachAU: double(row["caDist"]),
                absoluteMagnitude: double(row["H"]),
                arcDays: double(row["arc"]),
                observations: Int(double(row["nObs"]) ?? 0),
                lastRun: DateParsing.parse(string(row["lastRun"])),
                ephemerisDate: DateParsing.parse(string(row["tEphem"])),
                neoScore: Int(double(row["neoScore"]) ?? 0),
                rating: Int(double(row["rating"]) ?? 0)
            ))
        }
        guard !results.isEmpty else {
            throw SpaceZeroAPIError.invalidPayload("JPL Scout returned no parsable candidates.")
        }
        return results.sorted { ($0.moidAU ?? 1) < ($1.moidAU ?? 1) }
    }

    public func fetchFireballs(limit: Int = 60) async throws -> [FireballEvent] {
        var components = URLComponents(string: URLString.fireball)!
        components.queryItems = [URLQueryItem(name: "limit", value: String(limit))]
        guard let url = components.url else {
            throw SpaceZeroAPIError.invalidPayload("Unable to build JPL fireball request.")
        }
        let data = try await data(from: url)
        let root = dictionary(try json(data))
        guard let fields = root["fields"] as? [String],
              let rows = root["data"] as? [[Any]] else {
            throw SpaceZeroAPIError.invalidPayload("JPL fireball payload changed schema.")
        }
        let index = Dictionary(uniqueKeysWithValues: fields.enumerated().map { ($1, $0) })
        guard let dateIndex = index["date"] else {
            throw SpaceZeroAPIError.invalidPayload("JPL fireball payload has no date field.")
        }

        func value(_ row: [Any], _ key: String) -> Any? {
            guard let position = index[key], position < row.count else { return nil }
            return row[position]
        }

        var events: [FireballEvent] = []
        for row in rows {
            guard dateIndex < row.count,
                  let date = DateParsing.parse(string(row[dateIndex])) else { continue }
            var latitude = double(value(row, "lat"))
            if (string(value(row, "lat-dir")) ?? "").uppercased() == "S" { latitude = latitude.map { -$0 } }
            var longitude = double(value(row, "lon"))
            if (string(value(row, "lon-dir")) ?? "").uppercased() == "W" { longitude = longitude.map { -$0 } }
            events.append(FireballEvent(
                date: date,
                energyKilotons: double(value(row, "energy")),
                impactEnergyKilotons: double(value(row, "impact-e")),
                latitude: latitude,
                longitude: longitude,
                altitudeKM: double(value(row, "alt")),
                velocityKMS: double(value(row, "vel"))
            ))
        }
        guard !events.isEmpty else {
            throw SpaceZeroAPIError.invalidPayload("JPL fireball feed returned no parsable events.")
        }
        return events.sorted { $0.date > $1.date }
    }

    public func fetchProtonFlux() async throws -> [ProtonSample] {
        let data = try await data(from: URLString.protons)
        let rows = arrayOfDictionaries(try json(data))
        var samples: [ProtonSample] = []
        for row in rows {
            guard (string(row["energy"]) ?? "") == ">=10 MeV",
                  let flux = double(row["flux"]),
                  let time = DateParsing.parse(string(row["time_tag"])) else { continue }
            samples.append(ProtonSample(time: time, fluxPFU: flux))
        }
        guard !samples.isEmpty else {
            throw SpaceZeroAPIError.invalidPayload("GOES proton feed returned no ≥10 MeV samples.")
        }
        var unique: [Date: ProtonSample] = [:]
        for sample in samples { unique[sample.time] = sample }
        return unique.values.sorted { $0.time < $1.time }
    }

    public func fetchSentryRisks() async throws -> [SentryRisk] {
        // The default listing already contains every known object and arrives in ~1 s.
        // `all=1` expands every virtual impactor (48k rows) and takes ~25 s on this API.
        guard let url = URL(string: URLString.sentry) else { throw SpaceZeroAPIError.invalidPayload("Unable to build Sentry request.") }
        let data = try await data(from: url)
        let root = dictionary(try json(data))
        let rows = arrayOfDictionaries(root["data"])
        var byObject: [String: SentryRisk] = [:]
        for row in rows {
            guard let designation = string(row["des"]),
                  let probability = double(row["ip"]),
                  let palermo = double(row["ps_cum"] ?? row["ps_max"]),
                  let window = string(row["range"]),
                  let startYear = Int(window.prefix(4)) else { continue }
            var components = DateComponents()
            components.year = startYear
            components.month = 1
            components.day = 1
            components.timeZone = TimeZone(identifier: "UTC")
            let date = Calendar(identifier: .gregorian).date(from: components) ?? Date()
            let torino = Int(double(row["ts_max"]) ?? 0)
            let risk = SentryRisk(
                id: "sentry-\(designation)-\(window)",
                designation: designation,
                fullname: (string(row["fullname"]) ?? designation).trimmingCharacters(in: .whitespacesAndNewlines),
                impactDate: date,
                impactWindow: window,
                impactProbability: probability,
                palermoScale: palermo,
                torinoScale: torino,
                energyMegatons: nil
            )
            if let existing = byObject[designation], existing.palermoScale >= risk.palermoScale { continue }
            byObject[designation] = risk
        }
        return byObject.values.sorted { $0.palermoScale > $1.palermoScale }
    }

    public func fetchGWEvents(limit: Int = 30) async throws -> [GravitationalWaveEvent] {
        var components = URLComponents(string: URLString.gracedb)!
        components.queryItems = [
            URLQueryItem(name: "format", value: "json"),
            // Production only. This is the boundary that keeps simulated MDC
            // candidates out of SpaceZero entirely.
            URLQueryItem(name: "query", value: "category: Production"),
            URLQueryItem(name: "order_by", value: "-created"),
            URLQueryItem(name: "per_page", value: String(limit))
        ]
        guard let url = components.url else {
            throw SpaceZeroAPIError.invalidPayload("Unable to build GraceDB request.")
        }
        let data = try await data(from: url)
        let root = dictionary(try json(data))
        let rows = arrayOfDictionaries(root["superevents"])
        var events: [GravitationalWaveEvent] = []
        for row in rows {
            guard let id = string(row["superevent_id"]),
                  (string(row["category"]) ?? "") == "Production",
                  let created = DateParsing.parse(string(row["created"])) else { continue }
            let preferred = dictionary(row["preferred_event_data"])
            let far = double(preferred["far"]) ?? double(row["far"]) ?? 1
            let offline = (preferred["offline"] as? Bool) ?? (row["offline"] as? Bool) ?? false
            events.append(GravitationalWaveEvent(
                id: id,
                created: created,
                far: far,
                group: string(preferred["group"]) ?? "CBC",
                pipeline: string(preferred["pipeline"]) ?? "—",
                instruments: string(preferred["instruments"]) ?? "",
                isOffline: offline,
                labels: (row["labels"] as? [String]) ?? []
            ))
        }
        guard !events.isEmpty else {
            throw SpaceZeroAPIError.invalidPayload("GraceDB returned no Production superevents.")
        }
        // GraceDB currently caps per_page at 100 regardless of the requested
        // value; keep the app's own limit deterministic.
        return Array(events.sorted { $0.created > $1.created }.prefix(limit))
    }

    public func fetchSnapiNews(limit: Int = 30) async throws -> [IntelItem] {
        var components = URLComponents(string: URLString.snapi)!
        components.queryItems = [
            URLQueryItem(name: "limit", value: String(limit)),
            URLQueryItem(name: "ordering", value: "-published_at")
        ]
        guard let url = components.url else {
            throw SpaceZeroAPIError.invalidPayload("Unable to build SNAPI request.")
        }
        let data = try await data(from: url)
        let root = dictionary(try json(data))
        let rows = arrayOfDictionaries(root["results"])
        var items: [IntelItem] = []
        for row in rows {
            guard let id = string(row["id"]),
                  let title = string(row["title"]),
                  let link = string(row["url"]),
                  let published = DateParsing.parse(string(row["published_at"])) else { continue }
            let newsSite = string(row["news_site"]) ?? "SNAPI"
            var summary = TextSanitizer.plainText(string(row["summary"]) ?? "")
            summary = summary.replacingOccurrences(
                of: "The post .* appeared first on .*$",
                with: "",
                options: [.regularExpression, .caseInsensitive]
            ).trimmingCharacters(in: .whitespacesAndNewlines)
            if summary.isEmpty { summary = "Secondary coverage via \(newsSite)." }
            let image = string(row["image_url"]).flatMap { $0.hasPrefix("https://") ? $0 : nil }
            items.append(IntelItem(
                id: "snapi:\(id)",
                title: TextSanitizer.collapse(title),
                summary: TextSanitizer.excerpt(summary, limit: 300),
                source: "SNAPI · \(newsSite)",
                sourceURL: "https://api.spaceflightnewsapi.net/v4/articles/\(id)/",
                url: link,
                published: published,
                domain: .news,
                epistemic: .confirmed,
                tags: ["aggregator", newsSite],
                metrics: [Metric(label: "Publisher", value: newsSite)],
                imageURL: image,
                priority: 46
            ))
        }
        guard !items.isEmpty else {
            throw SpaceZeroAPIError.invalidPayload("SNAPI returned no parsable articles.")
        }
        return items.sorted { $0.published > $1.published }
    }

    public func fetchExoplanetCount() async throws -> Int {
        var components = URLComponents(string: URLString.exoplanetTAP)!
        components.queryItems = [
            // pscomppars is the confirmed-planet composite table. The raw `ps`
            // table has multiple parameter rows per planet (~40k), so counting it
            // would mislabel the result as a planet count.
            URLQueryItem(name: "query", value: "select count(*) from pscomppars"),
            URLQueryItem(name: "format", value: "json")
        ]
        guard let url = components.url else {
            throw SpaceZeroAPIError.invalidPayload("Unable to build Exoplanet Archive request.")
        }
        let data = try await data(from: url)
        guard let rows = try json(data) as? [[String: Any]], let first = rows.first,
              let number = first.values.compactMap({ double($0) }).first else {
            throw SpaceZeroAPIError.invalidPayload("Exoplanet Archive returned no count.")
        }
        return Int(number)
    }

    public func fetchCrossref(doi: String) async throws -> CrossrefRecord {
        let encoded = doi.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? doi
        guard let url = URL(string: "\(URLString.crossref)/\(encoded)") else {
            throw SpaceZeroAPIError.invalidPayload("Malformed DOI.")
        }
        let data = try await data(from: url)
        let root = dictionary(try json(data))
        guard let message = root["message"] as? [String: Any] else {
            throw SpaceZeroAPIError.invalidPayload("Crossref returned no work for this DOI.")
        }
        return try crossrefRecord(from: message)
    }

    public func fetchCrossrefByTitle(title: String) async throws -> CrossrefRecord {
        var components = URLComponents(string: URLString.crossref)!
        components.queryItems = [
            URLQueryItem(name: "query.bibliographic", value: title),
            URLQueryItem(name: "rows", value: "1"),
            URLQueryItem(name: "select", value: "DOI,title,container-title,is-referenced-by-count,published")
        ]
        guard let url = components.url else {
            throw SpaceZeroAPIError.invalidPayload("Unable to build Crossref query.")
        }
        let data = try await data(from: url)
        let root = dictionary(try json(data))
        guard let message = root["message"] as? [String: Any],
              let items = message["items"] as? [[String: Any]],
              let first = items.first else {
            throw SpaceZeroAPIError.invalidPayload("Crossref found no matching work.")
        }
        return try crossrefRecord(from: first)
    }

    public func fetchNASAImage(query: String) async throws -> ImageryRecord {
        var components = URLComponents(string: URLString.nasaImages)!
        components.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "media_type", value: "image"),
            URLQueryItem(name: "page_size", value: "5")
        ]
        guard let url = components.url else {
            throw SpaceZeroAPIError.invalidPayload("Unable to build NASA Images query.")
        }
        let data = try await data(from: url)
        let root = dictionary(try json(data))
        let collection = dictionary(root["collection"])
        let items = arrayOfDictionaries(collection["items"])
        for item in items {
            guard let dataRows = item["data"] as? [[String: Any]], let first = dataRows.first,
                  let nasaID = string(first["nasa_id"]), !nasaID.isEmpty else { continue }
            let encoded = nasaID.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? nasaID
            return ImageryRecord(
                id: nasaID,
                title: string(first["title"]) ?? "NASA imagery",
                imageURL: "https://images-assets.nasa.gov/image/\(encoded)/\(encoded)~medium.jpg",
                pageURL: "https://images.nasa.gov/details/\(encoded)",
                center: string(first["center"]) ?? "NASA"
            )
        }
        throw SpaceZeroAPIError.invalidPayload("NASA Images found no image for this query.")
    }

    public func fetchLaunches(limit: Int = 24) async throws -> [Launch] {
        var components = URLComponents(string: URLString.launches)!
        components.queryItems = [URLQueryItem(name: "limit", value: String(limit))]
        guard let url = components.url else { throw SpaceZeroAPIError.invalidPayload("Unable to build launch request.") }
        let data = try await data(from: url)
        let root = dictionary(try json(data))
        let rows = arrayOfDictionaries(root["results"])
        var launches: [Launch] = []
        for row in rows {
            guard let id = string(row["id"]),
                  let name = string(row["name"]),
                  let net = DateParsing.parse(string(row["net"])) else { continue }
            let status = dictionary(row["status"])
            let provider = named(row["launch_service_provider"])
            let rocket = dictionary(row["rocket"])
            let vehicle = named(rocket["configuration"]) 
            let pad = dictionary(row["pad"])
            let location = named(pad["location"])
            let mission = dictionary(row["mission"])
            let orbit = named(mission["orbit"])
            launches.append(Launch(
                id: id,
                name: name,
                net: net,
                status: string(status["name"]) ?? "Scheduled",
                statusAbbrev: string(status["abbrev"]) ?? "TBD",
                provider: provider.isEmpty ? "Unknown provider" : provider,
                vehicle: vehicle.isEmpty ? "Unknown vehicle" : vehicle,
                pad: named(pad).isEmpty ? "Unknown pad" : named(pad),
                location: location.isEmpty ? "Unknown site" : location,
                missionName: string(mission["name"]),
                missionDescription: string(mission["description"]),
                missionType: string(mission["type"]),
                orbit: orbit.isEmpty ? nil : orbit,
                imageURL: string(row["image"]),
                url: string(row["url"]) ?? string(row["landing"]),
                windowStart: DateParsing.parse(string(row["window_start"])),
                windowEnd: DateParsing.parse(string(row["window_end"])),
                probability: double(row["probability"]).map { Int($0) }
            ))
        }
        let cutoff = Date().addingTimeInterval(-12 * 3600)
        let upcoming = launches.filter { $0.net >= cutoff }
        return (upcoming.isEmpty ? launches : upcoming).sorted { $0.net < $1.net }
    }

    public func fetchPapers(query: String, maxResults: Int = 30) async throws -> [Paper] {
        let raw = "\(URLString.arxiv)?search_query=\(query)&start=0&max_results=\(maxResults)&sortBy=submittedDate&sortOrder=descending"
        guard let url = URL(string: raw) else { throw SpaceZeroAPIError.invalidPayload("Unable to build arXiv request.") }
        let data = try await data(from: url, accept: "application/atom+xml")
        let entries = try ArxivFeedParser().parse(data)
        return entries.map { entry in
            Paper(
                id: "arxiv:\(entry.id.components(separatedBy: "/").last ?? entry.title)",
                title: entry.title,
                summary: entry.summary,
                authors: entry.authors,
                published: entry.published,
                updated: entry.updated,
                primaryCategory: entry.primaryCategory,
                categories: Array(Set(entry.categories)).sorted(),
                url: entry.url,
                pdfURL: entry.pdfURL
            )
        }
    }

    public func fetchNews(_ feed: NewsFeed) async throws -> [IntelItem] {
        let data = try await data(from: feed.url, accept: "application/rss+xml, application/xml")
        let entries = try RSSFeedParser().parse(data)
        var items: [IntelItem] = []
        for entry in entries {
            let title = TextSanitizer.collapse(entry.title)
            guard !title.isEmpty, !entry.link.isEmpty else { continue }
            var summary = TextSanitizer.excerpt(entry.content.isEmpty ? entry.description : entry.content, limit: 280)
            if summary.isEmpty || summary.count < 30 || summary.contains("Today's APOD Archive") {
                summary = entry.category.isEmpty ? "Official release from \(feed.agency)." : "\(entry.category) · Official release from \(feed.agency)."
            }
            var image = entry.imageURL
            if let imageURL = image, !imageURL.hasPrefix("https://") { image = nil }

            let isAPOD = title.uppercased().hasPrefix("APOD")
            if isAPOD, summary.contains("Today's APOD Archive") || summary.count < 80 {
                summary = "NASA's Astronomy Picture of the Day."
            }

            var tags = [entry.category, feed.agency].filter { !$0.isEmpty }
            if TextSanitizer.containsBlackHoleKeywords(title + " " + summary) { tags.append("black hole") }
            if image != nil { tags.append("imagery") }

            let priority = 58
                + (TextSanitizer.containsBlackHoleKeywords(title + " " + summary) ? 14 : 0)
                + (image != nil ? 4 : 0)
                + (isAPOD ? 4 : 0)

            items.append(IntelItem(
                id: "news:\(entry.link)",
                title: title,
                summary: summary,
                source: feed.agency,
                sourceURL: feed.url.absoluteString,
                url: entry.link,
                published: entry.pubDate ?? Date(),
                domain: .news,
                epistemic: .confirmed,
                tags: tags,
                metrics: [Metric(label: "Desk", value: entry.category.isEmpty ? "Newsroom" : entry.category)],
                imageURL: image,
                priority: Double(priority)
            ))
        }
        return items.sorted { $0.published > $1.published }
    }

    public func fetchOrbit(designation: String) async throws -> OrbitElements {
        var components = URLComponents(string: URLString.sbdb)!
        components.queryItems = [
            URLQueryItem(name: "sstr", value: designation),
            URLQueryItem(name: "full-prec", value: "true")
        ]
        guard let url = components.url else { throw SpaceZeroAPIError.invalidPayload("Unable to build SBDB request.") }
        let data = try await data(from: url)
        let root = dictionary(try json(data))
        guard let orbit = root["orbit"] as? [String: Any],
              let elementRows = orbit["elements"] as? [[String: Any]] else {
            throw SpaceZeroAPIError.invalidPayload("SBDB has no orbit for \(designation).")
        }
        var values: [String: Double] = [:]
        for row in elementRows {
            if let name = string(row["name"]), let value = double(row["value"]) { values[name] = value }
        }
        let e = values["e"] ?? 0
        guard let i = values["i"], let om = values["om"], let w = values["w"] else {
            throw SpaceZeroAPIError.invalidPayload("SBDB orbital elements incomplete for \(designation).")
        }
        let a = values["a"] ?? ((values["q"] ?? 0) / max(1 - e, 0.0001))
        let epoch = double(orbit["epoch"]) ?? Astronomy.julianDate(Date())
        let ma = values["ma"] ?? 0
        let tp = values["tp"]
        let object = dictionary(root["object"])
        let name = string(object["des"]) ?? designation
        return OrbitElements(
            name: name,
            semiMajorAxisAU: a,
            eccentricity: e,
            inclinationDeg: i,
            ascendingNodeDeg: om,
            argumentOfPerihelionDeg: w,
            meanAnomalyDeg: ma,
            epochJulianDate: epoch,
            perihelionJulianDate: tp
        )
    }

    // MARK: Networking

    private func data(from urlString: String, accept: String = "application/json") async throws -> Data {
        guard let url = URL(string: urlString) else {
            throw SpaceZeroAPIError.invalidPayload("Malformed source URL.")
        }
        return try await data(from: url, accept: accept)
    }

    private func data(from url: URL, accept: String = "application/json") async throws -> Data {
        if let host = url.host() {
            let minimum: TimeInterval
            var hourly: Int?
            switch host {
            case "export.arxiv.org": minimum = 3.0
            case "ll.thespacedevs.com": minimum = 240.0; hourly = 15
            case "ssd-api.jpl.nasa.gov": minimum = 0.5
            case "gracedb.ligo.org": minimum = 2.0
            default: minimum = 0.25
            }
            guard await RequestGate.shared.acquire(host: host, minimumInterval: minimum, hourlyLimit: hourly) else {
                throw SpaceZeroAPIError.rateLimited(retryAfter: nil)
            }
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue(accept, forHTTPHeaderField: "Accept")
        // JPL's SSD fair-use policy asks for an application-specific agent.
        request.setValue("SpaceZero/1.0 (macOS 14+; keyless local research app)", forHTTPHeaderField: "User-Agent")

        let payload: Data
        let response: URLResponse
        do {
            (payload, response) = try await session.data(for: request)
        } catch {
            throw SpaceZeroAPIError.transport(error.localizedDescription)
        }
        guard let http = response as? HTTPURLResponse else {
            throw SpaceZeroAPIError.transport("No HTTP response from \(url.host() ?? "source").")
        }
        if http.statusCode == 429 {
            throw SpaceZeroAPIError.rateLimited(retryAfter: retryAfter(from: http))
        }
        guard (200..<300).contains(http.statusCode) else {
            throw SpaceZeroAPIError.badStatus(http.statusCode, url.host() ?? "source")
        }
        guard !payload.isEmpty else {
            throw SpaceZeroAPIError.invalidPayload("Empty response from \(url.host() ?? "source").")
        }
        return payload
    }

    /// Parses either form of Retry-After: delta-seconds or an HTTP date.
    private func retryAfter(from response: HTTPURLResponse) -> TimeInterval? {
        guard let raw = response.value(forHTTPHeaderField: "Retry-After")?
            .trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }
        if let seconds = TimeInterval(raw) { return max(0, seconds) }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "GMT")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        if let date = formatter.date(from: raw) {
            return max(0, date.timeIntervalSinceNow)
        }
        return nil
    }

    // MARK: JSON helpers

    private func json(_ data: Data) throws -> Any {
        do { return try JSONSerialization.jsonObject(with: data, options: []) }
        catch { throw SpaceZeroAPIError.parsing("Source returned invalid JSON.") }
    }

    private func dictionary(_ value: Any?) -> [String: Any] {
        value as? [String: Any] ?? [:]
    }

    private func arrayOfDictionaries(_ value: Any?) -> [[String: Any]] {
        value as? [[String: Any]] ?? []
    }

    private func string(_ value: Any?) -> String? {
        if let string = value as? String { return string }
        if let number = value as? NSNumber { return number.stringValue }
        return nil
    }

    private func double(_ value: Any?) -> Double? {
        if let number = value as? NSNumber { return number.doubleValue }
        if let string = value as? String { return Double(string) }
        return nil
    }

    /// Reads a nested `{ name: … }` object, falling back to a raw string.
    private func named(_ value: Any?) -> String {
        if let string = value as? String { return string }
        if let dict = value as? [String: Any] { return string(dict["name"]) ?? string(dict["abbrev"]) ?? "" }
        return ""
    }

    private func scaleLevel(_ value: Any?) -> ScaleLevel {
        let dict = dictionary(value)
        let number = Int(double(dict["Scale"]) ?? 0)
        let text = string(dict["Text"]) ?? "none"
        return ScaleLevel(value: number, text: text)
    }

    private func crossrefRecord(from message: [String: Any]) throws -> CrossrefRecord {
        guard let doi = string(message["DOI"]), !doi.isEmpty else {
            throw SpaceZeroAPIError.invalidPayload("Crossref response has no DOI.")
        }
        let title = (message["title"] as? [String])?.first ?? doi
        let container = (message["container-title"] as? [String])?.first ?? ""
        let citations = Int(double(message["is-referenced-by-count"]) ?? 0)
        var published: Date?
        if let parts = message["published"] as? [String: Any],
           let dateParts = parts["date-parts"] as? [[Any]],
           let first = dateParts.first {
            let values = first.compactMap { double($0).map(Int.init) }
            if values.count >= 3 {
                var components = DateComponents()
                components.year = values[0]
                components.month = values[1]
                components.day = values[2]
                components.timeZone = TimeZone(identifier: "UTC")
                published = Calendar(identifier: .gregorian).date(from: components)
            }
        }
        return CrossrefRecord(doi: doi, title: title, container: container, citationCount: citations, published: published)
    }
}

/// Serialises requests inside the app. It enforces arXiv's three-second rule and
/// the unauthenticated Launch Library allowance, and returns false rather than
/// sleeping for an hour when a hard hourly cap is reached.
private actor RequestGate {
    static let shared = RequestGate()
    private var lastRequest: [String: Date] = [:]
    private var recentRequests: [String: [Date]] = [:]

    func acquire(host: String, minimumInterval: TimeInterval, hourlyLimit: Int?) async -> Bool {
        let now = Date()
        if let hourlyLimit {
            var recent = (recentRequests[host] ?? []).filter { now.timeIntervalSince($0) < 3600 }
            if recent.count >= hourlyLimit {
                recentRequests[host] = recent
                return false
            }
            recent.append(now)
            recentRequests[host] = recent
        }
        if let last = lastRequest[host] {
            let elapsed = Date().timeIntervalSince(last)
            if elapsed < minimumInterval {
                let nanoseconds = UInt64((minimumInterval - elapsed) * 1_000_000_000)
                try? await Task.sleep(nanoseconds: nanoseconds)
            }
        }
        lastRequest[host] = Date()
        return true
    }
}

public enum NewsFeed {
    case nasa, esa, eso

    var url: URL {
        switch self {
        case .nasa: return URL(string: "https://www.nasa.gov/feed/")!
        case .esa: return URL(string: "https://www.esa.int/rss/latest-news-homepage.rss")!
        case .eso: return URL(string: "https://www.eso.org/public/news/feed/")!
        }
    }

    var agency: String {
        switch self {
        case .nasa: return "NASA"
        case .esa: return "ESA"
        case .eso: return "ESO"
        }
    }
}
