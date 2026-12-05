import Foundation
import CryptoKit

// MARK: - Gazetteer

/// A small, immutable phrase trie. It exists to make categorisation explainable:
/// every domain decision can name the exact phrases that supported it. There are
/// no ML models, embeddings or network calls in this path.
public enum Gazetteer {
    public struct Hit: Hashable, Sendable {
        public var phrase: String
        public var entity: String
        public var domain: Domain
        public var weight: Double
    }

    fileprivate struct Entry: Sendable {
        var phrase: String
        var entity: String
        var domain: Domain
        var weight: Double
        var tokenCount: Int
    }

    fileprivate final class Node: @unchecked Sendable {
        var children: [String: Node] = [:]
        var entry: Entry?
    }

    fileprivate final class Trie: @unchecked Sendable {
        let root = Node()

        init(entries: [Entry]) {
            for entry in entries {
                let tokens = Gazetteer.tokenize(entry.phrase)
                guard !tokens.isEmpty else { continue }
                var node = root
                for token in tokens {
                    if let next = node.children[token] {
                        node = next
                    } else {
                        let next = Node()
                        node.children[token] = next
                        node = next
                    }
                }
                node.entry = entry
            }
        }

        func matches(in tokens: [String]) -> [Hit] {
            var hits: [Hit] = []
            for start in tokens.indices {
                var node = root
                var cursor = start
                var longest: Entry?
                while cursor < tokens.count, let next = node.children[tokens[cursor]] {
                    node = next
                    if let entry = node.entry { longest = entry }
                    cursor += 1
                }
                if let longest {
                    hits.append(Hit(
                        phrase: longest.phrase,
                        entity: longest.entity,
                        domain: longest.domain,
                        weight: longest.weight
                    ))
                }
            }
            return hits
        }
    }

    // MARK: Phrase inventory

    private static let blackHolePhrases = [
        "black hole", "black holes", "supermassive black hole", "stellar-mass black hole",
        "intermediate-mass black hole", "event horizon", "event horizon telescope", "eht",
        "sagittarius a*", "sgr a*", "m87*", "m87", "cygnus x-1", "v404 cygni", "lmc x-3",
        "ngc 4258", "centaurus a", "ton 618", "m31*", "quasar", "quasars", "blazar", "blazars",
        "active galactic nucleus", "active galactic nuclei", "agn", "accretion disk",
        "accretion disc", "photon ring", "gravitational wave", "gravitational waves", "ligo",
        "virgo interferometer", "kagra", "hawking radiation", "spaghettification",
        "black hole shadow", "black hole merger", "binary black hole", "neutron star merger",
        "ringdown", "chirp mass", "pulsar timing array", "tidal disruption event",
        "jetted black hole", "relativistic jet", "ergosphere",
        "innermost stable circular orbit", "isco", "singularity", "primordial black hole"
    ]

    private static let neoPhrases = [
        "near-earth object", "near earth object", "near-earth asteroid", "neo", "neos",
        "potentially hazardous asteroid", "potentially hazardous object", "pha", "pho",
        "close approach", "close approaches", "impact risk", "impact probability",
        "planetary defense", "planetary defence", "asteroid", "asteroids", "comet", "comets",
        "meteor", "meteors", "fireball", "fireballs", "bolide", "meteorite", "apophis",
        "bennu", "didymos", "dimorphos", "itokawa", "ryugu", "2024 yr4", "2025 xc",
        "chelyabinsk", "tunguska", "torino scale", "palermo scale", "lunar distance",
        "sentry", "scout", "cneos", "minor planet center", "mpc", "neocp", "moid",
        "osculating orbit", "osculatrix", "impact energy", "airburst", "asteroid mining",
        "planetary science"
    ]

    private static let solarPhrases = [
        "solar flare", "solar flares", "coronal mass ejection", "coronal mass ejections",
        "cme", "cmes", "geomagnetic storm", "geomagnetic storms", "solar wind", "sunspot",
        "sunspots", "space weather", "x-class flare", "m-class flare", "c-class flare",
        "solar radiation storm", "radio blackout", "aurora", "aurorae", "heliosphere",
        "solar cycle", "solar maximum", "solar minimum", "photosphere", "corona",
        "coronal hole", "coronal holes", "proton flux", "proton event",
        "solar energetic particle", "kp index", "planetary k index", "geomagnetic",
        "magnetosphere", "magnetotail", "solar storm", "goes x-ray", "x-ray flux",
        "soft x-ray", "solar activity", "active region", "sunspot cycle", "van allen belts",
        "ionosphere", "radio burst", "solar radio burst", "solar wind speed", "g1 storm",
        "g5 storm"
    ]

