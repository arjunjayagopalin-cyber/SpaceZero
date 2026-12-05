import SwiftUI

// MARK: - Surfaces

public struct GlassCard<Content: View>: View {
    public var padding: CGFloat
    public var radius: CGFloat
    public var content: Content

    public init(padding: CGFloat = 16, radius: CGFloat = Brand.Radius.lg, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.radius = radius
        self.content = content()
    }

    public var body: some View {
        content
            .padding(padding)
            .background {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .fill(Brand.surface.opacity(0.62))
                    }
            }
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.12), Brand.outlineVariant.opacity(0.32)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1
                    )
            }
            .shadow(color: Color.black.opacity(0.18), radius: 10, x: 0, y: 4)
    }
}

public struct Hairline: View {
    public init() {}
    public var body: some View {
        Rectangle()
            .fill(Brand.outlineVariant.opacity(0.4))
            .frame(height: 1)
    }
}

public struct SectionTitle: View {
    public var title: String
    public var subtitle: String?
    public var icon: String?

    public init(_ title: String, subtitle: String? = nil, icon: String? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Brand.primary)
            }
            Text(title)
                .font(BrandFont.display(16, weight: .semibold))
                .foregroundStyle(Brand.onSurface)
            if let subtitle {
                Text(subtitle)
                    .bodyStyle(11, color: Brand.onSurfaceVariant)
                    .lineLimit(1)
            }
        }
    }
}

// MARK: - Status language

public struct EpistemicBadge: View {
    public var epistemic: Epistemic
    public var compact: Bool

    public init(_ epistemic: Epistemic, compact: Bool = false) {
        self.epistemic = epistemic
        self.compact = compact
    }

    public var body: some View {
        HStack(spacing: 4) {
            Image(systemName: epistemic.icon)
                .font(.system(size: compact ? 8 : 9, weight: .bold))
            if !compact {
                Text(epistemic.label)
                    .font(BrandFont.body(9, weight: .semibold))
                    .tracking(0.3)
            }
        }
        .foregroundStyle(epistemic.color)
        .padding(.horizontal, compact ? 4 : 7)
        .padding(.vertical, compact ? 2 : 3)
        .background(
            Capsule(style: .continuous)
                .fill(epistemic.color.opacity(0.12))
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(epistemic.color.opacity(0.34), lineWidth: 0.8)
        )
        .accessibilityLabel("\(epistemic.label). \(epistemic.explanation)")
    }
}

public struct DomainTag: View {
    public var domain: Domain
    public var showsIcon: Bool

    public init(_ domain: Domain, showsIcon: Bool = true) {
        self.domain = domain
        self.showsIcon = showsIcon
    }

    public var body: some View {
        HStack(spacing: 4) {
            if showsIcon {
                Image(systemName: domain.icon).font(.system(size: 8, weight: .semibold))
            }
            Text(domain.label.uppercased())
                .font(BrandFont.body(8, weight: .semibold))
                .tracking(0.6)
        }
        .foregroundStyle(domain.color)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(Capsule().fill(domain.color.opacity(0.10)))
        .overlay(Capsule().strokeBorder(domain.color.opacity(0.24), lineWidth: 0.7))
    }
}

public struct TagPill: View {
    public var text: String
    public var color: Color

    public init(_ text: String, color: Color = Brand.onSurfaceVariant) {
        self.text = text
        self.color = color
    }

    public var body: some View {
        Text(text)
            .font(BrandFont.body(9, weight: .medium))
            .foregroundStyle(color)
            .lineLimit(1)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(color.opacity(0.09)))
            .overlay(Capsule().strokeBorder(color.opacity(0.18), lineWidth: 0.6))
    }
}

public struct StatusDot: View {
    public var color: Color
    public var size: CGFloat

    public init(color: Color = Brand.secondary, size: CGFloat = 6) {
        self.color = color
        self.size = size
    }

    public var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
            .shadow(color: color.opacity(0.6), radius: 3)
            .accessibilityHidden(true)
    }
}

public struct KeyCap: View {
    public var text: String

    public init(_ text: String) {
        self.text = text
    }

    public var body: some View {
        Text(text)
            .font(BrandFont.mono(9, weight: .regular))
            .foregroundStyle(Brand.onSurfaceVariant.opacity(0.85))
            .padding(.horizontal, 4)
            .padding(.vertical, 1)
            .background(RoundedRectangle(cornerRadius: 4).fill(Brand.surfaceHigh.opacity(0.8)))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Brand.outlineVariant.opacity(0.5), lineWidth: 0.7))
    }
}

// MARK: - Sparkline

public struct Sparkline: View {
    public var points: [ChartDatum]
    public var color: Color
    public var fill: Bool

