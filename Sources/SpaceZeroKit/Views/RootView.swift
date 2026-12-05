import SwiftUI

public struct RootView: View {
    @EnvironmentObject private var store: SpaceZeroStore
    @Environment(\.openWindow) private var openWindow

    public init() {}

    public var body: some View {
        GeometryReader { proxy in
            // Keep the inline inspector only when the canvas can also fit the
            // fixed-width KPI and bento rows; below that it becomes a drawer.
            let compact = proxy.size.width < 1440

            ZStack {
                SpaceBackground()

                HStack(spacing: 0) {
                    SidebarView()

                    VStack(spacing: 0) {
                        ToolbarView()
                        content
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Brand.surfaceLowest.opacity(0.18))
                    }

                    if store.showInspector && !compact {
                        Hairline().frame(width: 1)
                        InspectorView()
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                    }
                }

                if store.showInspector && compact {
                    compactInspector
                }

                if store.isBootstrapping || !store.didBootstrap {
                    bootOverlay
                }

                if store.searchPresented {
                    Color.black.opacity(0.38)
                        .ignoresSafeArea()
                        .onTapGesture { store.searchPresented = false }
                        .transition(.opacity)

                    SearchPalette()
                        .padding(.top, 86)
                        .frame(maxHeight: .infinity, alignment: .top)
                        .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
                        .zIndex(30)
                }

                if let toast = store.toast {
                    toastView(toast)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, 22)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .zIndex(40)
                }
            }
            .onChange(of: compact) { _, isCompact in
                // The window crossing the breakpoint is a layout event, not a
                // preference change: hide transiently, then restore the saved
                // preference when there is room for the inline rail again.
                if isCompact {
                    store.hideInspectorForLayout()
                } else {
                    store.showInspector = store.settings.showInspector
                }
            }
        }
        .background(Brand.background)
        .frame(minWidth: Brand.minWindowWidth, minHeight: Brand.minWindowHeight)
        .preferredColorScheme(.dark)
        .background(WindowConfigurator())
        .ignoresSafeArea()
        .animation(store.motion, value: store.section)
        .animation(store.motion, value: store.showInspector)
        .animation(store.motion, value: store.searchPresented)
        .animation(store.motion, value: store.toast)
        .onAppear {
            WindowRouter.shared.openMain = { openWindow(id: "main") }
            store.beginMonitoring()
        }
    }

    private var compactInspector: some View {
        ZStack(alignment: .trailing) {
            Color.black.opacity(0.34)
                .ignoresSafeArea()
                .onTapGesture { store.setInspectorVisible(false) }

            HStack(spacing: 0) {
                Hairline().frame(width: 1)
                InspectorView()
            }
            .shadow(color: Color.black.opacity(0.5), radius: 24, x: -8, y: 0)
            .transition(.move(edge: .trailing))
        }
        .zIndex(12)
        .animation(store.motion, value: store.showInspector)
    }

    @ViewBuilder
    private var content: some View {
        Group {
            switch store.section {
            case .overview: OverviewView()
            case .liveFeed: LiveFeedView()
            case .alerts: AlertsView()
            case .blackHoles: BlackHolesView()
            case .threats: ThreatsView()
            case .missions: MissionsView()
            case .research: ResearchView()
            case .watchlist: WatchlistView()
            case .sources: SourcesView()
            case .archive: ArchiveSettingsView()
            }
        }
        .id(store.section)
        .transition(.opacity)
    }

    private var bootOverlay: some View {
        ZStack {
            Brand.surfaceLowest.opacity(0.88).ignoresSafeArea()
            VStack(spacing: 14) {
                LogoMark(size: 62)
                Text("SpaceZero")
                    .font(BrandFont.display(23, weight: .semibold))
                    .foregroundStyle(Brand.onSurface)
                HStack(spacing: 7) {
                    ProgressView().controlSize(.small).tint(Brand.primary)
                    Text(store.isSyncing ? "Establishing links to NASA, NOAA, JPL and arXiv…" : "Restoring local archive…")
                        .font(BrandFont.body(10.5))
                        .foregroundStyle(Brand.onSurfaceVariant)
                }
                Text("Free, keyless public science. Everything stays on this Mac.")
                    .font(BrandFont.mono(8))
                    .foregroundStyle(Brand.onSurfaceVariant.opacity(0.55))
            }
        }
        .transition(.opacity)
        .zIndex(20)
    }

    private func toastView(_ toast: Toast) -> some View {
        HStack(spacing: 8) {
            Image(systemName: toast.kind.icon)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(toast.kind.color)
            Text(toast.text)
                .font(BrandFont.body(10.5, weight: .medium))
                .foregroundStyle(Brand.onSurface)
                .lineLimit(2)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 9)
        .background {
            ZStack {
                VisualEffectView(material: .popover, blendingMode: .withinWindow)
                Brand.surface.opacity(0.86)
            }
        }
        .clipShape(Capsule(style: .continuous))
        .overlay(Capsule().strokeBorder(toast.kind.color.opacity(0.3), lineWidth: 0.8))
        .shadow(color: Color.black.opacity(0.4), radius: 14, y: 6)
    }
}
