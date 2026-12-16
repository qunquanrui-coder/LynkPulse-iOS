import SwiftUI
import UIKit

struct DashboardView: View {
    @ObservedObject var store: AppSessionStore
    @ObservedObject private var control: VehicleControlClient
    let onNavigate: (AppDestination) -> Void

    @AppStorage("car_line_art_color") private var lineArtColorRaw: String = CarLineArtColor.classicOrange.rawValue
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isDuoCoverScreen) private var isDuoScreen
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var showScanner = false

    init(store: AppSessionStore, onNavigate: @escaping (AppDestination) -> Void) {
        self.store = store
        self._control = ObservedObject(wrappedValue: store.vehicleControl)
        self.onNavigate = onNavigate
    }

    private var lineArtColor: CarLineArtColor {
        CarLineArtColor.load(raw: lineArtColorRaw)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AuroraMetrics.pageSpacingCompact) {
                    topBrandHeader
                    vehicleHeroCard
                    quickControlSection
                    moreCapabilitiesSection
                }
                .auroraPageContainer(topPadding: 14, bottomPadding: 20)
            }
            .background(AuroraBackdrop())
            .toolbar(.hidden, for: .navigationBar)
            .refreshable {
                AuroraHaptics.tap()
                if store.boundVehicle != nil {
                    store.syncBoundVehicleStatus()
                    if control.phase.isReady {
                        control.requestVehicleInfoStatus()
                    } else {
                        store.connectVehicleControl()
                    }
                }
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
            .onAppear {
                if let vehicle = store.boundVehicle {
                    control.loadCachedTelemetry(for: vehicle.bindingId)
                }
            }
            .sheet(isPresented: $showScanner) {
                QRScannerSheet { code in
                    store.handleUniversalQRCode(code, onNavigate: onNavigate)
                }
            }
        }
        .auroraAccent(AuroraColor.brand)
    }

    // MARK: - Top Brand Header

    private var topBrandHeader: some View {
        HStack(alignment: .center, spacing: 12) {
            AuroraPageHeading(title: "领驭 900", subtitle: "车辆空间")

            Spacer(minLength: 0)

            AuroraCircleIconButton(
                symbol: .scan,
                accessibilityLabel: "扫一扫",
                iconSize: 17
            ) {
                showScanner = true
            }
        }
    }

    // MARK: - Vehicle Hero Card

    private var vehicleHeroCard: some View {
        DashboardVehicleSpaceCard(
            store: store,
            control: control,
            lineArtColor: lineArtColor,
            onOpenVehicle: {
                AuroraHaptics.tap()
                onNavigate(.vehicleInfo)
            },
            onScanBind: {
                AuroraHaptics.tap()
                showScanner = true
            }
        )
    }

    // MARK: - Quick Controls (2 Large Cards)

    private var quickControlSection: some View {
        let installedRaw = store.carMaintenanceStatus?.lightboxVersionName ?? store.boundVehicle?.lightboxVersion
        let latestRaw = store.otaMetadata[.lightboxMax]?.versionName ?? store.boundVehicle?.lightboxLatestVersion
        let installedTag = CarVersionComparator.displayTag(installedRaw)
        let latestTag = CarVersionComparator.displayTag(latestRaw)
        let hasCarUpdate = CarVersionComparator.isUpdateAvailable(
            installed: installedRaw,
            installedCode: store.carMaintenanceStatus?.lightboxVersionCode,
            latest: latestRaw,
            latestCode: store.otaMetadata[.lightboxMax]?.versionCode ?? store.boundVehicle?.lightboxLatestVersionCode,
            cloudUpdateHint: store.boundVehicle?.lightboxUpdateAvailable == true
        )
        let carSubtitle: String = {
            if hasCarUpdate, let latest = latestTag {
                return installedTag.map { "\($0) → 可升级 \(latest)" } ?? "发现新版 \(latest)"
            }
            if let latest = latestTag {
                return "车机最新 \(latest)"
            }
            return "安装或更新车机端"
        }()
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return VStack(alignment: .leading, spacing: AuroraMetrics.headerToCard) {
            AuroraSectionHeader(
                title: "快捷控制",
                trailing: store.boundVehicle != nil ? "车辆在线时可用" : "绑定后启用"
            )
            .padding(.horizontal, 2)

            layout {
                quickControlCard(
                    title: "远程查看",
                    subtitle: store.boundVehicle != nil ? "按需建立加密连接" : "绑定车辆后可用",
                    subtitleAccent: false,
                    symbol: .remote,
                    highlighted: store.boundVehicle != nil
                ) {
                    onNavigate(.remote)
                }

                quickControlCard(
                    title: "车机软件",
                    subtitle: carSubtitle,
                    subtitleAccent: hasCarUpdate || latestCarVersion != nil,
                    symbol: hasCarUpdate ? .carUpdate : .installer,
                    highlighted: hasCarUpdate
                ) {
                    onNavigate(.installer)
                }
            }
        }
    }

    private func quickControlCard(
        title: String,
        subtitle: String,
        subtitleAccent: Bool = false,
        symbol: AuroraSymbol,
        highlighted: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            AuroraHaptics.tap()
            action()
        } label: {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top) {
                    AuroraGlyphTile(symbol, size: .s44, tint: AuroraColor.brand)
                    Spacer(minLength: 0)
                    AuroraCornerBadge()
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.caption.weight(subtitleAccent ? .medium : .regular))
                        .foregroundStyle(subtitleAccent ? AuroraColor.brand : Color.secondary)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG, accent: highlighted)
            .contentShape(Rectangle())
        }
        .buttonStyle(AuroraPressStyle())
    }

    // MARK: - More Capabilities (Symmetrical 2x2 Grid, No Duplicates)

    private var moreCapabilitiesSection: some View {
        let isWideUnfolded = isDuoScreen && horizontalSizeClass == .regular
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: 12),
            count: dynamicTypeSize.isAccessibilitySize ? 1 : (isWideUnfolded ? 4 : 2)
        )

        return VStack(alignment: .leading, spacing: AuroraMetrics.headerToCard) {
            AuroraSectionHeader(title: "更多能力")
                .padding(.horizontal, 2)

            LazyVGrid(columns: columns, spacing: 12) {
                capabilityCard(
                    title: "灯语控制",
                    subtitle: "10 项场景配置与播放",
                    symbol: .lights,
                    badgeText: control.lightScenes.configuredCount > 0 ? "\(control.lightScenes.configuredCount)/10" : nil
                ) {
                    onNavigate(.lightShow)
                }

                capabilityCard(
                    title: "行车记录仪",
                    subtitle: "局域网扫码高速导出",
                    symbol: .dashcam
                ) {
                    onNavigate(.dashcam)
                }

                capabilityCard(
                    title: "壁纸与屏保",
                    subtitle: "中控动态壁纸 · 后排时钟屏保",
                    symbol: .wallpaper
                ) {
                    onNavigate(.wallpaper)
                }

                capabilityCard(
                    title: "灯语创作",
                    subtitle: "点阵精编 · 油价模板 · 快捷直传",
                    symbol: .lightStudio
                ) {
                    onNavigate(.lightStudio)
                }
            }
        }
    }

    private func capabilityCard(
        title: String,
        subtitle: String,
        symbol: AuroraSymbol,
        badgeText: String? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            AuroraHaptics.tap()
            action()
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top) {
                    AuroraGlyphTile(symbol, size: .s38, tint: AuroraColor.brand)
                    Spacer(minLength: 0)
                    if let badgeText {
                        Text(badgeText)
                            .font(AuroraType.badge)
                            .foregroundStyle(AuroraColor.brand)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(AuroraColor.brandTint, in: Capsule())
                            .overlay(Capsule().stroke(AuroraColor.goldStroke.opacity(0.45), lineWidth: AuroraStroke.hairline))
                    }
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(AuroraType.cardTitle)
                        .foregroundStyle(.primary)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .auroraCard(cornerRadius: AuroraMetrics.radiusMD)
            .contentShape(Rectangle())
        }
        .buttonStyle(AuroraPressStyle())
    }
}