    private static let missionPhrases = [
        "launch", "launches", "rocket", "rockets", "spacecraft", "space mission", "mission",
        "orbital launch", "space station", "international space station", "iss", "artemis",
        "orion spacecraft", "orion capsule", "spacex", "starship", "falcon 9", "falcon heavy",
        "electron rocket", "rocket lab", "ariane 6", "ariane 62", "soyuz", "vulcan centaur",
        "new glenn", "james webb space telescope", "jwst", "webb telescope",
        "hubble space telescope", "hubble", "europa clipper", "perseverance rover",
        "curiosity rover", "ingenuity", "voyager 1", "voyager 2", "new horizons",
        "lucy mission", "psyche mission", "juice", "euclid telescope", "gaia mission",
        "chandra x-ray observatory", "xmm-newton", "nustar",
        "fermi gamma-ray space telescope", "swift observatory", "tess", "kepler space telescope",
        "plato mission", "parker solar probe", "esa", "nasa", "jaxa", "isro", "cnsa",
        "roscosmos", "canadian space agency", "blue origin", "sierra space", "boeing starliner",
        "lockheed martin", "space launch system", "sls", "starship flight", "crewed flight",
        "cargo mission", "lunar gateway", "gateway station", "orion", "blue moon",
        "lunar lander", "mars sample return", "dragon spacecraft", "cygnus spacecraft",
        "progress spacecraft", "vega rocket", "neutron rocket"
    ]

    private static let researchPhrases = [
        "arxiv", "preprint", "preprints", "peer review", "astrophysics", "astro-ph",
        "cosmology", "cosmological", "exoplanet", "exoplanets", "exoplanet atmosphere",
        "habitable zone", "biosignature", "spectroscopy", "transit", "radial velocity",
        "dark matter", "dark energy", "cosmic microwave background", "cmb", "supernova",
        "supernovae", "neutron star", "white dwarf", "pulsar", "magnetar", "galaxy",
        "galaxies", "nebula", "stellar", "interstellar", "astrochemistry", "astrobiology",
        "gravitational lensing", "redshift", "hubble constant", "protoplanetary disk",
        "debris disk", "kuiper belt", "oort cloud", "stellar evolution", "star formation",
        "galaxy formation", "galaxy cluster", "quenching", "spectral line", "photometry",
        "light curve", "occultation", "astrometry", "parallax", "proper motion",
        "planetary atmosphere", "water vapor", "biosignatures", "technosignature", "seti",
        "radio astronomy", "interferometry", "very large telescope", "vlt", "alma",
        "keck observatory", "subaru telescope"
    ]

    private static let newsPhrases = [
        "press release", "news briefing", "media briefing", "budget", "congress",
        "appropriations", "policy", "contract", "contract award", "procurement",
        "partnership", "agreement", "announcement", "appointment", "leadership",
        "retirement", "funding", "grant", "space agency", "ministry", "government",
        "commercial space", "space economy", "space industry", "regulation",
        "export control", "launch contract"
    ]

    private static let acronyms: Set<String> = [
        "nasa", "esa", "jaxa", "isro", "cnsa", "roscosmos", "eht", "jwst", "vlt", "alma",
        "tess", "sls", "iss", "mpc", "pha", "pho", "neo", "neos", "kp", "goes", "ligo",
        "kagra", "seti", "cmb", "isco", "v404", "lmc", "ngc", "m87", "sgr", "ton", "cme",
        "cmes", "agn", "cneos", "neocp", "moid", "xmm"
    ]

    private static let displayOverrides: [String: String] = [
        "eht": "Event Horizon Telescope",
        "jwst": "James Webb Space Telescope",
        "sagittarius a*": "Sagittarius A*",
        "sgr a*": "Sagittarius A*",
        "m87*": "M87*",
        "m87": "M87",
        "cygnus x-1": "Cygnus X-1",
        "v404 cygni": "V404 Cygni",
        "lmc x-3": "LMC X-3",
        "ngc 4258": "NGC 4258",
        "centaurus a": "Centaurus A",
        "ton 618": "TON 618",
        "m31*": "M31*",
        "cme": "CME",
        "cmes": "CMEs",
        "agn": "AGN",
        "ligo": "LIGO",
        "kagra": "KAGRA",
        "vlt": "VLT",
        "alma": "ALMA",
        "tess": "TESS",
        "sls": "SLS",
        "iss": "ISS",
        "mpc": "MPC",
        "pha": "PHA",
        "pho": "PHO",
        "neo": "NEO",
        "neos": "NEOs",
        "cneos": "CNEOS",
        "neocp": "NEOCP",
        "moid": "MOID",
        "goes x-ray": "GOES X-ray",
        "x-ray flux": "X-ray flux",
        "cmb": "CMB",
        "isco": "ISCO",
        "2024 yr4": "2024 YR4",
        "2025 xc": "2025 XC",
        "g1 storm": "G1 storm",
        "g5 storm": "G5 storm"
    ]

