import SwiftUI
import UIKit

struct DashboardView: View {
    @ObservedObject var store: AppSessionStore
    @ObservedObject private var control: VehicleControlClient
    let onNavigate: (AppDestination) -> Void

    @AppStorage("car_line_art_color") private var lineArtColorRaw: String = CarLineArtColor.classicOrange.rawValue
    @Environment(\.colorScheme) private var scheme

    @State private var showScanner = false
    @State private var showUnbindConfirm = false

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
                VStack(alignment: .leading, spacing: 22) {
                    topBrandHeader
                    vehicleHeroCard
                    quickControlSection
                    moreCapabilitiesSection
                }
                .padding(.horizontal, AuroraMetrics.pagePadding)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .background(AuroraBackdrop())
            .navigationBarHidden(true)
            .refreshable {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                if store.boundVehicle != nil {
                    store.syncBoundVehicleStatus()
                    if store.vehicleControl.phase.isReady {
                        store.vehicleControl.requestVehicleInfoStatus()
                    } else {
                        store.connectVehicleControl()
                    }
                }
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
            .onAppear {
                if let vehicle = store.boundVehicle {
                    store.vehicleControl.loadCachedTelemetry(for: vehicle.bindingId)
                }
            }
            .sheet(isPresented: $showScanner) {
                QRScannerSheet { code in
                    store.handleUniversalQRCode(code, onNavigate: onNavigate)
                }
            }
            .confirmationDialog(
                "确认解除本机与该车辆的绑定？",
                isPresented: $showUnbindConfirm,
                titleVisibility: .visible
            ) {
                Button("解除绑定", role: .destructive) {
                    store.unbindCurrentVehicle()
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("解绑后将断开远程灯语与远程查看，可随时重新扫码绑定。")
            }
        }
        .auroraAccent(AuroraColor.brand)
    }

    // MARK: - Top Brand Header (LIGHTBOX / 领驭 900 · 你的车辆空间 + Settings)

    private var topBrandHeader: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("LYNK PULSE")
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .tracking(1.4)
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
                    .frame(width: 40, height: 40)
                    .background(AuroraSurface.card(scheme), in: Circle())
                    .overlay(Circle().stroke(AuroraColor.cardStroke, lineWidth: 0.7))
            }
            .buttonStyle(AuroraPressStyle(scale: 0.93))
            .accessibilityLabel("扫一扫")

            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                onNavigate(.profile)
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(.primary)
                    .frame(width: 40, height: 40)
                    .background(AuroraSurface.card(scheme), in: Circle())
                    .overlay(Circle().stroke(AuroraColor.cardStroke, lineWidth: 0.7))
            }
            .buttonStyle(AuroraPressStyle(scale: 0.93))
            .accessibilityLabel("设置")
        }
    }

    // MARK: - Vehicle Hero Card (Side Wireframe + Online Pill + 3 Metrics)

    private var vehicleHeroCard: some View {
        DashboardVehicleSpaceCard(
            store: store,
            control: store.vehicleControl,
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
        VStack(alignment: .leading, spacing: 12) {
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
            VStack(alignment: .leading, spacing: 18) {
                WarmIconTile(
                    systemImage: icon,
                    tint: AuroraColor.brand,
                    size: 44
                )

                VStack(alignment: .leading, spacing: 4) {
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
            .background(
                RoundedRectangle(cornerRadius: AuroraMetrics.radiusLG, style: .continuous)
                    .fill(AuroraSurface.card(scheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: AuroraMetrics.radiusLG, style: .continuous)
                    .stroke(highlighted ? AuroraColor.goldStroke : AuroraColor.cardStroke, lineWidth: highlighted ? 1.0 : 0.6)
            )
            .opacity(disabled ? 0.55 : 1.0)
            .contentShape(Rectangle())
        }
        .buttonStyle(AuroraPressStyle(scale: 0.97))
    }

    // MARK: - More Capabilities (2-Column Grid)

    private var moreCapabilitiesSection: some View {
        let columns = [
            GridItem(.flexible(), spacing: 12),
            GridItem(.flexible(), spacing: 12)
        ]

        return VStack(alignment: .leading, spacing: 12) {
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
                    subtitle: "状态查看与扫码传 MP4",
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

                capabilityCard(
                    title: "应用市场",
                    subtitle: "精选车机软件一键装",
                    icon: "bag"
                ) {
                    onNavigate(.carMarket)
                }

                capabilityCard(
                    title: "应用管理",
                    subtitle: "中控 / 副驾 / 吸顶屏",
                    icon: "square.grid.2x2"
                ) {
                    onNavigate(.carApps)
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
        if let vehicle = store.boundVehicle {
            Button(action: onOpenVehicle) {
                VStack(alignment: .leading, spacing: 14) {
                    ZStack(alignment: .topLeading) {
                        // Subtle warm circular spotlight behind side line art
                        HStack {
                            Spacer()
                            ZStack {
                                Circle()
                                    .fill(AuroraSurface.warmTint(scheme).opacity(0.65))
                                    .frame(width: 150, height: 150)
                                    .offset(x: 24, y: -12)

                                Lynk900SideLineArtView(colorChoice: lineArtColor)
                                    .frame(width: 178)
                                    .padding(.top, 10)
                            }
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            AuroraStatusPill(
                                text: statusText,
                                tint: statusColor,
                                pulsing: isVehicleOnline
                            )

                            Spacer(minLength: 48)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(vehicle.vehicleName)
                                    .font(.title2.weight(.bold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                Text("安全设备绑定")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    AuroraRowDivider()

                    HStack(spacing: 12) {
                        heroMetricItem(
                            label: "剩余电量",
                            value: control.vehicleTelemetry.batteryPercent ?? "--"
                        )
                        heroMetricItem(
                            label: "综合续航",
                            value: control.vehicleTelemetry.totalRangeKm ?? control.vehicleTelemetry.evRangeKm ?? "--"
                        )
                        heroMetricItem(
                            label: "车内温度",
                            value: control.vehicleTelemetry.cabinTemp ?? "--"
                        )
                    }
                }
                .padding(18)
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
                        .frame(width: 150)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("领驭 900 · 尚未绑定车辆")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.primary)
                    Text("在车机 LIGHTBOX MAX 打开绑定二维码，扫码即可建立端到端安全车辆连接。")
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
