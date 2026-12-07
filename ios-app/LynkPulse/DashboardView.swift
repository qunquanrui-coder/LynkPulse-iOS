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
                VStack(alignment: .leading, spacing: 15) {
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
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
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
            VStack(alignment: .leading, spacing: 2) {
                Text("领驭 900")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.primary)
                Text("你的车辆空间")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)

            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                showScanner = true
            } label: {
                Image(systemName: "qrcode.viewfinder")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(.primary)
                    .frame(width: 38, height: 38)
                    .background(AuroraSurface.card(scheme), in: Circle())
                    .overlay(Circle().stroke(AuroraColor.cardStroke, lineWidth: AuroraStroke.hairline))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(AuroraPressStyle(scale: 0.93))
            .accessibilityLabel("扫一扫")
        }
    }

    // MARK: - Vehicle Hero Card

    private var vehicleHeroCard: some View {
        DashboardVehicleSpaceCard(
            store: store,
            control: control,
            lineArtColor: lineArtColor,
            onOpenVehicle: {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                onNavigate(.vehicleInfo)
            },
            onScanBind: {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                showScanner = true
            }
        )
    }

    // MARK: - Quick Controls (2 Large Cards)

    private var quickControlSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            AuroraSectionHeader(
                title: "快捷控制",
                trailing: store.boundVehicle != nil ? "车辆在线时可用" : "绑定后启用"
            )
            .padding(.horizontal, 2)

            HStack(spacing: 12) {
                quickControlCard(
                    title: "远程查看",
                    subtitle: "按需建立加密连接",
                    icon: "eye",
                    highlighted: true,
                    disabled: store.boundVehicle == nil
                ) {
                    onNavigate(.remote)
                }

                quickControlCard(
                    title: "车机软件",
                    subtitle: "安装或更新车机端",
                    icon: "arrow.down.square",
                    highlighted: false,
                    disabled: false
                ) {
                    onNavigate(.installer)
                }
            }
        }
    }

    private func quickControlCard(
        title: String,
        subtitle: String,
        icon: String,
        highlighted: Bool,
        disabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            VStack(alignment: .leading, spacing: 16) {
                WarmIconTile(
                    systemImage: icon,
                    tint: AuroraColor.brand,
                    size: 42
                )

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG, accent: highlighted)
            .opacity(disabled ? 0.55 : 1.0)
            .contentShape(Rectangle())
        }
        .buttonStyle(AuroraPressStyle(scale: 0.97))
    }

    // MARK: - More Capabilities (Symmetrical 2x2 Grid, No Duplicates)

    private var moreCapabilitiesSection: some View {
        let isWideUnfolded = isDuoScreen && horizontalSizeClass == .regular
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: 12),
            count: isWideUnfolded ? 4 : 2
        )

        return VStack(alignment: .leading, spacing: 10) {
            AuroraSectionHeader(title: "更多能力")
                .padding(.horizontal, 2)

            LazyVGrid(columns: columns, spacing: 12) {
                capabilityCard(
                    title: "灯语控制",
                    subtitle: "10 项场景配置与播放",
                    icon: "bolt.fill",
                    badgeText: control.lightScenes.configuredCount > 0 ? "\(control.lightScenes.configuredCount)/10" : nil
                ) {
                    onNavigate(.lightShow)
                }

                capabilityCard(
                    title: "行车记录仪",
                    subtitle: "局域网扫码高速导出",
                    icon: "video"
                ) {
                    onNavigate(.dashcam)
                }

                capabilityCard(
                    title: "动态壁纸",
                    subtitle: "预览与扫码上传 MP4",
                    icon: "photo.on.rectangle"
                ) {
                    onNavigate(.wallpaper)
                }

                capabilityCard(
                    title: "灯语创作",
                    subtitle: "自定义文字、GIF 点阵",
                    icon: "wand.and.stars"
                ) {
                    onNavigate(.lightStudio)
                }
            }
        }
    }

    private func capabilityCard(
        title: String,
        subtitle: String,
        icon: String,
        badgeText: String? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top) {
                    WarmIconTile(systemImage: icon, tint: AuroraColor.brand, size: 38)
                    Spacer(minLength: 0)
                    if let badgeText {
                        Text(badgeText)
                            .font(.caption2.monospacedDigit().weight(.semibold))
                            .foregroundStyle(AuroraColor.brand)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(AuroraColor.brandTint, in: Capsule())
                    }
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .auroraCard(cornerRadius: AuroraMetrics.radiusMD)
            .contentShape(Rectangle())
        }
        .buttonStyle(AuroraPressStyle(scale: 0.97))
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
            Button(action: onOpenVehicle) {
                VStack(alignment: .leading, spacing: 13) {
                    ZStack(alignment: .topLeading) {
                        HStack {
                            Spacer()
                            ZStack {
                                Circle()
                                    .fill(
                                        RadialGradient(
                                            colors: [
                                                AuroraColor.brand.opacity(scheme == .dark ? 0.15 : 0.09),
                                                AuroraSurface.warmTint(scheme).opacity(0.45),
                                                Color.clear
                                            ],
                                            center: .center,
                                            startRadius: 6,
                                            endRadius: 82
                                        )
                                    )
                                    .frame(width: 164, height: 164)
                                    .offset(x: 16, y: -12)

                                Lynk900SideLineArtView(colorChoice: lineArtColor)
                                    .frame(width: 174)
                                    .padding(.top, 6)
                            }
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            AuroraStatusPill(
                                text: statusText,
                                tint: statusColor,
                                pulsing: isVehicleOnline
                            )

                            Spacer(minLength: 40)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(store.displayVehicleName)
                                    .font(.title2.weight(.bold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                HStack(spacing: 4) {
                                    Text("安全设备绑定 · 点击查看车况")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundStyle(Color(.tertiaryLabel))
                                }
                            }
                        }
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
                        .padding(.leading, 12)
                        verticalMetricDivider
                        heroMetricItem(
                            label: "车内温度",
                            value: control.vehicleTelemetry.cabinTemp ?? "--"
                        )
                        .padding(.leading, 12)
                    }
                }
                .padding(17)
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
                        .frame(width: 148)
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
                    Label("扫码绑定车辆", systemImage: "qrcode.viewfinder")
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
            .frame(width: AuroraStroke.hairline, height: 26)
    }

    private func heroMetricItem(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(.headline, design: .rounded).monospacedDigit().weight(.bold))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
