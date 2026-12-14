import Foundation

public extension Bundle {
    /// True when this process runs from a real `.app` bundle. `swift run` starts
    /// an unbundled executable, where UserNotifications and SMAppService fail.
    var isAppBundle: Bool { bundleIdentifier != nil }
}