    public init(points: [ChartDatum], color: Color = Brand.primary, fill: Bool = true) {
        self.points = points
        self.color = color
        self.fill = fill
    }

    public var body: some View {
        Canvas { context, size in
            guard points.count > 1 else { return }
            let values = points.map(\.value)
            guard let minValue = values.min(), let maxValue = values.max() else { return }
            let span = max(maxValue - minValue, 0.0001)
            func point(_ index: Int) -> CGPoint {
                let x = CGFloat(index) / CGFloat(points.count - 1) * size.width
                let normalized = (points[index].value - minValue) / span
                let y = size.height - CGFloat(normalized) * (size.height - 4) - 2
                return CGPoint(x: x, y: y)
            }
            var path = Path()
            path.move(to: point(0))
            for index in 1..<points.count { path.addLine(to: point(index)) }

            if fill {
                var area = path
                area.addLine(to: CGPoint(x: size.width, y: size.height))
                area.addLine(to: CGPoint(x: 0, y: size.height))
                area.closeSubpath()
                context.fill(area, with: .linearGradient(
                    Gradient(colors: [color.opacity(0.28), color.opacity(0.0)]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: 0, y: size.height)
                ))
            }
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
            context.fill(Path(ellipseIn: CGRect(x: point(points.count - 1).x - 1.6, y: point(points.count - 1).y - 1.6, width: 3.2, height: 3.2)), with: .color(color))
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Metric tile

public struct MetricTile: View {
    public var icon: String
    public var label: String
    public var value: String
    public var detail: String
    public var accent: Color
    public var epistemic: Epistemic?
    public var sparkline: [ChartDatum]
    public var mono: Bool

    public init(
        icon: String,
        label: String,
        value: String,
        detail: String,
        accent: Color = Brand.primary,
        epistemic: Epistemic? = nil,
        sparkline: [ChartDatum] = [],
        mono: Bool = false
    ) {
        self.icon = icon
        self.label = label
        self.value = value
        self.detail = detail
        self.accent = accent
        self.epistemic = epistemic
        self.sparkline = sparkline
        self.mono = mono
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(accent)
                Text(label)
                    .labelStyle(8.5, color: Brand.onSurfaceVariant)
                    .lineLimit(1)
                Spacer(minLength: 2)
                if let epistemic { EpistemicBadge(epistemic, compact: true) }
            }

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(value)
                    .font(mono ? BrandFont.mono(16, weight: .medium) : BrandFont.display(21, weight: .semibold))
                    .foregroundStyle(Brand.onSurface)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                Spacer(minLength: 2)
                if sparkline.count > 1 {
                    Sparkline(points: sparkline, color: accent)
                        .frame(width: 52, height: 20)
                }
            }

            Text(detail)
                .font(BrandFont.body(10, weight: .regular))
                .foregroundStyle(Brand.onSurfaceVariant)
                .lineLimit(1)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 94)
        .background {
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Brand.surface.opacity(0.58)))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(accent.opacity(0.22), lineWidth: 1)
        }
        .overlay(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 2)
                .fill(accent)
                .frame(width: 22, height: 1.5)
                .padding(.leading, 12)
                .padding(.top, 0)
                .opacity(0.8)
        }
    }
}

// MARK: - Buttons

public struct PrimaryActionButton: View {
    public var title: String
    public var icon: String?
    public var action: () -> Void
    @State private var hovered = false

    public init(_ title: String, icon: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon { Image(systemName: icon).font(.system(size: 10, weight: .semibold)) }
                Text(title).font(BrandFont.body(11, weight: .semibold))
            }
            .foregroundStyle(Brand.onPrimaryContainer)
            .padding(.horizontal, 12)
            .frame(height: 30)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(hovered ? Brand.primary : Brand.primaryContainer)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Color.white.opacity(hovered ? 0.22 : 0.10), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .animation(Brand.Motion.state, value: hovered)
    }
}

public struct SecondaryActionButton: View {
    public var title: String
    public var icon: String?
    public var action: () -> Void
    @State private var hovered = false

    public init(_ title: String, icon: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon { Image(systemName: icon).font(.system(size: 10, weight: .semibold)) }
                Text(title).font(BrandFont.body(11, weight: .medium))
            }
            .foregroundStyle(Brand.onSurface)
            .padding(.horizontal, 11)
            .frame(height: 30)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(hovered ? Brand.surfaceHighest.opacity(0.9) : Brand.surfaceHigh.opacity(0.55))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Brand.outlineVariant.opacity(hovered ? 0.75 : 0.5), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .animation(Brand.Motion.state, value: hovered)
    }
}

public struct IconControl: View {
    public var icon: String
    public var help: String
    public var active: Bool
    public var action: () -> Void
    @State private var hovered = false