    fileprivate static let entries: [Entry] = {
        var dictionary: [String: Entry] = [:]

        func add(_ phrases: [String], domain: Domain, weight: Double) {
            for phrase in phrases {
                let tokens = Gazetteer.tokenize(phrase)
                guard !tokens.isEmpty else { continue }
                let adjusted = tokens.count == 1 ? weight * 0.72 : weight
                dictionary[phrase] = Entry(
                    phrase: phrase,
                    entity: Gazetteer.displayName(phrase),
                    domain: domain,
                    weight: adjusted,
                    tokenCount: tokens.count
                )
            }
        }

        add(blackHolePhrases, domain: .blackHole, weight: 3.0)
        add(neoPhrases, domain: .neo, weight: 2.8)
        add(solarPhrases, domain: .solar, weight: 2.6)
        add(missionPhrases, domain: .mission, weight: 2.2)
        add(researchPhrases, domain: .research, weight: 1.4)
        add(newsPhrases, domain: .news, weight: 1.0)
        return dictionary.values.sorted { $0.phrase < $1.phrase }
    }()

    private static let trie = Trie(entries: entries)

    public static var entryCount: Int { entries.count }

    public static func matches(in text: String) -> [Hit] {
        let tokens = tokenize(text)
        guard !tokens.isEmpty else { return [] }
        return trie.matches(in: tokens)
    }

    // MARK: Text helpers

    static func normalize(_ text: String) -> String {
        text
            .folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: "‘", with: "'")
            .lowercased()
    }

    static func tokenize(_ text: String) -> [String] {
        normalize(text)
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map(String.init)
    }

    private static func displayName(_ phrase: String) -> String {
        if let override = displayOverrides[phrase] { return override }
        return phrase
            .split(separator: " ")
            .map { word -> String in
                let value = String(word)
                if acronyms.contains(value) { return value.uppercased() }
                return value.prefix(1).uppercased() + value.dropFirst()
            }
            .joined(separator: " ")
    }
}

// MARK: - Intelligence engine

public enum IntelligenceEngine {

    public static var gazetteerEntryCount: Int { Gazetteer.entryCount }

    /// Classifies, scores and deduplicates one ingest batch. The function is
    /// deterministic for a fixed `now`; tests pass a frozen clock.
    public static func enrich(
        _ items: [IntelItem],
        watchTopics: [String] = [],
        now: Date = Date()
    ) -> [IntelItem] {
        let classified = items.map { classify($0, watchTopics: watchTopics, now: now) }
        return deduplicate(classified)
    }

    // MARK: Classification and scoring

