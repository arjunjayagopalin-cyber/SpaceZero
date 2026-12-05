import SwiftUI

/// Deep-space backdrop: midnight gradient, restrained blue atmospheric light and a
/// deterministic star field. No looping decoration; it is a static sky.
public struct SpaceBackground: View {
    public init() {}

    public var body: some View {
        GeometryReader { geometry in
            ZStack {
                LinearGradient(
                    colors: [Brand.surfaceLowest, Brand.background, Color(hex: 0x0B1019)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                RadialGradient(
                    colors: [Brand.primaryContainer.opacity(0.13), Brand.primaryContainer.opacity(0.03), .clear],
                    center: UnitPoint(x: 0.76, y: 0.08),
                    startRadius: 10,
                    endRadius: max(geometry.size.width, geometry.size.height) * 0.85
                )

                RadialGradient(
                    colors: [Brand.mint.opacity(0.05), .clear],
                    center: UnitPoint(x: 0.12, y: 0.88),
                    startRadius: 0,
                    endRadius: max(geometry.size.width, geometry.size.height) * 0.55
                )

                Starfield()
                    .opacity(0.9)
            }
            .ignoresSafeArea()
        }
        .ignoresSafeArea()
    }
}

private struct Starfield: View {
    var body: some View {
        Canvas { context, size in
            for star in StarfieldData.stars {
                let point = CGPoint(x: star.x * size.width, y: star.y * size.height)
                let radius = star.radius
                let rect = CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2)
                let color = star.warm ? Brand.tertiary : Brand.primary
                context.fill(Path(ellipseIn: rect), with: .color(color.opacity(star.opacity)))
                if star.bright {
                    var glow = context
                    glow.addFilter(.blur(radius: 2.4))
                    glow.fill(Path(ellipseIn: rect.insetBy(dx: -1.6, dy: -1.6)), with: .color(color.opacity(star.opacity * 0.4)))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private enum StarfieldData {
    struct Star {
        var x: Double
        var y: Double
        var radius: Double
        var opacity: Double
        var warm: Bool
        var bright: Bool
    }

    private struct Generator: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E3779B97F4A7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return z ^ (z >> 31)
        }
    }

    static let stars: [Star] = {
        var generator = Generator(state: 0x5ACE_2E80)
        return (0..<210).map { index in
            let x = Double.random(in: 0...1, using: &generator)
            let y = Double.random(in: 0...1, using: &generator)
            let radius = Double.random(in: 0.35...1.15, using: &generator)
            let opacity = Double.random(in: 0.12...0.55, using: &generator)
            let warm = index % 19 == 0
            let bright = index % 23 == 0
            return Star(x: x, y: y, radius: bright ? radius * 1.8 : radius, opacity: bright ? min(opacity + 0.25, 0.85) : opacity, warm: warm, bright: bright)
        }
    }()
}