    public init(icon: String, help: String, active: Bool = false, action: @escaping () -> Void) {
        self.icon = icon
        self.help = help
        self.active = active
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(active ? Brand.primary : Brand.onSurfaceVariant)
                .frame(width: 30, height: 30)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(active ? Brand.primaryContainer.opacity(0.18) : (hovered ? Brand.surfaceHigh.opacity(0.9) : Brand.surface.opacity(0.45)))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(active ? Brand.primary.opacity(0.4) : Brand.outlineVariant.opacity(0.45), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .animation(Brand.Motion.state, value: hovered)
        .help(help)
        .accessibilityLabel(help)
    }
}

public struct ChipButton: View {
    public var title: String
    public var icon: String?
    public var selected: Bool
    public var accent: Color
    public var action: () -> Void

    public init(_ title: String, icon: String? = nil, selected: Bool, accent: Color = Brand.primary, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.selected = selected
        self.accent = accent
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon { Image(systemName: icon).font(.system(size: 9, weight: .semibold)) }
                Text(title).font(BrandFont.body(10, weight: .medium))
            }
            .foregroundStyle(selected ? accent : Brand.onSurfaceVariant)
            .padding(.horizontal, 9)
            .frame(height: 24)
            .background(Capsule().fill(selected ? accent.opacity(0.16) : Brand.surfaceHigh.opacity(0.4)))
            .overlay(Capsule().strokeBorder(selected ? accent.opacity(0.45) : Brand.outlineVariant.opacity(0.4), lineWidth: 0.8))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Search

public struct InlineSearchField: View {
    @Binding public var text: String
    public var placeholder: String
    public var width: CGFloat?

    public init(text: Binding<String>, placeholder: String = "Search…", width: CGFloat? = nil) {
        self._text = text
        self.placeholder = placeholder
        self.width = width
    }

    public var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Brand.onSurfaceVariant)
            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .font(BrandFont.body(11))
                .foregroundStyle(Brand.onSurface)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(Brand.onSurfaceVariant)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 9)
        .frame(width: width, height: 28)
        .background(RoundedRectangle(cornerRadius: 8).fill(Brand.surface.opacity(0.55)))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Brand.outlineVariant.opacity(0.45), lineWidth: 0.8))
    }
}

// MARK: - Images and brand

public struct RemoteImage: View {
    public var url: String?
    public var contentMode: ContentMode
    public var placeholderIcon: String
    public var transparentPlaceholder: Bool

    public init(url: String?, contentMode: ContentMode = .fill, placeholderIcon: String = "sparkles", transparentPlaceholder: Bool = false) {
        self.url = url
        self.contentMode = contentMode
        self.placeholderIcon = placeholderIcon
        self.transparentPlaceholder = transparentPlaceholder
    }

    public var body: some View {
        Group {
            if let url, let parsed = URL(string: url) {
                AsyncImage(url: parsed, transaction: Transaction(animation: .easeOut(duration: 0.2))) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().interpolation(.high).aspectRatio(contentMode: contentMode)
                    case .failure:
                        placeholder
                    default:
                        placeholder.overlay(ProgressView().controlSize(.small).tint(Brand.primary))
                    }
                }
            } else {
                placeholder
            }
        }
        .clipped()
    }

    private var placeholder: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            ZStack {
                if !transparentPlaceholder {
                    LinearGradient(colors: [Brand.surfaceHigh, Brand.surfaceLow], startPoint: .topLeading, endPoint: .bottomTrailing)
                }
                Circle()
                    .strokeBorder(Brand.primary.opacity(0.13), lineWidth: 0.8)
                    .frame(width: side * 0.66, height: side * 0.66)
                Circle()
                    .strokeBorder(Brand.primary.opacity(0.08), lineWidth: 0.6)
                    .frame(width: side * 0.44, height: side * 0.44)
                Image(systemName: placeholderIcon)
                    .font(.system(size: max(8, min(26, side * 0.26)), weight: .thin))
                    .foregroundStyle(Brand.primary.opacity(0.5))
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
    }
}

public struct LogoMark: View {
    public var size: CGFloat

    public init(size: CGFloat = 30) {
        self.size = size
    }

    public var body: some View {
        Group {
            if let image = BrandAssets.logo {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fill)
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
            } else {
                RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                    .fill(LinearGradient(colors: [Brand.primaryContainer, Brand.mint], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: size, height: size)
                    .overlay(Text("S").font(BrandFont.display(size * 0.5, weight: .bold)).foregroundStyle(Brand.onPrimary))
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.8)
        )
        .shadow(color: Brand.primaryContainer.opacity(0.35), radius: 8, y: 2)
        .accessibilityLabel("SpaceZero")
    }
}

// MARK: - Empty and loading states

