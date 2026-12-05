import SwiftUI

/// A deterministic, static editorial backdrop for the featured story and launch hero.
/// It keeps the hero composed while a remote press image loads (or when the feed has none).
struct FeaturedBackdrop: View {
    var accent: Color

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Brand.surfaceHigh, Brand.surfaceLow, Brand.surfaceLowest],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [accent.opacity(0.40), accent.opacity(0.10), .clear],
                center: UnitPoint(x: 0.76, y: 0.30),
                startRadius: 4,
                endRadius: 380
            )
            RadialGradient(
                colors: [Color.white.opacity(0.10), .clear],
                center: UnitPoint(x: 0.78, y: 0.32),
                startRadius: 0,
                endRadius: 130
            )
            Canvas { context, size in
                for index in 0..<58 {
                    let x = abs((sin(Double(index) * 12.9898) * 43758.5453).truncatingRemainder(dividingBy: 1)) * size.width
                    let y = abs((sin(Double(index) * 78.233) * 12543.123).truncatingRemainder(dividingBy: 1)) * size.height
                    let radius = 0.5 + Double(index % 4) * 0.3
                    context.fill(
                        Path(ellipseIn: CGRect(x: x, y: y, width: radius * 2, height: radius * 2)),
                        with: .color((index % 9 == 0 ? Brand.tertiary : Color.white).opacity(0.16 + Double(index % 4) * 0.07))
                    )
                }
                for index in 0..<4 {
                    let inset = CGFloat(120 + index * 62)
                    let rect = CGRect(
                        x: size.width * 0.75 - inset * 0.5,
                        y: size.height * 0.34 - inset * 0.5,
                        width: inset,
                        height: inset
                    )
                    var ring = context
                    ring.addFilter(.blur(radius: index == 0 ? 1.4 : 0))
                    ring.stroke(
                        Path(ellipseIn: rect),
                        with: .color(accent.opacity(0.24 - Double(index) * 0.04)),
                        lineWidth: index == 0 ? 1.4 : 0.8
                    )
                }
                let horizon = CGRect(x: size.width * 0.52, y: size.height * 0.82, width: size.width * 0.44, height: 22)
                var glow = context
                glow.addFilter(.blur(radius: 18))
                glow.fill(Path(ellipseIn: horizon), with: .color(accent.opacity(0.22)))
            }
            .allowsHitTesting(false)
        }
    }
}
