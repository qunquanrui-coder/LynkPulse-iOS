import SwiftUI

enum AppDestination: String, CaseIterable, Identifiable, Hashable {
    case dashboard
    case vehicleInfo
    case connect
    case profile
    case remote
    case lightShow
    case installer
    case dashcam
    case wallpaper
    case carMarket
    case carApps
    case lightStudio
    case tools

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: return "首页"
        case .vehicleInfo: return "车辆"
        case .connect: return "互联"
        case .profile: return "我的"
        case .remote: return "车外实况"
        case .lightShow: return "灯语控制"
        case .installer: return "车机安装"
        case .dashcam: return "行车记录仪"
        case .wallpaper: return "动态壁纸"
        case .carMarket: return "应用市场"
        case .carApps: return "应用管理"
        case .lightStudio: return "灯语创作"
        case .tools: return "工具与日志"
        }
    }

    var systemImage: String {
        switch self {
        case .dashboard: return "house"
        case .vehicleInfo: return "car"
        case .connect: return "arrow.left.arrow.right"
        case .profile: return "person.circle"
        case .remote: return "video"
        case .lightShow: return "bolt.fill"
        case .installer: return "arrow.down.square"
        case .dashcam: return "video.badge.waveform"
        case .wallpaper: return "photo.on.rectangle"
        case .carMarket: return "bag"
        case .carApps: return "square.grid.2x2"
        case .lightStudio: return "wand.and.stars"
        case .tools: return "wrench.and.screwdriver"
        }
    }

    var isPrimaryTab: Bool {
        switch self {
        case .dashboard, .vehicleInfo, .connect, .profile:
            return true
        default:
            return false
        }
    }
}

@main
struct LynkPulseApp: App {
    @StateObject private var store = AppSessionStore()
    // 0 = 跟随系统，1 = 黑夜（深色沉浸），2 = 白天（明亮清晰）
    @AppStorage("app_appearance_mode") private var appearanceMode: Int = 0

    init() {
        AuroraAppearance.apply()
    }

    private var preferredScheme: ColorScheme? {
        switch appearanceMode {
        case 1: return .dark
        case 2: return .light
        default: return nil
        }
    }

    var body: some Scene {
        WindowGroup {
            AdaptiveRootView(store: store)
                .tint(AuroraColor.brand)
                .preferredColorScheme(preferredScheme)
        }
    }
}

private struct AuroraSidebarRow: View {
    let destination: AppDestination
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 12) {
            AuroraIconBadge(
                systemImage: destination.systemImage,
                colors: AuroraFeature.feature(for: destination).badge,
                size: 28
            )

            Text(destination.title)
                .font(isSelected ? .body.weight(.semibold) : .body)
                .foregroundStyle(.primary)

            Spacer(minLength: 0)
        }
        .padding(.vertical, 2)
    }
}

