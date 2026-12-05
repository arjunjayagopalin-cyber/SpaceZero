import SwiftUI

/// A live ecliptic orrery. Planets are propagated from JPL's approximate Keplerian
/// elements; NEOs use osculating elements from JPL SBDB. Tap any body to inspect it.
public struct SpaceMapView: View {
    @EnvironmentObject private var store: SpaceZeroStore
    @State private var wide = false
    @State private var showNEOs = true
    @State private var hoveredID: String?

    public init() {}

    public var body: some View {
        VStack(spacing: 6) {
            TimelineView(.periodic(from: .now, by: 60)) { timeline in
                GeometryReader { geometry in
                    let scene = makeScene(size: geometry.size, date: timeline.date)
                    ZStack(alignment: .topLeading) {
                        Canvas { context, size in
                            draw(scene: scene, context: &context, size: size)
                        }

                        if let target = scene.targets.first(where: { $0.id == hoveredID }) {
                            hoverCard(target)
                                .padding(8)
                        }

                        VStack {
                            Spacer()
                            HStack {
                                Text("J2000 KEPLER · \(SpaceFormat.utcClock.string(from: timeline.date)) UTC")
                                    .font(BrandFont.mono(7.5))
                                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.65))
                                Spacer()
                                Text(wide ? "0–32 AU" : "0–1.8 AU")
                                    .font(BrandFont.mono(7.5))
                                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.65))
                            }
                            .padding(.horizontal, 2)
                        }
                    }
                    .contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let point):
                            hoveredID = nearestTarget(to: point, in: scene)?.id
                        case .ended:
                            hoveredID = nil
                        }
                    }
                    .gesture(SpatialTapGesture().onEnded { value in
                        if let target = nearestTarget(to: value.location, in: scene) {
                            store.select(target.item)
                        }
                    })
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Live orbital map. Planets and near-Earth objects at the current epoch. Tap a body to open its data.")
                }
            }
            .frame(height: 200)

            HStack(spacing: 6) {
                ChipButton("Inner system", icon: "circle.dotted", selected: !wide) { wide = false }
                ChipButton("Full system", icon: "circle.grid.cross", selected: wide) { wide = true }
                Spacer(minLength: 4)
                Button {
                    showNEOs.toggle()
                } label: {
                    HStack(spacing: 4) {
                        Circle().fill(Brand.neoOrange).frame(width: 4, height: 4)
                        Text("NEO tracks").font(BrandFont.body(9, weight: .medium))
                            .foregroundStyle(showNEOs ? Brand.onSurface : Brand.onSurfaceVariant.opacity(0.55))
                    }
                    .padding(.horizontal, 6)
                    .frame(height: 22)
                    .background(Capsule().fill(Brand.surfaceHigh.opacity(showNEOs ? 0.55 : 0.2)))
                }
                .buttonStyle(.plain)
                .help("Show near-Earth object orbits and positions")
            }
        }
    }

    // MARK: Scene

    private struct MapTarget: Identifiable {
        var id: String
        var name: String
        var detail: String
        var point: CGPoint
        var color: Color
        var radius: CGFloat
        var item: IntelItem
    }

    private struct OrbitPath {
        var color: Color
        var points: [CGPoint]
        var dashed: Bool
    }

    private struct MapScene {
        var center: CGPoint
        var radius: CGFloat
        var scale: CGFloat
        var orbits: [OrbitPath]
        var targets: [MapTarget]
        var ringRadii: [Double]
    }

    private func makeScene(size: CGSize, date: Date) -> MapScene {
        let maxAU = wide ? 32.0 : 1.8
        let mapRadius = max(min(size.width, size.height) / 2 - 20, 30)
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let scale = mapRadius / maxAU
        var orbits: [OrbitPath] = []
        var targets: [MapTarget] = []

        func point(xAU: Double, yAU: Double) -> CGPoint {
            CGPoint(x: center.x + CGFloat(xAU) * scale, y: center.y - CGFloat(yAU) * scale)
        }

        // Sun
        targets.append(MapTarget(
            id: "sun",
            name: "Sun",
            detail: "G2V · 5,772 K photosphere",
            point: center,
            color: Brand.solarGold,
            radius: 10,
            item: Catalog.sunItem()
        ))

        let positions = Astronomy.planetaryPositions(at: date)
        for position in positions {
            guard let info = Catalog.planet(named: position.name) else { continue }
            let semiMajor = info.elements.a
            if !wide && semiMajor > maxAU * 1.15 { continue }
            if wide && semiMajor > maxAU * 1.3 { continue }

            let bodyPoint = point(xAU: position.xAU, yAU: position.yAU)
            let path = Astronomy.orbitPath(for: info.elements, at: date, samples: 150).map { point(xAU: $0.x, yAU: $0.y) }
            orbits.append(OrbitPath(color: info.color, points: path, dashed: false))

            let showLabel = wide ? ["Earth", "Jupiter", "Saturn", "Neptune"].contains(info.name) : true
            let displayRadius: CGFloat
            switch info.name {
            case "Jupiter": displayRadius = 4.8
            case "Saturn": displayRadius = 4.4
            case "Earth": displayRadius = 4.2
            case "Neptune", "Uranus": displayRadius = 3.0
            default: displayRadius = 2.6
            }

            var item = Catalog.planetItem(position)
            if item == nil { continue }
            if !showLabel, var labelled = item { labelled.priority = 20; item = labelled }

            targets.append(MapTarget(
                id: "planet:\(info.name)",
                name: info.name,
                detail: String(format: "%.3f AU from Sun · %.0f km", position.distanceAU, info.diameterKM),
                point: bodyPoint,
                color: info.color,
                radius: displayRadius + 6,
                item: item!
            ))
            orbits[orbits.count - 1].color = info.color
        }

        if showNEOs {
            let now = Date()
            let approaches = store.closeApproaches
                .filter { $0.date >= now.addingTimeInterval(-3600) && $0.date < now.addingTimeInterval(60 * 86_400) }
                .prefix(10)
            for approach in approaches {
                guard let orbit = store.orbits[approach.designation] else { continue }
                let position = Astronomy.position(for: orbit, at: date)
                let heliocentric = sqrt(position.x * position.x + position.y * position.y)
                guard heliocentric < maxAU * 1.35 else { continue }
                let bodyPoint = point(xAU: position.x, yAU: position.y)
                let path = Astronomy.orbitPath(for: orbit, samples: 130).map { point(xAU: $0.x, yAU: $0.y) }
                orbits.append(OrbitPath(color: Brand.neoOrange, points: path, dashed: true))

                let item = store.items.first { $0.id == "neo:\(approach.id)" } ?? Analysis.approachItem(approach)
                targets.append(MapTarget(
                    id: "neo:\(approach.id)",
                    name: approach.displayName,
                    detail: "\(approach.distanceLabel) · \(SpaceFormat.relative(approach.date))",
                    point: bodyPoint,
                    color: Brand.neoOrange,
                    radius: 2.6 + 6,
                    item: item
                ))
            }
        }

        let rings: [Double] = wide ? [5, 10, 20, 30] : [0.5, 1.0, 1.5]
        return MapScene(center: center, radius: mapRadius, scale: scale, orbits: orbits, targets: targets, ringRadii: rings)
    }

    // MARK: Drawing

    private func draw(scene: MapScene, context: inout GraphicsContext, size: CGSize) {
        // subtle ecliptic field
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
            Gradient(colors: [Brand.primaryContainer.opacity(0.10), Brand.surfaceLowest.opacity(0.05), .clear]),
            center: scene.center,
            startRadius: 0,
            endRadius: scene.radius * 1.15
        ))

        for (index, ring) in scene.ringRadii.enumerated() {
            let radius = CGFloat(ring) * scene.scale
            guard radius > 8 else { continue }
            let rect = CGRect(x: scene.center.x - radius, y: scene.center.y - radius, width: radius * 2, height: radius * 2)
            context.stroke(Path(ellipseIn: rect), with: .color(Brand.outlineVariant.opacity(0.22)), style: StrokeStyle(lineWidth: 0.7, dash: [2, 5]))
            // One scale label at the outer ring keeps the inner system legible.
            if index == scene.ringRadii.count - 1 {
                let label = wide ? "\(Int(ring)) AU" : String(format: "%.1f AU", ring)
                context.draw(
                    Text(label).font(BrandFont.mono(7)).foregroundColor(Brand.onSurfaceVariant.opacity(0.5)),
                    at: CGPoint(x: scene.center.x + radius, y: scene.center.y - 5),
                    anchor: .leading
                )
            }
        }

        for orbit in scene.orbits where orbit.points.count > 1 {
            var path = Path()
            path.move(to: orbit.points[0])
            for point in orbit.points.dropFirst() { path.addLine(to: point) }
            context.stroke(
                path,
                with: .color(orbit.color.opacity(orbit.dashed ? 0.24 : 0.20)),
                style: StrokeStyle(lineWidth: orbit.dashed ? 0.8 : 0.9, dash: orbit.dashed ? [2, 4] : [])
            )
        }

        // Sun glow and core
        let sunRect = CGRect(x: scene.center.x - 22, y: scene.center.y - 22, width: 44, height: 44)
        context.fill(Path(ellipseIn: sunRect), with: .radialGradient(
            Gradient(colors: [Brand.solarGold.opacity(0.42), Brand.solarGold.opacity(0.0)]),
            center: scene.center,
            startRadius: 0,
            endRadius: 22
        ))
        context.fill(Path(ellipseIn: CGRect(x: scene.center.x - 3.6, y: scene.center.y - 3.6, width: 7.2, height: 7.2)), with: .color(Color(hex: 0xFFF1C9)))

        for target in scene.targets {
            if target.id == "sun" { continue }
            let isHovered = target.id == hoveredID
            let dotRadius = target.id.hasPrefix("neo:") ? 2.4 : max(target.radius - 6, 2.2)

            if isHovered {
                context.stroke(Path(ellipseIn: CGRect(x: target.point.x - target.radius - 2, y: target.point.y - target.radius - 2, width: (target.radius + 2) * 2, height: (target.radius + 2) * 2)), with: .color(target.color.opacity(0.8)), lineWidth: 1)
            }

            if target.id.hasPrefix("planet:Earth") {
                context.stroke(Path(ellipseIn: CGRect(x: target.point.x - 8, y: target.point.y - 8, width: 16, height: 16)), with: .color(target.color.opacity(0.35)), lineWidth: 1)
            }

            context.fill(Path(ellipseIn: CGRect(x: target.point.x - dotRadius, y: target.point.y - dotRadius, width: dotRadius * 2, height: dotRadius * 2)), with: .color(target.color))
            if !target.id.hasPrefix("neo:") {
                context.fill(Path(ellipseIn: CGRect(x: target.point.x - dotRadius * 0.45, y: target.point.y - dotRadius * 0.45, width: dotRadius * 0.9, height: dotRadius * 0.9)), with: .color(Color.white.opacity(0.55)))
            }

            let shouldLabel: Bool
            if wide {
                shouldLabel = ["Earth", "Jupiter", "Saturn", "Neptune"].contains(target.name) || isHovered
            } else {
                // Label only Earth and the hovered body; labelling every inner
                // planet overlaps Mercury, Venus and Earth at this scale.
                shouldLabel = target.name == "Earth" || isHovered
            }
            if shouldLabel {
                context.draw(
                    Text(target.name)
                        .font(BrandFont.mono(8))
                        .foregroundColor(target.id.hasPrefix("neo:") ? Brand.tertiary : Brand.onSurface.opacity(0.8)),
                    at: CGPoint(x: target.point.x + 6, y: target.point.y - 8),
                    anchor: .leading
                )
            }
        }
    }

    private func nearestTarget(to point: CGPoint, in scene: MapScene) -> MapTarget? {
        scene.targets
            .map { ($0, hypot($0.point.x - point.x, $0.point.y - point.y)) }
            .filter { $0.1 < 18 }
            .min { $0.1 < $1.1 }?
            .0
    }

    private func hoverCard(_ target: MapTarget) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(target.color)
                .frame(width: 7, height: 7)
            VStack(alignment: .leading, spacing: 1) {
                Text(target.name)
                    .font(BrandFont.body(10, weight: .semibold))
                    .foregroundStyle(Brand.onSurface)
                Text(target.detail)
                    .font(BrandFont.mono(8))
                    .foregroundStyle(Brand.onSurfaceVariant)
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(target.color.opacity(0.35), lineWidth: 0.8))
    }
}
