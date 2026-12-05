import SwiftUI
import AppKit
import Foundation
import Network
import UniformTypeIdentifiers

public enum ToastKind: Equatable {
    case success, error, info

    public var color: Color {
        switch self {
        case .success: return Brand.secondary
        case .error: return Brand.error
        case .info: return Brand.primary
        }
    }

    public var icon: String {
        switch self {
        case .success: return "checkmark.circle.fill"
        case .error: return "exclamationmark.triangle.fill"
        case .info: return "info.circle.fill"
        }
    }
}

public struct Toast: Identifiable, Equatable {
    public let id = UUID()
    public var text: String
    public var kind: ToastKind

    public init(text: String, kind: ToastKind) {
        self.text = text
        self.kind = kind
    }
}

@MainActor
public final class SpaceZeroStore: ObservableObject {
    // Navigation and presentation
    @Published public var section: AppSection = .overview
    @Published public var selected: IntelItem? = Catalog.blackHoleItems().first
    @Published public var filter: Epistemic?
    @Published public var searchPresented = false
    @Published public var showInspector = true
    @Published public var toast: Toast?

    // Live science
    @Published public var kp: [KpSample] = []
    @Published public var wind: SolarWind?
    @Published public var scales: SolarScales?
    @Published public var flares: [FlareEvent] = []
    @Published public var xray: [XraySample] = []
    @Published public var swpcAlerts: [SWPCAlert] = []
    @Published public var protons: [ProtonSample] = []
    @Published public var closeApproaches: [CloseApproach] = []
    @Published public var risks: [SentryRisk] = []
    @Published public var scoutObjects: [ScoutObject] = []
    @Published public var fireballs: [FireballEvent] = []
    @Published public var launches: [Launch] = []
    @Published public var papers: [Paper] = []
    @Published public var blackHolePapers: [Paper] = []
    @Published public var news: [IntelItem] = []
    @Published public var snapiNews: [IntelItem] = []
    @Published public var gwEvents: [GravitationalWaveEvent] = []
    @Published public var exoplanetCount: Int?
    @Published public var orbits: [String: OrbitElements] = [:]

    // Derived
    @Published public var items: [IntelItem] = []
    @Published public var alerts: [SpaceAlert] = []
    @Published public var statuses: [SourceID: SourceStatus] = Dictionary(
        uniqueKeysWithValues: SourceID.allCases.map { ($0, SourceStatus(id: $0)) }
    )
    @Published public var lastSync: Date?
    @Published public var isSyncing = false
    @Published public var isOffline = false
    @Published public var archiveCount = 0
    @Published public var archiveItems: [IntelItem] = []
    @Published public var watchlist: [WatchEntry] = []
    @Published public var seenAlerts: Set<String> = []
    @Published public var settings = AppSettings()
    @Published public var citations: [String: CrossrefRecord] = [:]
    @Published public var imagery: [String: ImageryRecord] = [:]
    @Published public var launchAtLoginSupported = true
    @Published public var launchStatusAlerts: [SpaceAlert] = []
    /// User curation overrides survive refreshes and are stored in SQLite.
    @Published public var domainOverrides: [String: Domain] = [:]
    /// First time each stable alert id was observed. Rebuilding rules must not
    /// make an old alert look newly issued.
    @Published public var alertFirstSeen: [String: Date] = [:]
    @Published public var isBootstrapping = false

    public let api: SpaceZeroAPI
    public var database: ArchiveDatabase?
    var launchStatuses: [String: String] = [:]

    private var monitorTask: Task<Void, Never>?
    private var wakeObserver: NSObjectProtocol?
    private var activeObserver: NSObjectProtocol?
    private var openAlertObserver: NSObjectProtocol?
    private var pathMonitor: NWPathMonitor?
    private var pathQueue = DispatchQueue(label: "com.spacezero.command.path")
    private var maintenanceScheduler: NSBackgroundActivityScheduler?
    private var toastTask: Task<Void, Never>?
    var didBootstrap = false
    var primedAlerts = false
    let encoder = JSONEncoder()
    let decoder = JSONDecoder()

