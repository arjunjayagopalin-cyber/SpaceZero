import SwiftUI

public enum ChartScale: Equatable {
    case linear(min: Double, max: Double)
    case log(min: Double, max: Double)
}

public struct ChartLegend: View {
    public var series: [ChartSeries]
    public var dimNonConfirmed: Bool

    public init(series: [ChartSeries], dimNonConfirmed: Bool = false) {
        self.series = series
        self.dimNonConfirmed = dimNonConfirmed
    }

    public var body: some View {
        HStack(spacing: 12) {
            ForEach(series) { item in
                HStack(spacing: 5) {
                    Capsule()
                        .fill(item.color)
                        .frame(width: item.style == .dotted ? 5 : 12, height: item.style == .dotted ? 5 : 2)
                        .clipShape(Capsule())
                    Text(item.name)
                        .font(BrandFont.body(9, weight: .medium))
                        .foregroundStyle(Brand.onSurfaceVariant)
                }
                .opacity(dimNonConfirmed && item.id != "confirmed" ? 0.35 : 1)
            }
        }
    }
}

/// A restrained, instrument-grade line chart with hover crosshair and readout.
public struct TelemetryChart: View {
    public var series: [ChartSeries]
    public var scale: ChartScale?
    public var height: CGFloat
    public var valueFormatter: (Double) -> String
    public var dimNonConfirmed: Bool

    @State private var hoveredDate: Date?

    public init(
        series: [ChartSeries],
        scale: ChartScale? = nil,
        height: CGFloat = 190,
        dimNonConfirmed: Bool = false,
        valueFormatter: @escaping (Double) -> String = { SpaceFormat.decimal($0, 1) }
    ) {
        self.series = series
        self.scale = scale
        self.height = height
        self.dimNonConfirmed = dimNonConfirmed
        self.valueFormatter = valueFormatter
    }

    private var allPoints: [ChartDatum] {
        series.flatMap(\.points).sorted { $0.date < $1.date }
    }

    private var dates: [Date] {
        Array(Set(allPoints.map(\.date))).sorted()
    }

    private var resolvedScale: ChartScale {
        if let scale { return scale }
        let values = allPoints.map(\.value)
        let maximum = values.max() ?? 1
        return .linear(min: 0, max: max(maximum * 1.15, 1))
    }

