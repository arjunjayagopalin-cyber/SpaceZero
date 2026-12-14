import SwiftUI
import AppKit
import CoreText

// MARK: - Color helpers

public extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

// MARK: - Design tokens

/// SpaceZero mission-control design tokens.
/// Values mirror `UI interface/spacezero_design_system.md`.
public enum Brand {
    // Surfaces — deep midnight blue, never pure black.
    public static let background = Color(hex: 0x0E131E)
    public static let surfaceLowest = Color(hex: 0x090E19)
    public static let surfaceLow = Color(hex: 0x171B27)
    public static let surface = Color(hex: 0x1B1F2B)
    public static let surfaceHigh = Color(hex: 0x252A36)
    public static let surfaceHighest = Color(hex: 0x303541)
    public static let surfaceBright = Color(hex: 0x343946)

    // Foreground
    public static let onSurface = Color(hex: 0xDEE2F2)
    public static let onSurfaceVariant = Color(hex: 0xC0C7D5)
    public static let outline = Color(hex: 0x8A919E)
    public static let outlineVariant = Color(hex: 0x404753)
    public static let surfaceVariant = Color(hex: 0x404753)

    // Accents
    public static let primary = Color(hex: 0xA6C8FF)
    public static let primaryContainer = Color(hex: 0x3192FC)
    public static let onPrimary = Color(hex: 0x00315F)
    public static let onPrimaryContainer = Color(hex: 0x002851)

    public static let secondary = Color(hex: 0x46F5B4)
    public static let secondaryContainer = Color(hex: 0x04D899)
    public static let onSecondary = Color(hex: 0x003825)

    public static let tertiary = Color(hex: 0xFFB782)
    public static let tertiaryContainer = Color(hex: 0xDE7403)
    public static let onTertiary = Color(hex: 0x4F2500)

    public static let error = Color(hex: 0xFFB4AB)
    public static let errorContainer = Color(hex: 0x93000A)

    public static let electricBlue = Color(hex: 0x2E90FA)
    public static let mint = Color(hex: 0x2EE6A6)
    public static let preliminaryViolet = Color(hex: 0x9E8CFC)

    // Trust / domain accents
    public static let solarGold = Color(hex: 0xF5C26B)
    public static let neoOrange = Color(hex: 0xE8965A)
    public static let researchIndigo = Color(hex: 0x8FA8FF)

    // Glyphs — SF Symbols only; Apple ships no `rocket`, so launches share one token.
    public static let launchSymbol = "location.north.fill"

    // Spacing — 8pt base grid.
    public enum Space {
        public static let xxs: CGFloat = 4
        public static let xs: CGFloat = 8
        public static let sm: CGFloat = 12
        public static let md: CGFloat = 16
        public static let lg: CGFloat = 24
        public static let xl: CGFloat = 32
        public static let section: CGFloat = 40
        public static let page: CGFloat = 24
    }

    // Radii — macOS Sequoia / Liquid Glass conventions.
    public enum Radius {
        public static let sm: CGFloat = 6
        public static let standard: CGFloat = 10
        public static let md: CGFloat = 12
        public static let lg: CGFloat = 16
        public static let xl: CGFloat = 20
    }

    // Motion
    public enum Motion {
        public static let state = Animation.easeOut(duration: 0.1)
        public static let enter = Animation.timingCurve(0.2, 0, 0, 1, duration: 0.22)
        public static let exit = Animation.timingCurve(0.3, 0, 1, 1, duration: 0.15)
    }

    // Layout
    public static let sidebarWidth: CGFloat = 232
    public static let inspectorWidth: CGFloat = 340
    public static let minWindowWidth: CGFloat = 1120
    public static let minWindowHeight: CGFloat = 720
}

// MARK: - Typography

public enum BrandFont {
    public static func display(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        switch weight {
        case .bold, .heavy, .black: return .custom("Exo2-Bold", size: size)
        case .medium: return .custom("Exo2-Medium", size: size)
        default: return .custom("Exo2-SemiBold", size: size)
        }
    }

    public static func body(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        switch weight {
        case .semibold, .bold, .heavy, .black: return .custom("CommissionerThin-SemiBold", size: size)
        case .medium: return .custom("CommissionerThin-Medium", size: size)
        default: return .custom("CommissionerThin-Regular", size: size)
        }
    }

    public static func mono(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        weight == .medium ? .custom("ChivoMonoMedium-Medium", size: size) : .custom("ChivoMonoMedium-Regular", size: size)
    }

    /// Registers the bundled OFL typefaces for this process.
    public static func register() {
        var directories: [URL] = []
        if let url = Bundle.module.url(forResource: "Fonts", withExtension: nil, subdirectory: "Resources") {
            directories.append(url)
        }
        if let url = Bundle.module.url(forResource: "Fonts", withExtension: nil) {
            directories.append(url)
        }
        for dir in directories {
            let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
            for file in files where file.pathExtension == "ttf" {
                CTFontManagerRegisterFontsForURL(file as CFURL, .process, nil)
            }
        }
    }
}

// MARK: - Bundled brand assets

