import AppKit
import SwiftUI
import SpaceZeroKit

@MainActor
func renderSection(
    _ name: String,
    store: SpaceZeroStore,
    section: AppSection,
    inspector: Bool,
    palette: Bool = false,
    size: NSSize = NSSize(width: 1440, height: 1000),
    directory: URL
) {
    store.section = section
    store.showInspector = inspector
    store.searchPresented = palette
    store.toast = nil
    store.settings.reduceMotion = true

    let root = RootView()
        .environmentObject(store)
        .frame(width: size.width, height: size.height)

    let hosting = NSHostingView(rootView: root)
    hosting.frame = NSRect(origin: .zero, size: size)
    hosting.appearance = NSAppearance(named: .darkAqua)

    let window = NSWindow(
        contentRect: NSRect(origin: .zero, size: size),
        styleMask: [.borderless],
        backing: .buffered,
        defer: false
    )
    window.isReleasedWhenClosed = false
    window.backgroundColor = NSColor(Brand.surfaceLowest)
    window.appearance = NSAppearance(named: .darkAqua)
    window.contentView = hosting
    window.setFrameOrigin(NSPoint(x: -30_000, y: -30_000))
    window.orderFrontRegardless()

    RunLoop.main.run(until: Date().addingTimeInterval(1.0))
    hosting.layoutSubtreeIfNeeded()

    guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else {
        print("✗ \(name): unable to allocate bitmap")
        window.orderOut(nil)
        return
    }
    hosting.cacheDisplay(in: hosting.bounds, to: rep)

    guard let data = rep.representation(using: .png, properties: [:]) else {
        print("✗ \(name): PNG encoding failed")
        window.orderOut(nil)
        return
    }
    let url = directory.appendingPathComponent("\(name).png")
    do {
        try data.write(to: url)
        print("✓ \(name).png  \(rep.pixelsWide)×\(rep.pixelsHigh)")
    } catch {
        print("✗ \(name): \(error.localizedDescription)")
    }
    window.orderOut(nil)
}

@MainActor
func runSnapshot() async {
    BrandFont.register()
    let app = NSApplication.shared
    app.setActivationPolicy(.prohibited)

    let database = try? ArchiveDatabase()
    let store = SpaceZeroStore(database: database, autostart: false)
    store.settings.reduceMotion = true

    print("Bootstrapping archive and scientific feeds…")
    await store.bootstrap()
    store.stopMonitoring()
    print("Sync complete · \(store.items.count) intelligence items · \(store.onlineSourceCount)/\(SourceID.allCases.count) feeds")
    for id in SourceID.allCases {
        let status = store.status(for: id)
        print("  \(id.rawValue): \(status.state.rawValue) · \(status.recordCount) records · \(status.message ?? "ok")")
    }
    print("  scout=\(store.scoutObjects.count) fireballs=\(store.fireballs.count) protons=\(store.protons.count) gw=\(store.gwEvents.count) snapi=\(store.snapiNews.count) exoplanets=\(store.exoplanetCount.map(String.init) ?? "nil")")
    print("  papers=" + store.papers.prefix(3).map { "\($0.published) (\(SpaceFormat.relative($0.published)))" }.joined(separator: " | "))
    print("  papersLast24h=\(store.papersLast24Hours) gwLast30d=\(store.gwEventsLast30Days)")
    if let arxiv = store.items.first(where: { $0.id.hasPrefix("arxiv:") }) {
        print("  arxiv fetchedAt=\(arxiv.fetchedAt.map(String.init(describing:)) ?? "nil") sourceLast=\(store.status(for: .arxiv).lastSuccess.map(String.init(describing:)) ?? "nil")")
    }
    print("  alerts=\(store.alerts.count) domains=" + Dictionary(grouping: store.alerts, by: \.domain).map { "\($0.key.rawValue):\($0.value.count)" }.sorted().joined(separator: " "))
    for alert in store.alerts.prefix(10) {
        print("    [\(alert.domain.rawValue)] \(alert.title) · \(alert.issued)")
    }
    if CommandLine.arguments.contains("--smoke") {
        return
    }

    let directory = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Snapshots", isDirectory: true)
    try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

    let renders: [(String, AppSection, Bool, Bool)] = [
        ("overview", .overview, true, false),
        ("overview-wide", .overview, false, false),
        ("live-feed", .liveFeed, true, false),
        ("alerts", .alerts, true, false),
        ("black-holes", .blackHoles, true, false),
        ("threats", .threats, true, false),
        ("missions", .missions, true, false),
        ("research", .research, true, false),
        ("watchlist", .watchlist, false, false),
        ("sources", .sources, false, false),
        ("archive", .archive, false, false),
        ("palette", .overview, true, true)
    ]

    let only = CommandLine.arguments
        .first(where: { $0.hasPrefix("--only=") })?
        .split(separator: "=", maxSplits: 1)
        .last
        .map(String.init)
    for (name, section, inspector, palette) in renders where only == nil || only == name {
        renderSection(name, store: store, section: section, inspector: inspector, palette: palette, directory: directory)
    }

    // Design-system breakpoint checks: the inspector must overlay at 1280 and
    // below, and the fixed-width bento rows must still fit at the minimum size.
    renderSection("overview-1280", store: store, section: .overview, inspector: false,
                  size: NSSize(width: 1280, height: 900), directory: directory)
    renderSection("overview-1120", store: store, section: .overview, inspector: false,
                  size: NSSize(width: 1120, height: 720), directory: directory)
    renderSection("overview-drawer-1120", store: store, section: .overview, inspector: true,
                  size: NSSize(width: 1120, height: 720), directory: directory)
    renderSection("overview-1400", store: store, section: .overview, inspector: false,
                  size: NSSize(width: 1400, height: 900), directory: directory)
    renderSection("overview-1401", store: store, section: .overview, inspector: true,
                  size: NSSize(width: 1401, height: 900), directory: directory)

    print("Snapshots written to \(directory.path)")
}

await runSnapshot()
