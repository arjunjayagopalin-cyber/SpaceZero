import AppKit

/// Keeps SwiftUI's `openWindow` action alive after the last window is closed.
/// The action is installed by RootView; the store can then reopen the main
/// scene when a notification is clicked.
@MainActor
public final class WindowRouter {
    public static let shared = WindowRouter()
    private init() {}

    public var openMain: (() -> Void)?

    public func showMain() {
        openMain?()
        NSApp.activate(ignoringOtherApps: true)
        if let window = NSApp.windows.first(where: { $0.canBecomeMain }) {
            window.makeKeyAndOrderFront(nil)
        }
    }
}