    public static func classify(
        _ item: IntelItem,
        watchTopics: [String] = [],
        now: Date = Date()
    ) -> IntelItem {
        var result = item
        let text = item.title + ". " + item.summary
        let hits = Gazetteer.matches(in: text)
        let topicHits = watchTopics.filter { topic in
            !topic.isEmpty && Gazetteer.normalize(text).contains(Gazetteer.normalize(topic))
        }

        var scores: [Domain: Double] = [:]
        if let prior = sourcePrior(for: item) {
            scores[prior.domain, default: 0] += prior.weight
        } else {
            scores[item.domain, default: 0] += 1.0
        }

        switch item.epistemic {
        case .confirmed: break
        case .predicted: scores[item.domain, default: 0] += 0.2
        case .preliminary: scores[.research, default: 0] += 0.4
        }

        for tag in item.tags {
            if tag.hasPrefix("astro-ph.HE") {
                scores[.blackHole, default: 0] += 1.1
            } else if tag.hasPrefix("astro-ph.EP") {
                scores[.research, default: 0] += 0.9
                if text.localizedCaseInsensitiveContains("asteroid") || text.localizedCaseInsensitiveContains("impact") {
                    scores[.neo, default: 0] += 1.0
                }
            } else if tag.hasPrefix("astro-ph.SR") {
                scores[.solar, default: 0] += 0.9
            } else if tag.hasPrefix("astro-ph") {
                scores[.research, default: 0] += 0.5
            }
        }

        for hit in hits {
            scores[hit.domain, default: 0] += hit.weight
        }

        let best = scores.max { lhs, rhs in
            if lhs.value == rhs.value { return lhs.key.rawValue > rhs.key.rawValue }
            return lhs.value < rhs.value
        }
        if let best, best.value >= 1.5 {
            result.domain = best.key
        }

        let matchWeight = min(3.2, hits.reduce(0) { $0 + $1.weight } / 2.5)
        let significance = min(1.0, 0.34 + matchWeight * 0.19 + (item.imageURL == nil ? 0 : 0.05))
        let trust: Double
        switch item.epistemic {
        case .confirmed: trust = 1.0
        case .predicted: trust = 0.86
        case .preliminary: trust = 0.72
        }
        let ageHours = max(0, now.timeIntervalSince(item.published) / 3600)
        let recency = exp(-ageHours / 96)
        let corroboration = (item.alsoReportedBy?.isEmpty == false) ? 1.04 : 1.0
        let topicBoost = topicHits.isEmpty ? 1.0 : 1.18
        var priority = min(99, max(10, 100 * significance * trust * recency * corroboration * topicBoost))

        // Hard triggers from the plan keep genuinely urgent structured records
        // near the top even when their nominal metric is modest.
        if item.id.hasPrefix("gw:") { priority = max(priority, 88) }
        if item.id.hasPrefix("neo:"), item.summary.localizedCaseInsensitiveContains("close approach") {
            priority = max(priority, 78)
        }
        if item.id.hasPrefix("flare:"), item.title.hasPrefix("X") { priority = max(priority, 86) }
        if !topicHits.isEmpty { priority = max(priority, 82) }

        result.priority = priority
        result.fetchedAt = item.fetchedAt ?? now
        result.payloadHash = item.payloadHash ?? payloadHash(item)

        var entities = hits.map(\.entity)
        var seenEntities: Set<String> = []
        entities = entities.filter { seenEntities.insert($0).inserted }
        var tags = item.tags
        for entity in entities.prefix(6) where !tags.contains(entity) {
            tags.append(entity)
        }
        for topic in topicHits {
            let tag = "topic: \(topic)"
            if !tags.contains(tag) { tags.append(tag) }
        }
        result.tags = tags

        if !entities.isEmpty || !topicHits.isEmpty {
            result.reason = explanation(
                item: result,
                entities: Array(entities.prefix(4)),
                topics: topicHits,
                prior: sourcePrior(for: item),
                recency: recency,
                corroborated: corroboration > 1
            )
        } else {
            result.reason = "No gazetteer phrases matched; kept the source channel’s own domain (\(item.domain.label)) and applied \(item.epistemic.label.lowercased()) trust with \(Int(recency * 100))% recency weight."
        }
        return result
    }

    private static func explanation(
        item: IntelItem,
        entities: [String],
        topics: [String],
        prior: (domain: Domain, weight: Double)?,
        recency: Double,
        corroborated: Bool
    ) -> String {
        var parts: [String] = []
        if !entities.isEmpty {
            parts.append("Matched \(entities.joined(separator: ", "))")
        }
        if let prior {
            parts.append("source channel \(prior.domain.label)")
        } else {
            parts.append("source channel \(item.domain.label)")
        }
        if !topics.isEmpty {
            parts.append("watch topic \(topics.joined(separator: ", "))")
        }
        parts.append("\(item.epistemic.label.lowercased()) trust")
        parts.append("\(Int(recency * 100))% recency")
        if corroborated { parts.append("corroborated by another outlet") }
        return parts.joined(separator: " · ") + "."
    }

    private static func sourcePrior(for item: IntelItem) -> (domain: Domain, weight: Double)? {
        if item.id.hasPrefix("gw:") { return (.blackHole, 3.0) }
        if item.id.hasPrefix("bh:") { return (.blackHole, 3.0) }
        if item.id.hasPrefix("scout:") || item.id.hasPrefix("fireball:") { return (.neo, 2.6) }
        if item.id.hasPrefix("neo:") { return (.neo, 2.6) }
        if item.id.hasPrefix("flare:") { return (.solar, 2.6) }
        if item.id.hasPrefix("launch:") { return (.mission, 2.6) }
        if item.id.hasPrefix("arxiv:") { return (.research, 1.4) }
        if item.id.hasPrefix("snapi:") { return (.news, 1.0) }
        if item.id.hasPrefix("news:") { return (.news, 1.0) }

        let source = item.source.lowercased()
        if source.contains("noaa") || source.contains("swpc") { return (.solar, 2.4) }
        if source.contains("cneos") || source.contains("jpl") { return (.neo, 2.2) }
        if source.contains("gracedb") || source.contains("ligo") { return (.blackHole, 2.8) }
        if source.contains("launch library") { return (.mission, 2.2) }
        if source.contains("arxiv") { return (.research, 1.4) }
        if source.contains("nasa") || source.contains("esa") || source.contains("eso") {
            return (.news, 1.0)
        }
        return nil
    }

