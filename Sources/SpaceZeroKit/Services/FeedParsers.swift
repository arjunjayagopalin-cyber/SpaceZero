import Foundation

// MARK: - Date parsing

public enum DateParsing {
    /// Six refresh groups parse concurrently. Foundation formatters are not
    /// thread-safe, so every parse is serialised behind one recursive lock.
    private static let formatterLock = NSRecursiveLock()

    private static let isoFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static let iso: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    private static let swpcFull: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
        return f
    }()

    private static let swpcSeconds: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return f
    }()

    private static let minute: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f
    }()

    private static let cad: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MMM-dd HH:mm"
        return f
    }()

    private static let day: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private static let rss: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "EEE, dd MMM yyyy HH:mm:ss Z"
        return f
    }()

    private static let rssLong: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return f
    }()

    private static let graceDB: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss 'UTC'"
        return f
    }()

    public static func parse(_ raw: String?) -> Date? {
        formatterLock.lock()
        defer { formatterLock.unlock() }
        guard var text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        text = text.replacingOccurrences(of: "\r", with: "")

        if let date = isoFractional.date(from: text) { return date }
        if let date = iso.date(from: text) { return date }
        if let date = swpcFull.date(from: text) { return date }
        if let date = swpcSeconds.date(from: text) { return date }
        if let date = graceDB.date(from: text) { return date }

        let swapped = text.replacingOccurrences(of: "T", with: " ")
        if let date = swpcFull.date(from: swapped) { return date }
        if let date = swpcSeconds.date(from: swapped) { return date }
        if let date = graceDB.date(from: swapped) { return date }
        if let date = cad.date(from: text) { return date }
        if let date = minute.date(from: switchedSeconds(swapped)) { return date }
        if let date = day.date(from: String(text.prefix(10))) { return date }
        if let date = rss.date(from: text) { return date }
        if let date = rssLong.date(from: text) { return date }
        return nil
    }

    private static func switchedSeconds(_ text: String) -> String {
        // "2026-12-05 08:37:00.000" -> "2026-12-05 08:37". Do not truncate a
        // minute-precision string such as "2026-Dec-05 02:13".
        if text.count >= 19 { return String(text.prefix(16)) }
        return text
    }
}

// MARK: - arXiv Atom parser

public struct ArxivEntry {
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
}

public final class ArxivFeedParser: NSObject, XMLParserDelegate {
    private var entries: [ArxivEntry] = []
    private var current: ArxivEntry?
    private var buffer = ""
    private var element = ""
    private var inAuthor = false
    private var author = ""

    public func parse(_ data: Data) throws -> [ArxivEntry] {
        entries = []
        let parser = XMLParser(data: data)
        parser.shouldProcessNamespaces = true
        parser.delegate = self
        guard parser.parse() else {
            throw SpaceZeroAPIError.parsing("arXiv returned malformed Atom XML.")
        }
        return entries
    }

    public func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        element = elementName
        buffer = ""
        switch elementName {
        case "entry":
            current = ArxivEntry(
                id: "", title: "", summary: "", authors: [],
                published: Date(), updated: Date(), primaryCategory: "",
                categories: [], url: "", pdfURL: nil
            )
        case "author":
            inAuthor = true
            author = ""
        case "category":
            if let term = attributeDict["term"], current != nil, !term.isEmpty {
                current?.categories.append(term)
            }
        case "primary_category":
            if let term = attributeDict["term"] { current?.primaryCategory = term }
        case "link":
            guard current != nil, let href = attributeDict["href"] else { break }
            if attributeDict["rel"] == "alternate" { current?.url = href }
            if attributeDict["title"] == "pdf" || (attributeDict["type"] ?? "").contains("pdf") { current?.pdfURL = href }
        default:
            break
        }
    }

    public func parser(_ parser: XMLParser, foundCharacters string: String) {
        buffer += string
        if inAuthor { author += string }
    }

    public func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        if let text = String(data: CDATABlock, encoding: .utf8) { buffer += text }
    }

    public func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        guard current != nil else { return }
        let text = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
        switch elementName {
        case "title":
            if !text.isEmpty { current?.title = TextSanitizer.collapse(text) }
        case "summary":
            current?.summary = TextSanitizer.collapse(text)
        case "id":
            current?.id = text
        case "published":
            current?.published = DateParsing.parse(text) ?? Date()
        case "updated":
            current?.updated = DateParsing.parse(text) ?? current?.published ?? Date()
        case "author":
            inAuthor = false
            let name = author.trimmingCharacters(in: .whitespacesAndNewlines)
            if !name.isEmpty { current?.authors.append(name) }
        case "entry":
            guard var entry = current else { return }
            if entry.url.isEmpty {
                entry.url = entry.id.replacingOccurrences(of: "http://", with: "https://")
            }
            if entry.primaryCategory.isEmpty { entry.primaryCategory = entry.categories.first ?? "astro-ph" }
            entries.append(entry)
            current = nil
        default:
            break
        }
    }
}