private struct AdaptiveRootView: View {
    @ObservedObject var store: AppSessionStore
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.scenePhase) private var scenePhase

    @State private var selectedDestination: AppDestination? = .dashboard
    @State private var compactTab: AppDestination = .dashboard
    @State private var activeModalDestination: AppDestination?
    @State private var duoTrailingSafeInset: CGFloat = 0
    @State private var duoFullWindowWidth: CGFloat = 390
    @State private var duoFullWindowHeight: CGFloat = 780

    private var isDuoScreen: Bool {
        duoTrailingSafeInset >= 44
    }

    /// 仅标准 iPad 宽屏使用左侧分栏；iPhone Duo（无论外屏还是展开内屏）统一采用全宽画布 + 右侧悬浮胶囊导航轨
    private var useIPadSplitView: Bool {
        horizontalSizeClass == .regular && !isDuoScreen
    }

    private static let sidebarPrimary: [AppDestination] = [
        .dashboard, .vehicleInfo, .connect, .profile
    ]

    private static let sidebarUtilities: [AppDestination] = [
        .remote, .lightShow, .dashcam, .installer, .wallpaper, .lightStudio, .carMarket, .carApps, .tools
    ]

    var body: some View {
        Group {
            if useIPadSplitView {
                // 标准 iPad 宽屏自适应左侧分栏
                NavigationSplitView {
                    List(selection: $selectedDestination) {
                        Section("主空间") {
                            ForEach(Self.sidebarPrimary) { dest in
                                NavigationLink(value: dest) {
                                    AuroraSidebarRow(destination: dest, isSelected: selectedDestination == dest)
                                }
                                .listRowBackground(
                                    selectedDestination == dest
                                        ? AuroraColor.brandTint
                                        : Color.clear
                                )
                            }
                        }

                        Section("车控与工具") {
                            ForEach(Self.sidebarUtilities) { dest in
                                NavigationLink(value: dest) {
                                    AuroraSidebarRow(destination: dest, isSelected: selectedDestination == dest)
                                }
                                .listRowBackground(
                                    selectedDestination == dest
                                        ? AuroraColor.brandTint
                                        : Color.clear
                                )
                            }
                        }
                    }
                    .listStyle(.sidebar)
                    .tint(AuroraColor.brand)
                    .navigationTitle("领驭 900")
                    .navigationSplitViewColumnWidth(min: 200, ideal: 224, max: 256)
                } detail: {
                    destinationView(selectedDestination ?? .dashboard)
                }
            } else {
                // 标准 iPhone（底部 4 栏）与 iPhone Duo 外屏 / 展开内屏（全宽画布 + 右侧悬浮胶囊导航轨）
                let tabItems: [(destination: AppDestination, title: String, icon: String)] = [
                    (.dashboard, "首页", "house"),
                    (.vehicleInfo, "车辆", "car"),
                    (.connect, "互联", "arrow.left.arrow.right"),
                    (.profile, "我的", "person.circle")
                ]

                // 主内容区严格遵循系统安全区，绝不与全屏 ignoresSafeArea 兄弟节点混放，避免顶部被负向偏移裁切
                ZStack {
                    DashboardView(store: store) { dest in
                        navigateCompact(to: dest)
                    }
                    .opacity(compactTab == .dashboard ? 1 : 0)
                    .allowsHitTesting(compactTab == .dashboard)
                    .accessibilityHidden(compactTab != .dashboard)

                    NavigationStack {
                        VehicleInfoView(store: store, control: store.vehicleControl) { dest in
                            navigateCompact(to: dest)
                        }
                    }
                    .opacity(compactTab == .vehicleInfo ? 1 : 0)
                    .allowsHitTesting(compactTab == .vehicleInfo)
                    .accessibilityHidden(compactTab != .vehicleInfo)

                    ConnectHubView(store: store) { dest in
                        navigateCompact(to: dest)
                    }
                    .opacity(compactTab == .connect ? 1 : 0)
                    .allowsHitTesting(compactTab == .connect)
                    .accessibilityHidden(compactTab != .connect)

                    ProfileSettingsView(store: store) { dest in
                        navigateCompact(to: dest)
                    }
                    .opacity(compactTab == .profile ? 1 : 0)
                    .allowsHitTesting(compactTab == .profile)
                    .accessibilityHidden(compactTab != .profile)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .environment(\.isDuoCoverScreen, isDuoScreen)
                .safeAreaInset(edge: .bottom) {
                    if !isDuoScreen {
                        AuroraTabBar(selection: $compactTab, items: tabItems)
                    }
                }
                .overlay {
                    if isDuoScreen {
                        AuroraDuoSideRail(
                            selection: $compactTab,
                            items: tabItems,
                            quickTools: Self.sidebarUtilities,
                            onOpenTool: { dest in
                                navigateCompact(to: dest)
                            },
                            railWidth: duoTrailingSafeInset,
                            fullWidth: duoFullWindowWidth,
                            fullHeight: duoFullWindowHeight
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .ignoresSafeArea()
                        .transition(.opacity)
                    }
                }
                .sheet(item: $activeModalDestination) { dest in
                    modalSheetView(for: dest)
                }
            }
        }
        .background {
            GeometryReader { geo in
                Color.clear
                    .onAppear {
                        duoTrailingSafeInset = geo.safeAreaInsets.trailing
                        duoFullWindowWidth = geo.size.width + geo.safeAreaInsets.leading + geo.safeAreaInsets.trailing
                        duoFullWindowHeight = geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom
                    }
                    .onChange(of: geo.safeAreaInsets.trailing) { newTrailing in
                        duoTrailingSafeInset = newTrailing
                        duoFullWindowWidth = geo.size.width + geo.safeAreaInsets.leading + newTrailing
                        duoFullWindowHeight = geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom
                    }
                    .onChange(of: geo.size) { newSize in
                        duoFullWindowWidth = newSize.width + geo.safeAreaInsets.leading + geo.safeAreaInsets.trailing
                        duoFullWindowHeight = newSize.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom
                    }
            }
            .allowsHitTesting(false)
        }
        .onOpenURL { url in
            store.handleIncomingURL(url) { destination in
                navigate(to: destination)
            }
        }
        .onAppear {
            if let pending = AppIntentNavigationBridge.consumePendingTarget() {
                handleAppIntentRoute(pending)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .appIntentNavigate)) { note in
            if let pending = AppIntentNavigationBridge.consumePendingTarget() {
                handleAppIntentRoute(pending)
            } else if let raw = note.userInfo?["target"] as? String,
                      let target = AppIntentRouteTarget(rawValue: raw) {
                handleAppIntentRoute(target)
            }
        }
        .onChange(of: useIPadSplitView) { isSplit in
            if isSplit {
                if let modal = activeModalDestination {
                    activeModalDestination = nil
                    selectedDestination = modal
                } else {
                    selectedDestination = compactTab
                }
            } else if let dest = selectedDestination {
                if dest.isPrimaryTab {
                    compactTab = dest
                } else {
                    compactTab = .connect
                    activeModalDestination = dest
                }
            }
        }
        .onChange(of: scenePhase) { newPhase in
            switch newPhase {
            case .background:
                store.handleAppBackgrounded()
            case .active:
                store.handleAppBecameActive()
                if let pending = AppIntentNavigationBridge.consumePendingTarget() {
                    handleAppIntentRoute(pending)
                }
            default:
                break
            }
        }
    }

    private func handleAppIntentRoute(_ target: AppIntentRouteTarget) {
        switch target {
        case .vehicleInfo:
            navigate(to: .vehicleInfo)
        case .remoteView:
            store.remoteHubTab = 1
            navigate(to: .remote)
        case .lightStudio:
            navigate(to: .lightStudio)
        case .lightShow:
            store.remoteHubTab = 0
            navigate(to: .lightShow)
        }
    }

    private func navigate(to destination: AppDestination) {
        if useIPadSplitView {
            selectedDestination = destination
        } else {
            navigateCompact(to: destination)
        }
    }

    private func navigateCompact(to destination: AppDestination) {
        if destination.isPrimaryTab {
            activeModalDestination = nil
            compactTab = destination
        } else {
            activeModalDestination = destination
        }
    }

    @ViewBuilder
    private func modalSheetView(for dest: AppDestination) -> some View {
        switch dest {
        case .remote:
            NavigationStack {
                RemoteViewScreen(store: store, remote: store.remoteView)
                    .navigationTitle("车外实况")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("关闭") { activeModalDestination = nil }
                        }
                    }
            }
        case .lightShow:
            NavigationStack {
                LightShowView(store: store, control: store.vehicleControl)
                    .navigationTitle("灯语控制")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("关闭") { activeModalDestination = nil }
                        }
                    }
            }
        case .installer:
            ConnectionView(store: store, onDismiss: { activeModalDestination = nil })
        case .dashcam:
            DashcamView(store: store, onDismiss: { activeModalDestination = nil })
        case .wallpaper:
            NavigationStack {
                WallpaperView(store: store, control: store.vehicleControl) { nextDest in
                    navigateCompact(to: nextDest)
                }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("关闭") { activeModalDestination = nil }
                    }
                }
            }
        case .carMarket:
            NavigationStack {
                CarMarketView(store: store)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("关闭") { activeModalDestination = nil }
                        }
                    }
            }
        case .carApps:
            NavigationStack {
                CarAppsView(store: store)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("关闭") { activeModalDestination = nil }
                        }
                    }
            }
        case .lightStudio:
            NavigationStack {
                LightStudioView(store: store)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("关闭") { activeModalDestination = nil }
                        }
                    }
            }
        case .tools:
            ToolsView(store: store, onNavigate: { nextDest in
                navigateCompact(to: nextDest)
            }, onDismiss: { activeModalDestination = nil })
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    private func destinationView(_ destination: AppDestination) -> some View {
        switch destination {
        case .dashboard:
            DashboardView(store: store) { dest in
                navigate(to: dest)
            }
        case .vehicleInfo:
            NavigationStack {
                VehicleInfoView(store: store, control: store.vehicleControl) { dest in
                    navigate(to: dest)
                }
            }
        case .connect:
            ConnectHubView(store: store) { dest in
                navigate(to: dest)
            }
        case .profile:
            ProfileSettingsView(store: store) { dest in
                navigate(to: dest)
            }
        case .remote:
            NavigationStack {
                RemoteViewScreen(store: store, remote: store.remoteView)
                    .navigationTitle("车外实况")
            }
        case .lightShow:
            NavigationStack {
                LightShowView(store: store, control: store.vehicleControl)
                    .navigationTitle("灯语控制")
            }
        case .installer:
            ConnectionView(store: store)
        case .dashcam:
            DashcamView(store: store)
        case .wallpaper:
            NavigationStack {
                WallpaperView(store: store, control: store.vehicleControl) { dest in
                    navigate(to: dest)
                }
            }
        case .carMarket:
            NavigationStack {
                CarMarketView(store: store)
            }
        case .carApps:
            NavigationStack {
                CarAppsView(store: store)
            }
        case .lightStudio:
            NavigationStack {
                LightStudioView(store: store)
            }
        case .tools:
            ToolsView(store: store) { dest in
                navigate(to: dest)
            }
        }
    }
}