public enum BrandAssets {
    public static let logo: NSImage? = {
        let url = Bundle.module.url(forResource: "logo", withExtension: "png", subdirectory: "Resources")
            ?? Bundle.module.url(forResource: "logo", withExtension: "png")
        guard let url else { return nil }
        return NSImage(contentsOf: url)
    }()

    public static var version: String { "0.1.0" }
}

// MARK: - Glass and window surfaces

public struct VisualEffectView: NSViewRepresentable {
    public var material: NSVisualEffectView.Material
    public var blendingMode: NSVisualEffectView.BlendingMode

    public init(material: NSVisualEffectView.Material = .sidebar, blendingMode: NSVisualEffectView.BlendingMode = .behindWindow) {
        self.material = material
        self.blendingMode = blendingMode
    }

    public func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        view.isEmphasized = true
        return view
    }

    public func updateNSView(_ view: NSVisualEffectView, context: Context) {
        view.material = material
        view.blendingMode = blendingMode
    }
}

public struct WindowConfigurator: NSViewRepresentable {
    public init() {}

    public func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            window.title = "SpaceZero"
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.isMovableByWindowBackground = true
            window.backgroundColor = NSColor(Brand.surfaceLowest)
            window.minSize = NSSize(width: Brand.minWindowWidth, height: Brand.minWindowHeight)
            window.appearance = NSAppearance(named: .darkAqua)
        }
        return view
    }

    public func updateNSView(_ view: NSView, context: Context) {}
}

// MARK: - Reusable typographic styles

public extension View {
    func displayStyle(_ size: CGFloat, weight: Font.Weight = .semibold) -> some View {
        self.font(BrandFont.display(size, weight: weight))
            .foregroundStyle(Brand.onSurface)
    }

    func bodyStyle(_ size: CGFloat = 13, weight: Font.Weight = .regular, color: Color = Brand.onSurfaceVariant) -> some View {
        self.font(BrandFont.body(size, weight: weight))
            .foregroundStyle(color)
    }

    func monoStyle(_ size: CGFloat = 12, weight: Font.Weight = .regular, color: Color = Brand.onSurface) -> some View {
        self.font(BrandFont.mono(size, weight: weight))
            .monospacedDigit()
            .foregroundStyle(color)
    }

    func labelStyle(_ size: CGFloat = 11, color: Color = Brand.onSurfaceVariant) -> some View {
        self.font(BrandFont.body(size, weight: .semibold))
            .tracking(0.6)
            .textCase(.uppercase)
            .foregroundStyle(color)
    }
}

// MARK: - Date + number formatting

public enum SpaceFormat {
    public static let utcTimestamp: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm"
        f.timeZone = TimeZone(identifier: "UTC")
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    public static let utcClock: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        f.timeZone = TimeZone(identifier: "UTC")
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    public static func utc(_ date: Date) -> String {
        utcTimestamp.string(from: date) + " UTC"
    }

    public static func relative(_ date: Date, now: Date = Date()) -> String {
        let delta = now.timeIntervalSince(date)
        if delta < 0 {
            let ahead = -delta
            if ahead < 3600 { return "in \(Int(ahead / 60))m" }
            if ahead < 86_400 { return "in \(Int(ahead / 3600))h" }
            return "in \(Int(ahead / 86_400))d"
        }
        if delta < 60 { return "just now" }
        if delta < 3600 { return "\(Int(delta / 60))m ago" }
        if delta < 86_400 { return "\(Int(delta / 3600))h ago" }
        if delta < 86_400 * 30 { return "\(Int(delta / 86_400))d ago" }
        return utcTimestamp.string(from: date).prefix(10).description
    }

    public static func shortDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "MMM d"
        f.timeZone = .current
        return f.string(from: date)
    }

    public static func dayAndMonth(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "MMM d, yyyy"
        f.timeZone = TimeZone(identifier: "UTC")
        return f.string(from: date)
    }

    public static func decimal(_ value: Double, _ digits: Int = 2) -> String {
        String(format: "%.\(digits)f", value)
    }

    public static func grouped(_ value: Double, _ digits: Int = 0) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.minimumFractionDigits = digits
        f.maximumFractionDigits = digits
        return f.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    public static func compact(_ value: Double) -> String {
        if value >= 1e9 { return decimal(value / 1e9, 2) + "B" }
        if value >= 1e6 { return decimal(value / 1e6, 2) + "M" }
        if value >= 1e3 { return decimal(value / 1e3, 1) + "k" }
        return decimal(value, value < 10 ? 2 : 0)
    }

    /// "T-14d 06:42:18" mission-clock style countdown.
    public static func countdown(to date: Date, now: Date = Date()) -> String {
        let interval = date.timeIntervalSince(now)
        let prefix = interval >= 0 ? "T−" : "T+"
        let total = Int(abs(interval))
        let days = total / 86_400
        let hours = (total % 86_400) / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if days > 0 {
            return String(format: "%@%dd %02d:%02d:%02d", prefix, days, hours, minutes, seconds)
        }
        return String(format: "%@%02d:%02d:%02d", prefix, hours, minutes, seconds)
    }
}