// MARK: - RSS parser

public struct RSSEntry {
    public var title: String = ""
    public var link: String = ""
    public var description: String = ""
    public var content: String = ""
    public var pubDate: Date?
    public var category: String = ""
    public var imageURL: String?
}

public final class RSSFeedParser: NSObject, XMLParserDelegate {
    private var entries: [RSSEntry] = []
    private var current: RSSEntry?
    private var buffer = ""
    private var element = ""

    public func parse(_ data: Data) throws -> [RSSEntry] {
        entries = []
        let parser = XMLParser(data: data)
        parser.shouldProcessNamespaces = true
        parser.delegate = self
        guard parser.parse() else {
            throw SpaceZeroAPIError.parsing("RSS feed returned malformed XML.")
        }
        return entries
    }

    public func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        element = elementName
        buffer = ""
        switch elementName {
        case "item":
            current = RSSEntry()
        case "enclosure", "content", "thumbnail":
            if let url = attributeDict["url"], current?.imageURL == nil, elementName != "content" {
                current?.imageURL = url
            } else if elementName == "content", let url = attributeDict["url"], current?.imageURL == nil {
                current?.imageURL = url
            }
        default:
            break
        }
    }

    public func parser(_ parser: XMLParser, foundCharacters string: String) {
        buffer += string
    }

    public func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        if let text = String(data: CDATABlock, encoding: .utf8) { buffer += text }
        else if let text = String(data: CDATABlock, encoding: .isoLatin1) { buffer += text }
    }

    public func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        guard current != nil else { return }
        let text = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
        switch elementName {
        case "title": if current?.title.isEmpty ?? true { current?.title = text }
        case "link": if current?.link.isEmpty ?? true { current?.link = text }
        case "description": current?.description = text
        case "encoded": current?.content = text
        case "pubDate": current?.pubDate = DateParsing.parse(text)
        case "category": if current?.category.isEmpty ?? true { current?.category = text }
        case "item":
            if var entry = current {
                if entry.imageURL == nil {
                    entry.imageURL = TextSanitizer.firstImage(in: entry.content) ?? TextSanitizer.firstImage(in: entry.description)
                }
                entries.append(entry)
            }
            current = nil
        default:
            break
        }
    }
}

// MARK: - Text helpers

public enum TextSanitizer {
    public static func collapse(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func plainText(_ html: String) -> String {
        var text = html
        text = text.replacingOccurrences(of: "(?is)<(script|style)[^>]*>.*?</\\1>", with: " ", options: .regularExpression)
        text = text.replacingOccurrences(of: "(?i)<br\\s*/?>", with: " ", options: .regularExpression)
        text = text.replacingOccurrences(of: "(?i)</p>", with: " ", options: .regularExpression)
        text = text.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
        text = decodeEntities(text)
        return collapse(text)
    }

    public static func decodeEntities(_ text: String) -> String {
        var result = text
        let map = [
            "&amp;": "&", "&lt;": "<", "&gt;": ">", "&quot;": "\"",
            "&#39;": "'", "&apos;": "'", "&nbsp;": " ", "&#8217;": "’",
            "&#8216;": "‘", "&#8220;": "“", "&#8221;": "”", "&#8211;": "–",
            "&#8212;": "—", "&hellip;": "…"
        ]
        for (key, value) in map { result = result.replacingOccurrences(of: key, with: value) }
        return result
    }

    public static func firstImage(in html: String) -> String? {
        guard !html.isEmpty else { return nil }
        let pattern = "(?i)<img[^>]+src=[\"']([^\"']+)[\"']"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(html.startIndex..<html.endIndex, in: html)
        guard let match = regex.firstMatch(in: html, range: range), match.numberOfRanges > 1,
              let captured = Range(match.range(at: 1), in: html) else { return nil }
        var url = String(html[captured])
        if url.hasPrefix("//") { url = "https:" + url }
        if url.hasPrefix("http://") { url = "https://" + url.dropFirst(7) }
        guard url.hasPrefix("https://"), !url.contains("data:image") else { return nil }
        return url
    }

    public static func excerpt(_ text: String, limit: Int = 300) -> String {
        let clean = plainText(text)
        guard clean.count > limit else { return clean }
        let cut = clean.prefix(limit)
        if let lastSpace = cut.lastIndex(of: " ") {
            return String(cut[..<lastSpace]) + "…"
        }
        return String(cut) + "…"
    }

    public static func containsBlackHoleKeywords(_ text: String) -> Bool {
        let lower = text.lowercased()
        let keywords = ["black hole", "event horizon", "sagittarius a", "m87", "accretion disk", "photon ring", "agn", "quasar", "blazar", "gravitational wave", "eht", "event horizon telescope"]
        return keywords.contains { lower.contains($0) }
    }
}