    // MARK: Deduplication

    /// Canonical URL plus a 64-bit SimHash over title tokens. Only news-like
    /// records are merged, so a preprint is never collapsed into coverage of it.
    public static func deduplicate(_ items: [IntelItem], windowHours: Double = 72, maxHamming: Int = 3) -> [IntelItem] {
        var output: [IntelItem] = []
        var fingerprints: [(index: Int, hash: UInt64, url: String, published: Date, domain: Domain)] = []

        for item in items {
            let eligible = item.id.hasPrefix("news:") || item.id.hasPrefix("snapi:")
            guard eligible else {
                output.append(item)
                continue
            }
            let hash = simHash(item.title)
            let url = canonicalURL(item.url ?? item.sourceURL)
            let duplicate = fingerprints.first { candidate in
                guard candidate.domain == item.domain else { return false }
                guard abs(candidate.published.timeIntervalSince(item.published)) <= windowHours * 3600 else { return false }
                if !url.isEmpty, candidate.url == url { return true }
                return hamming(candidate.hash, hash) <= maxHamming
            }

            if let duplicate, output.indices.contains(duplicate.index) {
                merge(item, into: &output[duplicate.index])
            } else {
                output.append(item)
                fingerprints.append((output.count - 1, hash, url, item.published, item.domain))
            }
        }
        return output
    }

    private static func merge(_ incoming: IntelItem, into survivor: inout IntelItem) {
        var sources = survivor.alsoReportedBy ?? []
        if survivor.source != incoming.source, !sources.contains(incoming.source) {
            sources.append(incoming.source)
        }
        for source in incoming.alsoReportedBy ?? [] where source != survivor.source && !sources.contains(source) {
            sources.append(source)
        }
        survivor.alsoReportedBy = sources.isEmpty ? nil : sources
        survivor.imageURL = survivor.imageURL ?? incoming.imageURL
        survivor.priority = max(survivor.priority, incoming.priority)
        survivor.published = min(survivor.published, incoming.published)

        var tags = survivor.tags
        for tag in incoming.tags where !tags.contains(tag) {
            tags.append(tag)
        }
        survivor.tags = tags

        if !sources.isEmpty {
            let label = "Also reported by"
            let value = sources.joined(separator: " · ")
            if let index = survivor.metrics.firstIndex(where: { $0.label == label }) {
                survivor.metrics[index].value = value
            } else {
                survivor.metrics.append(Metric(label: label, value: value))
            }
        }
        if survivor.reason == nil { survivor.reason = incoming.reason }
    }

    public static func simHash(_ text: String) -> UInt64 {
        let tokens = Gazetteer.tokenize(text)
        guard !tokens.isEmpty else { return 0 }
        var vector = [Int](repeating: 0, count: 64)
        var frequency: [String: Int] = [:]
        for token in tokens { frequency[token, default: 0] += 1 }
        for (token, count) in frequency {
            let hash = fnv1a(token)
            for bit in 0..<64 {
                let mask = UInt64(1) << UInt64(bit)
                vector[bit] += (hash & mask) == 0 ? -count : count
            }
        }
        var result: UInt64 = 0
        for bit in 0..<64 where vector[bit] >= 0 {
            result |= UInt64(1) << UInt64(bit)
        }
        return result
    }

    public static func hamming(_ lhs: UInt64, _ rhs: UInt64) -> Int {
        (lhs ^ rhs).nonzeroBitCount
    }

    private static func fnv1a(_ text: String) -> UInt64 {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash &*= 0x100000001b3
        }
        return hash
    }

    public static func canonicalURL(_ raw: String?) -> String {
        guard let raw, !raw.isEmpty, var components = URLComponents(string: raw) else { return "" }
        components.fragment = nil
        components.query = nil
        var host = (components.host ?? "").lowercased()
        if host.hasPrefix("www.") { host.removeFirst(4) }
        var path = components.path
        while path.count > 1, path.hasSuffix("/") { path.removeLast() }
        return host + path
    }

    // MARK: Provenance

    public static func payloadHash(_ item: IntelItem) -> String {
        let digest = SHA256.hash(data: Data((item.title + "|" + item.summary).utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        return String(hex.prefix(16))
    }
}
