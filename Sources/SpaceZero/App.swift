import SwiftUI
import AppKit
import UserNotifications
import SpaceZeroKit

@main
struct SpaceZeroApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store: SpaceZeroStore

    init() {
        BrandFont.register()
        // Durable cache for press imagery loaded by AsyncImage; the scientific
        // API session stays ephemeral so data is always revalidated. Always
        // resolve an absolute caches path, not a working-directory-relative one.
        let imageCacheDirectory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        URLCache.shared = URLCache(
            memoryCapacity: 64 * 1_024 * 1_024,
            diskCapacity: 512 * 1_024 * 1_024,
            diskPath: imageCacheDirectory.appendingPathComponent("SpaceZeroImages", isDirectory: true).path
        )
        let database = try? ArchiveDatabase()
        _store = StateObject(wrappedValue: SpaceZeroStore(database: database))
    }

    var body: some Scene {
        WindowGroup("SpaceZero", id: "main") {
            RootView()
                .environmentObject(store)
                .frame(minWidth: Brand.minWindowWidth, minHeight: Brand.minWindowHeight)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1440, height: 1000)
        .commands {
            CommandGroup(replacing: .newItem) {}

            CommandMenu("Navigate") {
                ForEach(AppSection.allCases) { section in
                    Button(section.title) {
                        store.go(section)
                    }
                    .keyboardShortcut(shortcut(for: section), modifiers: .command)
                }

                Divider()

                Button("Command palette…") {
                    store.searchPresented = true
                }
                .keyboardShortcut("k", modifiers: .command)
            }

            CommandMenu("SpaceZero") {
                Button("Refresh all feeds") {
                    Task { await store.refresh(force: true, announce: true) }
                }
                .keyboardShortcut("r", modifiers: .command)

                Button(store.settings.launchAtLogin ? "Disable open at login" : "Open at login") {
                    store.setLaunchAtLogin(!store.settings.launchAtLogin)
                }
                .disabled(!store.launchAtLoginSupported)

                Button(store.showInspector ? "Hide inspector" : "Show inspector") {
                    store.setInspectorVisible(!store.showInspector)
                }
                .keyboardShortcut("i", modifiers: .command)

                Button(store.filter == .confirmed ? "Show all data" : "Show confirmed only") {
                    store.setFilter(store.filter == .confirmed ? nil : .confirmed)
                }
                .keyboardShortcut("f", modifiers: [.command, .shift])

                Divider()

                Button("Export archive…") {
                    Task { await store.exportArchive() }
                }
                .keyboardShortcut("e", modifiers: [.command, .shift])

                Button("Mark all alerts read") {
                    store.markAlertsSeen()
                }
                .keyboardShortcut("m", modifiers: [.command, .shift])
            }
        }

        MenuBarExtra {
            MenuBarView()
                .environmentObject(store)
        } label: {
            HStack(spacing: 3) {
                Image(systemName: store.unseenAlerts.isEmpty ? "circle.dotted" : "bell.badge.fill")
                if !store.unseenAlerts.isEmpty {
                    Text("\(min(store.unseenAlerts.count, 99))")
                }
            }
        }
        .menuBarExtraStyle(.window)
    }

    private func shortcut(for section: AppSection) -> KeyEquivalent {
        guard let character = section.shortcut else { return "?" }
        return KeyEquivalent(character)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // UserNotifications raises an uncatchable exception in an unbundled
        // process (`swift run`), so only wire the delegate inside a real bundle.
        if Bundle.main.isAppBundle {
            UNUserNotificationCenter.current().delegate = self
        }
        NSApp.setActivationPolicy(.regular)
        if let logo = BrandAssets.logo {
            NSApp.applicationIconImage = logo
        }
        NSApp.activate(ignoringOtherApps: true)

        DispatchQueue.main.async {
            guard let window = NSApp.windows.first else { return }
            window.title = "SpaceZero"
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.isMovableByWindowBackground = true
            window.backgroundColor = NSColor(Brand.surfaceLowest)
            window.minSize = NSSize(width: Brand.minWindowWidth, height: Brand.minWindowHeight)
            window.appearance = NSAppearance(named: .darkAqua)
        }
    }

    // Keep the menu-bar companion and scheduler alive after the last window closes.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let identifier = response.notification.request.identifier
        DispatchQueue.main.async {
            NSApp.activate(ignoringOtherApps: true)
            NotificationCenter.default.post(name: .spaceZeroOpenAlert, object: identifier)
        }
        completionHandler()
    }
}