    public var body: some View {
        VStack(spacing: 6) {
            if allPoints.isEmpty {
                ZStack {
                    RoundedRectangle(cornerRadius: 8).strokeBorder(Brand.outlineVariant.opacity(0.25), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                    Text("Awaiting source data")
                        .font(BrandFont.body(10))
                        .foregroundStyle(Brand.onSurfaceVariant.opacity(0.7))
                }
                .frame(height: height)
            } else {
                GeometryReader { geometry in
                    let plot = CGRect(x: 42, y: 8, width: max(geometry.size.width - 54, 20), height: max(geometry.size.height - 34, 20))
                    ZStack(alignment: .topLeading) {
                        Canvas { context, size in
                            draw(context: &context, size: size, plot: plot)
                        }
                        Color.clear
                            .contentShape(Rectangle())
                            .onContinuousHover { phase in
                                switch phase {
                                case .active(let point):
                                    if point.x >= plot.minX - 4 && point.x <= plot.maxX + 4 {
                                        hoveredDate = nearestDate(toX: point.x, plot: plot)
                                    } else {
                                        hoveredDate = nil
                                    }
                                case .ended:
                                    hoveredDate = nil
                                }
                            }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(accessibilitySummary)
                }
                .frame(height: height)

                readout
            }
        }
    }

    // MARK: Drawing

    private func draw(context: inout GraphicsContext, size: CGSize, plot: CGRect) {
        let gridColor = Brand.outlineVariant.opacity(0.28)
        let labelColor = Brand.onSurfaceVariant.opacity(0.7)

        // Horizontal grid and y labels
        for step in 0...4 {
            let fraction = Double(step) / 4
            let y = plot.maxY - CGFloat(fraction) * plot.height
            var line = Path()
            line.move(to: CGPoint(x: plot.minX, y: y))
            line.addLine(to: CGPoint(x: plot.maxX, y: y))
            context.stroke(line, with: .color(gridColor), style: StrokeStyle(lineWidth: 0.7, dash: [2, 4]))
            let value = valueForFraction(fraction)
            let text = Text(valueFormatter(value))
                .font(BrandFont.mono(8))
                .foregroundColor(labelColor)
            context.draw(text, at: CGPoint(x: plot.minX - 6, y: y), anchor: .trailing)
        }

        // X labels
        let tickCount = 4
        for step in 0...tickCount {
            let fraction = Double(step) / Double(tickCount)
            guard let date = dateForFraction(fraction) else { continue }
            let x = plot.minX + CGFloat(fraction) * plot.width
            let label = Text(xAxisLabel(date))
                .font(BrandFont.mono(8))
                .foregroundColor(labelColor)
            context.draw(label, at: CGPoint(x: x, y: plot.maxY + 14), anchor: .center)
        }

        // Series
        var clipped = context
        clipped.clip(to: Path(plot))

        for item in series {
            let points = item.points.sorted { $0.date < $1.date }
            guard points.count > 0 else { continue }
            let alpha = dimNonConfirmed && item.id != "confirmed" ? 0.28 : 1.0
            var path = Path()
            var first = true
            for datum in points {
                let point = CGPoint(x: xPosition(datum.date, plot: plot), y: yPosition(datum.value, plot: plot))
                if first { path.move(to: point); first = false } else { path.addLine(to: point) }
            }

            if item.style == .filled, points.count > 1 {
                var area = path
                area.addLine(to: CGPoint(x: xPosition(points.last!.date, plot: plot), y: plot.maxY))
                area.addLine(to: CGPoint(x: xPosition(points.first!.date, plot: plot), y: plot.maxY))
                area.closeSubpath()
                clipped.fill(area, with: .linearGradient(
                    Gradient(colors: [item.color.opacity(0.22 * alpha), item.color.opacity(0.0)]),
                    startPoint: CGPoint(x: 0, y: plot.minY),
                    endPoint: CGPoint(x: 0, y: plot.maxY)
                ))
            }

            let dash: [CGFloat]
            switch item.style {
            case .dashed: dash = [5, 4]
            case .dotted: dash = [1.5, 4]
            default: dash = []
            }
            clipped.stroke(path, with: .color(item.color.opacity(alpha)), style: StrokeStyle(lineWidth: item.id == "confirmed" ? 2 : 1.5, lineCap: .round, lineJoin: .round, dash: dash))

            if item.style == .dotted {
                for datum in points {
                    let point = CGPoint(x: xPosition(datum.date, plot: plot), y: yPosition(datum.value, plot: plot))
                    clipped.fill(Path(ellipseIn: CGRect(x: point.x - 2.4, y: point.y - 2.4, width: 4.8, height: 4.8)), with: .color(item.color.opacity(alpha)))
                }
            }
        }

        // Hover crosshair
        if let date = hoveredDate {
            let x = xPosition(date, plot: plot)
            var line = Path()
            line.move(to: CGPoint(x: x, y: plot.minY))
            line.addLine(to: CGPoint(x: x, y: plot.maxY))
            clipped.stroke(line, with: .color(Brand.primary.opacity(0.55)), style: StrokeStyle(lineWidth: 0.8, dash: [3, 3]))
            for item in series {
                guard let datum = nearestDatum(to: date, in: item.points) else { continue }
                let point = CGPoint(x: xPosition(datum.date, plot: plot), y: yPosition(datum.value, plot: plot))
                clipped.fill(Path(ellipseIn: CGRect(x: point.x - 3.2, y: point.y - 3.2, width: 6.4, height: 6.4)), with: .color(Brand.surfaceLowest))
                clipped.stroke(Path(ellipseIn: CGRect(x: point.x - 3.2, y: point.y - 3.2, width: 6.4, height: 6.4)), with: .color(item.color), style: StrokeStyle(lineWidth: 1.5))
            }
        }
    }

    private var readout: some View {
        let activeDate = hoveredDate ?? dates.last

        return HStack(spacing: 12) {
            Text(activeDate.map { SpaceFormat.utcTimestamp.string(from: $0) + " UTC" } ?? "No sample")
                .font(BrandFont.mono(8.5))
                .foregroundStyle(Brand.onSurfaceVariant)
            ForEach(series) { item in
                if let date = activeDate, let datum = nearestDatum(to: date, in: item.points) {
                    HStack(spacing: 4) {
                        Circle().fill(item.color).frame(width: 4, height: 4)
                        Text(valueFormatter(datum.value))
                            .font(BrandFont.mono(9, weight: .medium))
                            .foregroundStyle(Brand.onSurface)
                    }
                }
            }
            Spacer(minLength: 0)
            if self.hoveredDate != nil {
                Text("HOVER")
                    .font(BrandFont.body(7.5, weight: .semibold))
                    .tracking(0.6)
                    .foregroundStyle(Brand.primary.opacity(0.8))
            } else {
                Text("LATEST")
                    .font(BrandFont.body(7.5, weight: .semibold))
                    .tracking(0.6)
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.6))
            }
        }
        .frame(height: 14)
    }