// MARK: - Vehicle Space Hero Card

private struct DashboardVehicleSpaceCard: View {
    @ObservedObject var store: AppSessionStore
    @ObservedObject var control: VehicleControlClient
    let lineArtColor: CarLineArtColor
    let onOpenVehicle: () -> Void
    let onScanBind: () -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.isDuoCoverScreen) private var isDuoScreen

    private var isOfflineStatus: Bool {
        guard store.boundVehicle != nil, !isVehicleOnline else { return false }
        if case .error = control.phase { return true }
        return false
    }

    private var carMotionState: CarLineArtMotionState {
        if let cs = control.vehicleTelemetry.chargingState,
           cs.contains("充电中"), !cs.contains("预约") {
            return .charging
        }
        if isVehicleOnline { return .online }
        if isOfflineStatus { return .offline }
        return .standby
    }

    private var isVehicleOnline: Bool {
        guard let vehicle = store.boundVehicle else { return false }
        return control.phase.isReady && control.connectedBindingId == vehicle.bindingId
    }

    private var statusText: String {
        if store.boundVehicle == nil { return "未绑定车辆" }
        if isVehicleOnline { return "车辆已在线" }
        switch control.phase {
        case .connecting: return "连接车辆中"
        case .waitingCar: return "等待车辆唤醒"
        case .ready: return "车辆已在线"
        case .error: return "离线 · 显示缓存"
        case .idle:
            return control.vehicleTelemetry.isEmpty ? "待连接车辆" : "缓存数据"
        }
    }

    private var statusColor: Color {
        if store.boundVehicle == nil { return Color.secondary }
        if isVehicleOnline { return AuroraColor.success }
        switch control.phase {
        case .connecting, .waitingCar: return AuroraColor.warning
        case .error: return AuroraColor.danger
        default: return AuroraColor.brand
        }
    }

    var body: some View {
        if store.boundVehicle != nil {
            let isWideHero = isDuoScreen && horizontalSizeClass == .regular
            Button(action: onOpenVehicle) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .bottom, spacing: 12) {
                        VStack(alignment: .leading, spacing: 8) {
                            AuroraStatusPill(
                                text: statusText,
                                tint: statusColor,
                                pulsing: isVehicleOnline,
                                symbol: isOfflineStatus ? .offline : nil
                            )

                            Spacer(minLength: isWideHero ? 44 : 28)

                            VStack(alignment: .leading, spacing: 4) {
                                Text(store.displayVehicleName)
                                    .font(.title2.weight(.bold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                HStack(spacing: 4) {
                                    Text("安全设备绑定 · 查看车况")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                    Image(systemName: "chevron.right")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(Color(.tertiaryLabel))
                                }
                            }
                        }
                        .layoutPriority(1)

                        Spacer(minLength: 4)

                        Lynk900SideLineArtView(
                            colorChoice: lineArtColor,
                            state: carMotionState,
                            animated: true
                        )
                        .frame(maxWidth: isWideHero ? 360 : 204, alignment: .trailing)
                    }

                    AuroraRowDivider()

                    HStack(spacing: 0) {
                        heroMetricItem(
                            label: "剩余电量",
                            value: control.vehicleTelemetry.batteryPercent ?? "--"
                        )
                        verticalMetricDivider
                        heroMetricItem(
                            label: "综合续航",
                            value: control.vehicleTelemetry.totalRangeKm ?? control.vehicleTelemetry.evRangeKm ?? "--"
                        )
                        .padding(.leading, 14)
                        verticalMetricDivider
                        heroMetricItem(
                            label: "车内温度",
                            value: control.vehicleTelemetry.cabinTemp ?? "--"
                        )
                        .padding(.leading, 14)
                    }
                }
                .padding(18)
                .clipShape(RoundedRectangle(cornerRadius: AuroraMetrics.radiusXL, style: .continuous))
                .auroraHeroCard(cornerRadius: AuroraMetrics.radiusXL)
                .contentShape(Rectangle())
            }
            .buttonStyle(AuroraPressStyle(scale: 0.985))
        } else {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top) {
                    AuroraStatusPill(text: "待扫码绑定", tint: AuroraColor.warning)
                    Spacer()
                    Lynk900SideLineArtView(colorChoice: lineArtColor)
                        .frame(width: 176)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("领驭 900 · 尚未绑定车辆")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.primary)
                    Text("在车机端打开车辆绑定二维码，扫码即可建立端到端安全连接。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let status = store.vehicleBindingStatus {
                    Text(status)
                        .font(.caption)
                        .foregroundStyle(store.vehicleBindingError ? AuroraColor.danger : AuroraColor.brand)
                }

                Button(action: onScanBind) {
                    Label("扫码绑定车辆", aurora: .scan)
                }
                .buttonStyle(AuroraButtonStyle(kind: .primary))
            }
            .padding(18)
            .auroraHeroCard(cornerRadius: AuroraMetrics.radiusXL)
        }
    }

    private var verticalMetricDivider: some View {
        Rectangle()
            .fill(AuroraColor.separator)
            .frame(width: AuroraStroke.hairline, height: 28)
    }

    private func heroMetricItem(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            AuroraValueText(raw: value, style: .large, showsDetail: false)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