    public init(api: SpaceZeroAPI = SpaceZeroAPI(), database: ArchiveDatabase? = nil, autostart: Bool = true) {
        self.api = api
        self.database = database
        if autostart {
            Task { await bootstrap() }
        }
    }

    deinit {
        monitorTask?.cancel()
        toastTask?.cancel()
        pathMonitor?.cancel()
        maintenanceScheduler?.invalidate()
        if let wakeObserver { NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver) }
        if let activeObserver { NotificationCenter.default.removeObserver(activeObserver) }
        if let openAlertObserver { NotificationCenter.default.removeObserver(openAlertObserver) }
    }

    // MARK: - Derived state

    public var allItems: [IntelItem] {
        var seen: Set<String> = []
        return (items + Catalog.blackHoleItems()).filter { seen.insert($0.id).inserted }
    }

    public var latestKp: KpSample? { kp.last }
    public var latestFlare: FlareEvent? { flares.first }
    public var latestPaper: Paper? { papers.first }
    public var latestBlackHolePaper: Paper? { blackHolePapers.first }
    public var latestProton: ProtonSample? { protons.last }
    public var gwEventsLast30Days: Int {
        let cutoff = Date().addingTimeInterval(-30 * 86_400)
        return gwEvents.filter { $0.created >= cutoff }.count
    }

    public func citation(for id: String) -> CrossrefRecord? { citations[id] }
    public func imagery(for id: String) -> ImageryRecord? { imagery[id] }

    public var nextLaunch: Launch? {
        let now = Date()
        return launches.filter { $0.net >= now.addingTimeInterval(-600) }.min { $0.net < $1.net }
            ?? launches.first
    }

    public var closestApproach: CloseApproach? {
        let now = Date()
        return closeApproaches.filter { $0.date >= now && $0.date < now.addingTimeInterval(30 * 86_400) }
            .min { $0.distanceAU < $1.distanceAU }
    }

    public var papersLast24Hours: Int {
        let cutoff = Date().addingTimeInterval(-86_400)
        return papers.filter { $0.published >= cutoff }.count
    }

    public var blackHolePapersLast7Days: Int {
        let cutoff = Date().addingTimeInterval(-7 * 86_400)
        return blackHolePapers.filter { $0.published >= cutoff }.count
    }

    public var onlineSourceCount: Int {
        statuses.values.filter { $0.state == .online || $0.state == .degraded }.count
    }

    /// Related records share an entity/tag with the selection, falling back to
    /// the same domain. This is a local deterministic relation, not a model.
    public func relatedItems(for item: IntelItem, limit: Int = 4) -> [IntelItem] {
        let tokens = Set(item.tags.map { $0.lowercased() }.filter { $0.count >= 3 })
        let candidates = allItems.filter { $0.id != item.id }
        let shared = tokens.isEmpty ? [] : candidates.filter { candidate in
            !Set(candidate.tags.map { $0.lowercased() }).isDisjoint(with: tokens)
        }
        let pool = shared.isEmpty ? candidates.filter { $0.domain == item.domain } : shared
        return Array(pool.sorted {
            if $0.priority == $1.priority { return $0.published > $1.published }
            return $0.priority > $1.priority
        }.prefix(limit))
    }

    public var unseenAlerts: [SpaceAlert] {
        alerts.filter { !seenAlerts.contains($0.id) }
    }

    public var activeAlerts: [SpaceAlert] {
        let now = Date()
        return alerts.filter { now.timeIntervalSince($0.issued) < 30 * 86_400 }
    }

    public var featuredItems: [IntelItem] {
        let pool = items.filter { $0.domain == .news || $0.domain == .blackHole || $0.domain == .research }
        // Primary sources remain authoritative: only fall back to aggregator
        // coverage when no primary record is available for the feature slot.
        let primary = pool.filter { !$0.isAggregator }
        let ranked = (primary.isEmpty ? pool : primary).sorted { lhs, rhs in
            let lhsImage = lhs.imageURL != nil
            let rhsImage = rhs.imageURL != nil
            if lhsImage != rhsImage { return lhsImage }
            if lhs.priority != rhs.priority { return lhs.priority > rhs.priority }
            return lhs.published > rhs.published
        }
        return Array(ranked.prefix(3))
    }

    public var recentItems: [IntelItem] {
        let soon = Date().addingTimeInterval(86_400)
        return items.filter { $0.published <= soon }
            .sorted { $0.published > $1.published }
            .prefix(7)
            .map { $0 }
    }

    public var solarWindStatus: String {
        guard let wind else { return "No sample" }
        return "\(Int(wind.speedKMS.rounded())) km/s · \(Astronomy.solarWindRegime(speed: wind.speedKMS))"
    }

    public var motion: Animation? {
        settings.reduceMotion ? nil : Brand.Motion.enter
    }

    public func status(for id: SourceID) -> SourceStatus {
        statuses[id] ?? SourceStatus(id: id)
    }

    public func isDimmed(_ epistemic: Epistemic) -> Bool {
        filter == .confirmed && epistemic != .confirmed
    }

    public func item(for watch: WatchEntry) -> IntelItem? {
        allItems.first { $0.id == watch.key }
    }

    public func watchStatus(for entry: WatchEntry) -> String {
        if let item = item(for: entry) {
            if item.domain == .mission, let launch = launches.first(where: { item.id == "launch:\($0.id)" }) {
                return launch.countdown
            }
            if item.domain == .neo, let approach = closeApproaches.first(where: { item.id == "neo:\($0.id)" }) {
                return "\(approach.distanceLabel) · \(SpaceFormat.relative(approach.date))"
            }
            return item.metrics.first.map { "\($0.label): \($0.value)" } ?? entry.subtitle
        }
        return entry.subtitle
    }

    // MARK: - Navigation and selection

    public func go(_ section: AppSection) {
        self.section = section
    }

    public func select(_ item: IntelItem?) {
        selected = item
        if item != nil { presentInspector() }
    }

    /// Layout-driven visibility changes must not rewrite the user's saved
    /// inspector preference. Used when the window crosses the compact breakpoint.
    public func hideInspectorForLayout() {
        showInspector = false
    }

    /// Opens the inspector for an explicit selection without changing the
    /// persisted preference.
    public func presentInspector() {
        showInspector = true
    }

    /// Single owner for the inspector preference so the toolbar, Settings and
    /// the ⌘I command cannot drift apart.
    public func setInspectorVisible(_ visible: Bool) {
        showInspector = visible
        var updated = settings
        updated.showInspector = visible
        if updated != settings { updateSettings(updated) }
    }


    public func setFilter(_ filter: Epistemic?) {
        self.filter = filter
    }

    // MARK: - Watchlist

    public func isWatched(_ key: String) -> Bool {
        watchlist.contains { $0.key == key }
    }

    // MARK: - Curation overrides

    public func hasDomainOverride(_ id: String) -> Bool {
        domainOverrides[id] != nil
    }

    public func setDomainOverride(_ domain: Domain, for item: IntelItem) {
        domainOverrides[item.id] = domain
        if let index = items.firstIndex(where: { $0.id == item.id }) {
            items[index] = applyingDomainOverride(to: items[index])
        }
        if selected?.id == item.id {
            selected = applyingDomainOverride(to: item)
        }
        rebuildAlerts()
        persistDomainOverride(id: item.id, domain: domain)
        showToast("Re-tagged as \(domain.label). The override is stored locally.", kind: .success)
    }

    public func clearDomainOverride(for item: IntelItem) {
        domainOverrides.removeValue(forKey: item.id)
        rebuildIntelligence()
        if selected?.id == item.id {
            selected = items.first(where: { $0.id == item.id }) ?? item
        }
        rebuildAlerts()
        persistDomainOverride(id: item.id, domain: nil)
        showToast("Restored the detected domain.", kind: .info)
    }

    func applyDomainOverrides(to input: [IntelItem]) -> [IntelItem] {
        guard !domainOverrides.isEmpty else { return input }
        return input.map(applyingDomainOverride)
    }

    private func applyingDomainOverride(to item: IntelItem) -> IntelItem {
        guard let domain = domainOverrides[item.id] else { return item }
        var copy = item
        copy.domain = domain
        copy.reason = "User override · manually re-tagged as \(domain.label)."
        if !copy.tags.contains("user-override") { copy.tags.append("user-override") }
        return copy
    }

    private func persistDomainOverride(id: String, domain: Domain?) {
        guard let database else { return }
        Task {
            if let domain {
                try? await database.setItemOverride(id: id, domain: domain)
            } else {
                try? await database.clearItemOverride(id: id)
            }
        }
    }

    public func toggleWatch(item: IntelItem) {
        if isWatched(item.id) {
            removeWatch(key: item.id)
        } else {
            let entry = makeWatchEntry(for: item)
            watchlist.insert(entry, at: 0)
            persistWatchlist()
            showToast("Added \(item.title) to watchlist.", kind: .success)
        }
    }

    public func toggleWatch(entry: WatchEntry) {
        if isWatched(entry.key) {
            removeWatch(key: entry.key)
        } else {
            watchlist.insert(entry, at: 0)
            persistWatchlist()
            showToast("Added \(entry.title) to watchlist.", kind: .success)
        }
    }

    public func removeWatch(key: String) {
        watchlist.removeAll { $0.key == key }
        persistWatchlist()
        showToast("Removed from watchlist.", kind: .info)
    }

    public func removeWatch(entry: WatchEntry) {
        removeWatch(key: entry.key)
    }

    private func makeWatchEntry(for item: IntelItem) -> WatchEntry {
        let kind: WatchKind
        switch item.domain {
        case .blackHole: kind = .blackHole
        case .mission: kind = .mission
        case .neo: kind = .object
        case .research: kind = .paper
        default: kind = .item
        }
        let detail = item.metrics.prefix(2).map { "\($0.label) \($0.value)" }.joined(separator: " · ")
        return WatchEntry(
            key: item.id,
            kind: kind,
            title: item.title,
            subtitle: detail.isEmpty ? item.source : detail,
            sourceURL: item.url ?? item.sourceURL
        )
    }

    private func persistWatchlist() {
        guard let database else { return }
        let snapshot = watchlist
        Task { try? await database.saveWatchlist(snapshot) }
    }

    // MARK: - Actions

    /// Only http(s) links from feeds may reach NSWorkspace. This blocks
    /// `file://`, custom schemes and scheme-less strings from untrusted RSS.
    public nonisolated static func safeWebURL(_ string: String?) -> URL? {
        guard let string,
              let url = URL(string: string),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              url.host != nil else { return nil }
        return url
    }

    public func openURL(_ string: String?) {
        guard let url = Self.safeWebURL(string) else {
            showToast("This record has no safe web link.", kind: .error)
            return
        }
        NSWorkspace.shared.open(url)
    }

    public func copyCitation(for item: IntelItem) {
        var parts = [item.title, item.source, item.publicationYear.map(String.init) ?? SpaceFormat.utc(item.published)]
        if let url = item.url { parts.append(url) }
        parts.append("Epistemic status: \(item.epistemic.label)")
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(parts.joined(separator: " · "), forType: .string)
        showToast("Citation copied to clipboard.", kind: .success)
    }

    public func exportItem(_ item: IntelItem) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = "SpaceZero-\(safeFile(item.title)).json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let exporter = JSONEncoder()
        exporter.outputFormatting = [.prettyPrinted, .sortedKeys]
        exporter.dateEncodingStrategy = .iso8601
        do {
            try exporter.encode(item).write(to: url)
            showToast("Record exported.", kind: .success)
        } catch {
            showToast("Export failed: \(error.localizedDescription)", kind: .error)
        }
    }

    public func exportArchive() async {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = "SpaceZero-Intelligence-\(fileStamp()).json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let envelope = ArchiveExport(
            generatedAt: Date(),
            lastSync: lastSync,
            sources: SourceID.allCases.map { status(for: $0) },
            alerts: alerts,
            intelligence: allItems,
            closeApproaches: closeApproaches,
            risks: risks,
            launches: launches,
            papers: papers,
            blackHolePapers: blackHolePapers,
            watchlist: watchlist,
            settings: settings
        )
        let exporter = JSONEncoder()
        exporter.outputFormatting = [.prettyPrinted, .sortedKeys]
        exporter.dateEncodingStrategy = .iso8601
        do {
            try exporter.encode(envelope).write(to: url)
            showToast("Archive exported to \(url.lastPathComponent).", kind: .success)
        } catch {
            showToast("Export failed: \(error.localizedDescription)", kind: .error)
        }
    }

    /// FTS5/BM25 search for the command palette. Recent in-memory records stay
    /// instant; the archive query adds older cached rows and ranked matches.
    public func searchArchive(_ query: String, limit: Int = 40) async -> [IntelItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        guard let database else {
            let needle = trimmed.lowercased()
            return Array(allItems.filter {
                $0.title.lowercased().contains(needle) ||
                $0.summary.lowercased().contains(needle) ||
                $0.source.lowercased().contains(needle)
            }.prefix(limit))
        }
        return (try? await database.searchItems(trimmed, limit: limit)) ?? []
    }

    public func loadArchive(query: String = "") async {
        guard let database else {
            archiveItems = query.isEmpty ? items : items.filter {
                $0.title.localizedCaseInsensitiveContains(query) || $0.summary.localizedCaseInsensitiveContains(query)
            }
            archiveCount = archiveItems.count
            return
        }
        do {
            archiveItems = try await database.searchItems(query)
            archiveCount = try await database.itemCount()
        } catch {
            showToast(error.localizedDescription, kind: .error)
        }
    }

    public func clearArchive() async {
        guard let database else { return }
        do {
            try await database.clearItems()
            archiveItems = []
            archiveCount = 0
            showToast("Local archive cleared. Live sources are unaffected.", kind: .info)
        } catch {
            showToast(error.localizedDescription, kind: .error)
        }
    }

    public func markAlertsSeen() {
        seenAlerts.formUnion(alerts.map(\.id))
        persistSeenAlerts()
    }

    public func markAlertSeen(_ id: String) {
        seenAlerts.insert(id)
        persistSeenAlerts()
    }

    public func updateSettings(_ newValue: AppSettings) {
        let previous = settings
        settings = newValue
        persistSettings()
        if newValue.notificationsEnabled && !previous.notificationsEnabled {
            Task {
                let granted = await NotificationService.shared.requestAuthorization()
                if !granted {
                    settings.notificationsEnabled = false
                    persistSettings()
                    showToast("Notification permission was declined. Enable it in System Settings.", kind: .error)
                } else {
                    showToast("Real-time alerts enabled.", kind: .success)
                }
            }
        }
        if previous.watchTopics != newValue.watchTopics {
            rebuildIntelligence()
        }
        rebuildAlerts()
    }

    // MARK: - Topic watches

    public func addWatchTopic(_ raw: String) {
        let topic = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !topic.isEmpty else { return }
        guard !settings.watchTopics.contains(where: { $0.caseInsensitiveCompare(topic) == .orderedSame }) else {
            showToast("“\(topic)” is already a watched topic.", kind: .info)
            return
        }
        var updated = settings
        updated.watchTopics.append(topic)
        updateSettings(updated)
        showToast("Watching “\(topic)”.", kind: .success)
    }

    public func removeWatchTopic(_ topic: String) {
        var updated = settings
        updated.watchTopics.removeAll { $0 == topic }
        updateSettings(updated)
        showToast("Stopped watching “\(topic)”.", kind: .info)
    }

    // MARK: - Reader enrichment

    public func enrichCitation(for item: IntelItem) async {
        if let existing = citations[item.id] {
            showToast("Crossref · \(existing.citationLabel) · \(existing.doi)", kind: .info)
            return
        }
        do {
            let record: CrossrefRecord
            if let doi = doi(in: item) {
                record = try await api.fetchCrossref(doi: doi)
            } else {
                record = try await api.fetchCrossrefByTitle(title: item.title)
            }
            citations[item.id] = record
            showToast("Crossref · \(record.citationLabel) · \(record.doi)", kind: .success)
        } catch {
            showToast("Crossref enrichment failed: \(error.localizedDescription)", kind: .error)
        }
    }

    private func doi(in item: IntelItem) -> String? {
        if let tagged = item.tags.first(where: { $0.lowercased().hasPrefix("doi:") }) {
            return String(tagged.dropFirst(4)).trimmingCharacters(in: .whitespaces)
        }
        if let url = item.url, let range = url.range(of: "doi.org/") {
            return String(url[range.upperBound...]).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        }
        return nil
    }

    public func loadImagery(for item: IntelItem) async {
        guard imagery[item.id] == nil else { return }
        let primary = item.domain == .blackHole ? "\(item.title) black hole" : item.title
        do {
            imagery[item.id] = try await api.fetchNASAImage(query: primary)
        } catch {
            guard item.domain == .blackHole else {
                showToast("NASA Images: \(error.localizedDescription)", kind: .error)
                return
            }
            do {
                imagery[item.id] = try await api.fetchNASAImage(query: "black hole")
            } catch {
                showToast("NASA Images: \(error.localizedDescription)", kind: .error)
            }
        }
    }

    // MARK: - Login item

    public func setLaunchAtLogin(_ enabled: Bool) {
        do {
            try LaunchAtLogin.set(enabled)
            var updated = settings
            updated.launchAtLogin = LaunchAtLogin.isEnabled
            updateSettings(updated)
            showToast(updated.launchAtLogin ? "SpaceZero will open at login." : "Login item removed.", kind: .success)
        } catch {
            var updated = settings
            updated.launchAtLogin = LaunchAtLogin.isEnabled
            updateSettings(updated)
            showToast(error.localizedDescription, kind: .error)
        }
    }

    // MARK: - Alert routing

    public func openAlert(_ id: String) {
        markAlertSeen(id)
        guard let alert = alerts.first(where: { $0.id == id }) else {
            go(.alerts)
            return
        }
        if let related = alert.relatedItemID,
           let item = allItems.first(where: { $0.id == related }) {
            go(section(for: item.domain))
            select(item)
        } else {
            go(.alerts)
        }
        // A notification can arrive after the last window was closed. The
        // router retains SwiftUI's openWindow action so the scene can be
        // recreated instead of merely activating a windowless app.
        WindowRouter.shared.showMain()
    }

    private func section(for domain: Domain) -> AppSection {
        switch domain {
        case .solar, .neo: return .threats
        case .blackHole: return .blackHoles
        case .mission: return .missions
        case .research: return .research
        case .news, .general: return .liveFeed
        }
    }

    public func showToast(_ text: String, kind: ToastKind = .info) {
        let toast = Toast(text: text, kind: kind)
        self.toast = toast
        toastTask?.cancel()
        toastTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 3_200_000_000)
            if !Task.isCancelled, self.toast?.id == toast.id {
                self.toast = nil
            }
        }
    }

    // MARK: - Persistence helpers

    func persistSettings() {
        guard let database, let data = try? encoder.encode(settings) else { return }
        Task { try? await database.saveCache(data, key: "settings.v1") }
    }

    func persistSeenAlerts() {
        guard let database else { return }
        let payload = Array(seenAlerts.suffix(600))
        guard let data = try? encoder.encode(payload) else { return }
        Task { try? await database.saveCache(data, key: "alerts.seen.v1") }
    }

    func persistAlertFirstSeen() {
        guard let database, let data = try? encoder.encode(alertFirstSeen) else { return }
        Task { try? await database.saveCache(data, key: "alerts.firstSeen.v1") }
    }

    private func fileStamp() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmm"
        formatter.timeZone = TimeZone(identifier: "UTC")
        return formatter.string(from: Date())
    }

    private func safeFile(_ title: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_ "))
        let cleaned = title.unicodeScalars.map { allowed.contains($0) ? Character($0) : "-" }
        return String(cleaned).prefix(60).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Monitoring

    public func beginMonitoring() {
        if wakeObserver == nil {
            wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.didWakeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in await self?.refresh(force: true) }
            }
        }
        if activeObserver == nil {
            activeObserver = NotificationCenter.default.addObserver(
                forName: NSApplication.didBecomeActiveNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in await self?.refresh() }
            }
        }
        installAlertObserver()
        startPathMonitor()
        startMaintenance()

        guard monitorTask == nil else { return }
        monitorTask = Task { @MainActor [weak self] in
            // One wake per minute. Each source then decides from its own cadence
            // whether it is due, so a single timer never hammers slow endpoints.
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 60 * 1_000_000_000)
                guard !Task.isCancelled else { break }
                await self?.refresh()
            }
        }
    }

    public func stopMonitoring() {
        monitorTask?.cancel()
        monitorTask = nil
        pathMonitor?.cancel()
        pathMonitor = nil
        maintenanceScheduler?.invalidate()
        maintenanceScheduler = nil
    }

    private func installAlertObserver() {
        guard openAlertObserver == nil else { return }
        openAlertObserver = NotificationCenter.default.addObserver(
            forName: .spaceZeroOpenAlert,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let id = note.object as? String else { return }
            Task { @MainActor in self?.openAlert(id) }
        }
    }

    private func startPathMonitor() {
        guard pathMonitor == nil else { return }
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor in
                guard let self else { return }
                let offline = path.status != .satisfied
                let wasOffline = self.isOffline
                self.isOffline = offline
                if wasOffline && !offline {
                    await self.refresh()
                }
            }
        }
        monitor.start(queue: pathQueue)
        pathMonitor = monitor
    }

    private func startMaintenance() {
        guard maintenanceScheduler == nil else { return }
        let scheduler = NSBackgroundActivityScheduler(identifier: "com.spacezero.command.maintenance")
        scheduler.repeats = true
        scheduler.interval = 6 * 3600
        scheduler.tolerance = 30 * 60
        scheduler.qualityOfService = .utility
        scheduler.schedule { [weak self] completion in
            Task { @MainActor in
                await self?.runMaintenance()
                completion(.finished)
            }
        }
        maintenanceScheduler = scheduler
    }

    private func runMaintenance() async {
        guard let database else { return }
        let cutoff = Date().addingTimeInterval(-Double(max(1, settings.retainDays)) * 86_400)
        try? await database.pruneItems(olderThan: cutoff)
        try? await database.pruneFetchLog(olderThan: Date().addingTimeInterval(-30 * 86_400))
        _ = try? await database.integrityCheck()
        archiveCount = (try? await database.itemCount()) ?? archiveCount
    }
}

public extension Notification.Name {
    static let spaceZeroOpenAlert = Notification.Name("com.spacezero.command.openAlert")
}

// MARK: - Export envelope

public struct ArchiveExport: Codable {
    public var generatedAt: Date
    public var lastSync: Date?
    public var sources: [SourceStatus]
    public var alerts: [SpaceAlert]
    public var intelligence: [IntelItem]
    public var closeApproaches: [CloseApproach]
    public var risks: [SentryRisk]
    public var launches: [Launch]
    public var papers: [Paper]
    public var blackHolePapers: [Paper]
    public var watchlist: [WatchEntry]
    public var settings: AppSettings
}