    private var accessibilitySummary: String {
        let parts = series.map { "\($0.name): \($0.points.count) points" }
        return "Chart. " + parts.joined(separator: ", ")
    }

    // MARK: Geometry helpers

    private func yFraction(_ value: Double) -> Double {
        switch resolvedScale {
        case .linear(let minValue, let maxValue):
            let span = max(maxValue - minValue, 0.0001)
            return min(max((value - minValue) / span, 0), 1)
        case .log(let minValue, let maxValue):
            let low = log10(max(minValue, 1e-12))
            let high = log10(max(maxValue, minValue * 10))
            let v = log10(max(value, 1e-12))
            return min(max((v - low) / max(high - low, 0.0001), 0), 1)
        }
    }

    private func yPosition(_ value: Double, plot: CGRect) -> CGFloat {
        plot.maxY - CGFloat(yFraction(value)) * plot.height
    }

    private func valueForFraction(_ fraction: Double) -> Double {
        switch resolvedScale {
        case .linear(let minValue, let maxValue):
            return minValue + (maxValue - minValue) * fraction
        case .log(let minValue, let maxValue):
            let low = log10(max(minValue, 1e-12))
            let high = log10(max(maxValue, minValue * 10))
            return pow(10, low + (high - low) * fraction)
        }
    }

    private func xPosition(_ date: Date, plot: CGRect) -> CGFloat {
        guard let first = dates.first, let last = dates.last, last > first else { return plot.midX }
        let fraction = date.timeIntervalSince(first) / last.timeIntervalSince(first)
        return plot.minX + CGFloat(fraction) * plot.width
    }

    private func dateForFraction(_ fraction: Double) -> Date? {
        guard let first = dates.first, let last = dates.last else { return nil }
        return first.addingTimeInterval(last.timeIntervalSince(first) * fraction)
    }

    private func nearestDate(toX x: CGFloat, plot: CGRect) -> Date? {
        guard plot.width > 0, let first = dates.first, let last = dates.last else { return nil }
        let fraction = min(max((x - plot.minX) / plot.width, 0), 1)
        let target = first.addingTimeInterval(last.timeIntervalSince(first) * Double(fraction))
        return dates.min { abs($0.timeIntervalSince(target)) < abs($1.timeIntervalSince(target)) }
    }

    private func nearestDatum(to date: Date, in points: [ChartDatum]) -> ChartDatum? {
        points.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
    }

    private func xAxisLabel(_ date: Date) -> String {
        let span = (dates.last ?? date).timeIntervalSince(dates.first ?? date)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = span < 36 * 3600 ? "HH:mm" : "MMM d"
        return formatter.string(from: date)
    }
}

// MARK: - Mini bar chart

public struct MiniBars: View {
    public var points: [ChartDatum]
    public var color: Color

    public init(points: [ChartDatum], color: Color = Brand.primary) {
        self.points = points
        self.color = color
    }

    public var body: some View {
        Canvas { context, size in
            guard !points.isEmpty else { return }
            let maximum = max(points.map(\.value).max() ?? 1, 1)
            let slot = size.width / CGFloat(points.count)
            for (index, point) in points.enumerated() {
                let height = max(CGFloat(point.value / maximum) * (size.height - 2), 1.5)
                let rect = CGRect(x: CGFloat(index) * slot + slot * 0.18, y: size.height - height, width: max(slot * 0.64, 1.5), height: height)
                context.fill(Path(roundedRect: rect, cornerRadius: 1.2), with: .color(color.opacity(0.35 + 0.5 * (point.value / maximum))))
            }
        }
        .accessibilityHidden(true)
    }
}
