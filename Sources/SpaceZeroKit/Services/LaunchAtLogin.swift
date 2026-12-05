import Foundation
import ServiceManagement

/// Thin wrapper around `SMAppService.mainApp`. Registration only succeeds for a
/// real, installed `.app` bundle with a stable identifier; a `swift run`
/// executable has no bundle and therefore reports unsupported rather than
/// pretending the setting worked.
public enum LaunchAtLogin {
    public static var isSupported: Bool {
        Bundle.main.bundleIdentifier != nil
    }

    public static var isEnabled: Bool {
        guard isSupported else { return false }
        return SMAppService.mainApp.status == .enabled
    }

    public static func set(_ enabled: Bool) throws {
        guard isSupported else { throw LaunchAtLoginError.unsupported }
        if enabled {
            if SMAppService.mainApp.status != .enabled {
                try SMAppService.mainApp.register()
            }
        } else if SMAppService.mainApp.status == .enabled {
            try SMAppService.mainApp.unregister()
        }
    }
}

public enum LaunchAtLoginError: LocalizedError {
    case unsupported

    public var errorDescription: String? {
        "Login items require the installed SpaceZero.app bundle. Build it with Scripts/build-app.sh and copy it to ~/Applications."
    }
}
