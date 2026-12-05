import SwiftUI

/// Procedural accretion-disk model driven by the selected object's measured mass and
/// distance, plus a Kerr spin parameter. Geometry is illustrative, not to scale; the
/// numeric readouts beside it are computed from published measurements.
public struct AccretionDiskView: View {
    public var spin: Double
    public var massSolar: Double
    public var distanceParsec: Double
    public var showsStars: Bool

    public init(spin: Double = 0.6, massSolar: Double = 4.297e6, distanceParsec: Double = 8_277, showsStars: Bool = true) {
        self.spin = spin
        self.massSolar = massSolar
        self.distanceParsec = distanceParsec
        self.showsStars = showsStars
    }

    private var shadowMicroarcseconds: Double {
        Astronomy.shadowDiameterMicroarcseconds(massSolar: massSolar, distanceParsec: distanceParsec)
    }

    public var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width * 0.54, y: size.height * 0.52)
            let minDimension = min(size.width, size.height)

            if showsStars {
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                    Gradient(colors: [Brand.surfaceLowest.opacity(0.95), Brand.surfaceLow.opacity(0.9)]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: size.width, y: size.height)
                ))
                drawStars(context: &context, size: size)
            }

            let normalized = min(max((log10(max(shadowMicroarcseconds, 0.05)) - 0.4) / 2.3, 0), 1)
            let shadowRadius = minDimension * (0.075 + 0.055 * normalized)
            let isco = Astronomy.iscoGravitationalRadii(spin: spin)
            let innerRadius = shadowRadius * (1.32 + 0.09 * min(isco / 6, 1.6))
            let outerRadius = minDimension * 0.54

            // Outer relativistic beaming halo.
            context.fill(
                Path(ellipseIn: CGRect(x: center.x - outerRadius * 1.02, y: center.y - outerRadius * 0.34, width: outerRadius * 2.04, height: outerRadius * 0.68)),
                with: .radialGradient(
                    Gradient(colors: [Brand.tertiary.opacity(0.10), Brand.neoOrange.opacity(0.03), .clear]),
                    center: center,
                    startRadius: shadowRadius,
                    endRadius: outerRadius
                )
            )

            // Back half of the disk.
            drawDisk(context: &context, center: center, inner: innerRadius, outer: outerRadius, front: false, spin: spin)

            // Event-horizon shadow.
            let shadowRect = CGRect(x: center.x - shadowRadius, y: center.y - shadowRadius, width: shadowRadius * 2, height: shadowRadius * 2)
            context.fill(Path(ellipseIn: shadowRect), with: .color(Color.black.opacity(0.97)))
            context.stroke(Path(ellipseIn: shadowRect.insetBy(dx: -0.5, dy: -0.5)), with: .color(Brand.primary.opacity(0.18)), lineWidth: 1)

            // Lensed underside of the disk.
            let lensRect = CGRect(x: center.x - shadowRadius * 1.55, y: center.y - shadowRadius * 0.42, width: shadowRadius * 3.1, height: shadowRadius * 0.84)
            var lensPath = Path()
            lensPath.addEllipse(in: lensRect)
            var lensContext = context
            lensContext.addFilter(.blur(radius: 1.2))
            lensContext.stroke(lensPath, with: .linearGradient(
                Gradient(colors: [Brand.primary.opacity(0.75), Brand.tertiary.opacity(0.4), Brand.primary.opacity(0.5)]),
                startPoint: CGPoint(x: lensRect.minX, y: lensRect.midY),
                endPoint: CGPoint(x: lensRect.maxX, y: lensRect.midY)
            ), lineWidth: 1.4)

            // Front half occludes the shadow rim.
            drawDisk(context: &context, center: center, inner: innerRadius, outer: outerRadius, front: true, spin: spin)

            // Photon ring.
            var photon = context
            photon.addFilter(.blur(radius: 1.5))
            let photonRect = shadowRect.insetBy(dx: -shadowRadius * 0.035, dy: -shadowRadius * 0.035)
            photon.stroke(Path(ellipseIn: photonRect), with: .color(Brand.primary.opacity(0.9)), lineWidth: 1.4)
            context.stroke(Path(ellipseIn: photonRect), with: .color(Color.white.opacity(0.65)), lineWidth: 0.7)

            // Hot spot: Doppler-boosted knot in the approaching side.
            let spotAngle = 2.35 + spin * 0.6
            let spotRadius = (innerRadius + outerRadius) * 0.52
            let spot = CGPoint(x: center.x + cos(spotAngle) * spotRadius, y: center.y + sin(spotAngle) * spotRadius * 0.30)
            var glow = context
            glow.addFilter(.blur(radius: 4))
            glow.fill(Path(ellipseIn: CGRect(x: spot.x - 5, y: spot.y - 2.5, width: 10, height: 5)), with: .color(Brand.tertiary.opacity(0.55)))
        }
        .accessibilityLabel("Accretion disk model. Event horizon shadow, photon ring and Doppler-beamed disk.")
    }

    private func drawStars(context: inout GraphicsContext, size: CGSize) {
        for index in 0..<70 {
            let x = (sin(Double(index) * 12.9898) * 43758.5453).truncatingRemainder(dividingBy: 1)
            let y = (sin(Double(index) * 78.233) * 12543.123).truncatingRemainder(dividingBy: 1)
            let px = abs(x) * size.width
            let py = abs(y) * size.height
            let radius = 0.4 + Double(index % 3) * 0.35
            let opacity = 0.10 + Double(index % 5) * 0.055
            context.fill(
                Path(ellipseIn: CGRect(x: px, y: py, width: radius * 2, height: radius * 2)),
                with: .color((index % 11 == 0 ? Brand.tertiary : Brand.primary).opacity(opacity))
            )
        }
    }

    private func drawDisk(context: inout GraphicsContext, center: CGPoint, inner: CGFloat, outer: CGFloat, front: Bool, spin: Double) {
        let rings = 9
        let segments = 168
        let squash: CGFloat = 0.30

        for ring in 0..<rings {
            let t = CGFloat(ring) / CGFloat(rings - 1)
            let radius = inner + (outer - inner) * t
            let ringOpacity = 0.32 + 0.62 * (1 - t)
            let palette: Color
            if t < 0.32 {
                palette = Color(hex: 0xEAF4FF)
            } else if t < 0.62 {
                palette = Brand.tertiary
            } else {
                palette = Brand.neoOrange
            }

            for segment in 0..<segments {
                let angle = Double(segment) / Double(segments) * 2 * .pi
                let sine = sin(angle)
                if front != (sine >= 0) { continue }

                let x = center.x + CGFloat(cos(angle)) * radius
                let y = center.y + CGFloat(sine) * radius * squash
                let beaming = 0.36 + 0.64 * ((1 - cos(angle)) / 2)
                let alpha = ringOpacity * beaming * (front ? 1.0 : 0.55)
                let width = max(2.0, (outer - inner) / CGFloat(rings) * 0.9)
                let rect = CGRect(x: x - width * 0.5, y: y - 0.9, width: width, height: 1.8)
                context.fill(Path(ellipseIn: rect), with: .color(palette.opacity(alpha)))
            }
        }

        // Inner rim highlight.
        if front {
            let rect = CGRect(x: center.x - inner, y: center.y - inner * squash, width: inner * 2, height: inner * squash * 2)
            context.stroke(Path(ellipseIn: rect), with: .color(Color.white.opacity(0.35)), lineWidth: 1)
        }
    }
}

/// Compact published-physics readouts for a black hole and a hypothetical spin.
public struct BlackHolePhysics {
    public var massSolar: Double
    public var distanceParsec: Double
    public var spin: Double

    public var shadowMicroarcseconds: Double {
        Astronomy.shadowDiameterMicroarcseconds(massSolar: massSolar, distanceParsec: distanceParsec)
    }
    public var schwarzschildKM: Double { Astronomy.schwarzschildRadiusKM(massSolar: massSolar) }
    public var iscoKM: Double { Astronomy.iscoKM(massSolar: massSolar, spin: spin) }
    public var photonSphereKM: Double { 1.5 * schwarzschildKM }
    public var hawkingKelvin: Double { Astronomy.hawkingTemperatureKelvin(massSolar: massSolar) }
    public var eddingtonWatts: Double { Astronomy.eddingtonLuminosityWatts(massSolar: massSolar) }
}