public struct EmptyPanel: View {
    public var icon: String
    public var title: String
    public var message: String
    public var actionTitle: String?
    public var action: (() -> Void)?

    public init(icon: String, title: String, message: String, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.icon = icon
        self.title = title
        self.message = message
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 26, weight: .thin))
                .foregroundStyle(Brand.primary.opacity(0.75))
                .padding(10)
                .background(Circle().fill(Brand.primaryContainer.opacity(0.10)))
            Text(title)
                .font(BrandFont.display(15, weight: .semibold))
                .foregroundStyle(Brand.onSurface)
            Text(message)
                .font(BrandFont.body(11))
                .foregroundStyle(Brand.onSurfaceVariant)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 330)
            if let actionTitle, let action {
                SecondaryActionButton(actionTitle, icon: "arrow.clockwise", action: action)
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(28)
    }
}

public struct LoadingPanel: View {
    public var message: String

    public init(_ message: String = "Contacting scientific sources…") {
        self.message = message
    }

    public var body: some View {
        VStack(spacing: 10) {
            ProgressView().controlSize(.small).tint(Brand.primary)
            Text(message)
                .font(BrandFont.body(11))
                .foregroundStyle(Brand.onSurfaceVariant)
        }
        .frame(maxWidth: .infinity)
        .padding(26)
    }
}

// MARK: - Toast

public struct ToastView: View {
    public var toast: Toast

    public var body: some View {
        HStack(spacing: 8) {
            Image(systemName: toast.kind.icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(toast.kind.color)
            Text(toast.text)
                .font(BrandFont.body(11, weight: .medium))
                .foregroundStyle(Brand.onSurface)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(toast.kind.color.opacity(0.38), lineWidth: 1))
        .shadow(color: .black.opacity(0.35), radius: 16, y: 6)
    }
}

// MARK: - Hover

public struct HoverBorder: ViewModifier {
    public var radius: CGFloat
    public var color: Color
    @State private var hovered = false

    public init(radius: CGFloat = Brand.Radius.md, color: Color = Brand.primary) {
        self.radius = radius
        self.color = color
    }

    public func body(content: Content) -> some View {
        content
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(hovered ? color.opacity(0.45) : Color.clear, lineWidth: 1)
            )
            .onHover { hovered = $0 }
            .animation(Brand.Motion.state, value: hovered)
    }
}

public extension View {
    func hoverBorder(radius: CGFloat = Brand.Radius.md, color: Color = Brand.primary) -> some View {
        modifier(HoverBorder(radius: radius, color: color))
    }
}

// MARK: - Rows

public struct InfoRow: View {
    public var label: String
    public var value: String
    public var valueColor: Color
    public var mono: Bool

    public init(label: String, value: String, valueColor: Color = Brand.onSurface, mono: Bool = true) {
        self.label = label
        self.value = value
        self.valueColor = valueColor
        self.mono = mono
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .font(BrandFont.body(10))
                .foregroundStyle(Brand.onSurfaceVariant)
            Spacer(minLength: 8)
            Text(value)
                .font(mono ? BrandFont.mono(10, weight: .regular) : BrandFont.body(10, weight: .medium))
                .foregroundStyle(valueColor)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }
}

public struct MetricChips: View {
    public var metrics: [Metric]
    public var limit: Int

    public init(_ metrics: [Metric], limit: Int = 3) {
        self.metrics = metrics
        self.limit = limit
    }

    public var body: some View {
        HStack(spacing: 5) {
            ForEach(metrics.prefix(limit)) { metric in
                HStack(spacing: 3) {
                    Text(metric.label.uppercased())
                        .font(BrandFont.body(8, weight: .semibold))
                        .tracking(0.4)
                        .foregroundStyle(Brand.onSurfaceVariant)
                    Text(metric.value)
                        .font(BrandFont.mono(9, weight: .regular))
                        .foregroundStyle(Brand.onSurface)
                        .lineLimit(1)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(RoundedRectangle(cornerRadius: 4).fill(Brand.surfaceHigh.opacity(0.55)))
            }
        }
    }
}

public struct TrendChip: View {
    public var text: String
    public var positive: Bool

    public init(_ text: String, positive: Bool = true) {
        self.text = text
        self.positive = positive
    }

    public var body: some View {
        HStack(spacing: 3) {
            Image(systemName: positive ? "arrow.up.right" : "arrow.down.right")
                .font(.system(size: 7, weight: .bold))
            Text(text).font(BrandFont.body(9, weight: .semibold))
        }
        .foregroundStyle(positive ? Brand.secondary : Brand.tertiary)
        .padding(.horizontal, 5)
        .padding(.vertical, 2)
        .background(Capsule().fill((positive ? Brand.secondary : Brand.tertiary).opacity(0.1)))
    }
}
