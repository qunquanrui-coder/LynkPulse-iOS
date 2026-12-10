import SwiftUI
import UIKit

/// 「互联」一级 Tab：三节点连接链路 + 远程服务（车外实况 / 灯语控制 / 寻车）+ 车机工具
struct ConnectHubView: View {
    @ObservedObject var store: AppSessionStore
    @ObservedObject private var control: VehicleControlClient
    let onNavigate: (AppDestination) -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(store: AppSessionStore, onNavigate: @escaping (AppDestination) -> Void) {
        self.store = store
        self._control = ObservedObject(wrappedValue: store.vehicleControl)
        self.onNavigate = onNavigate
    }

    private var isCarConnected: Bool {
        guard let vehicle = store.boundVehicle else { return false }
        return control.phase.isReady && control.connectedBindingId == vehicle.bindingId
    }

    private var isServiceReachable: Bool {
        store.boundVehicle != nil && control.phase != .idle
    }

    private var linkStatusText: String {
        guard store.boundVehicle != nil else { return "未绑定" }
        switch control.phase {
        case .ready: return "已连接"
        case .connecting: return "连接中"
        case .waitingCar: return "等待车辆"
        case .error: return "连接异常"
        case .idle: return "未连接"
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AuroraMetrics.pageSpacing) {
                    headerView
                    linkChainCard
                    remoteServicesSection
                    carToolsSection
                }
                .auroraPageContainer(topPadding: 16, bottomPadding: 24)
            }
            .background(AuroraBackdrop())
            .toolbar(.hidden, for: .navigationBar)
            .refreshable {
                AuroraHaptics.tap()
                if store.boundVehicle != nil {
                    store.connectVehicleControl()
                }
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
        }
        .auroraAccent(AuroraColor.brand)
    }

    // MARK: - Header

    private var headerView: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("手车互联")
                .font(.title2.weight(.bold))
                .foregroundStyle(.primary)
            Text("查看连接状态，进入远程服务与车机工具")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - 3-Node Link Chain Card (手机 —— 安全服务 —— 车辆)

    private var linkChainCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("连接链路")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(store.displayVehicleName)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Button {
                    AuroraHaptics.tap()
                    if store.boundVehicle != nil {
                        if isCarConnected {
                            control.syncVehicleStatus()
                        } else {
                            store.connectVehicleControl()
                        }
                    } else {
                        onNavigate(.dashboard)
                    }
                } label: {
                    AuroraStatusPill(
                        text: linkStatusText,
                        tint: isCarConnected ? AuroraColor.success : (control.phase == .connecting || control.phase == .waitingCar ? AuroraColor.warning : Color.secondary),
                        pulsing: isCarConnected
                    )
                }
                .buttonStyle(AuroraPressStyle(scale: 0.95))
            }

            HStack(spacing: 0) {
                chainNode(title: "手机", symbol: .phone, active: true)
                chainLine(
                    active: isServiceReachable || store.boundVehicle != nil,
                    animating: control.phase == .connecting
                )
                chainNode(title: "安全服务", symbol: .secureService, active: store.boundVehicle != nil)
                chainLine(
                    active: isCarConnected,
                    animating: control.phase == .waitingCar || control.phase == .connecting
                )
                chainNode(title: "车辆", symbol: .vehicle, active: isCarConnected)
            }
            .padding(.vertical, 4)

            if let feedback = control.lastFeedback {
                HStack(alignment: .top, spacing: 8) {
                    Image(aurora: control.lastFeedbackIsError ? .warning : .success, selected: true)
                        .font(.caption)
                        .foregroundStyle(control.lastFeedbackIsError ? AuroraColor.danger : AuroraColor.success)
                        .padding(.top, 1)
                    Text(feedback)
                        .font(.caption)
                        .foregroundStyle(control.lastFeedbackIsError ? AuroraColor.danger : Color.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, control.lastFeedbackIsError ? 10 : 0)
                .padding(.vertical, control.lastFeedbackIsError ? 8 : 0)
                .background(
                    control.lastFeedbackIsError
                        ? AnyShapeStyle(AuroraColor.dangerTint)
                        : AnyShapeStyle(Color.clear),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
            } else {
                Text("车辆唤醒后会自动恢复连接")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
    }

    private func chainNode(title: String, symbol: AuroraSymbol, active: Bool) -> some View {
        VStack(spacing: 7) {
            ZStack {
                Circle()
                    .fill(active ? AuroraColor.successTint : AuroraSurface.warmTint(scheme))
                    .frame(width: 32, height: 32)
                Circle()
                    .stroke(active ? AuroraColor.success.opacity(0.32) : AuroraColor.cardStroke, lineWidth: AuroraStroke.hairline)
                    .frame(width: 32, height: 32)
                Image(aurora: symbol, selected: active)
                    .symbolRenderingMode(.hierarchical)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(active ? AuroraColor.success : Color(.tertiaryLabel))
            }
            Text(title)
                .font(.caption)
                .foregroundStyle(active ? Color.primary : Color.secondary)
        }
        .frame(width: 64)
    }

    private func chainLine(active: Bool, animating: Bool) -> some View {
        ZStack {
            if active {
                Rectangle()
                    .fill(AuroraColor.success.opacity(0.5))
                    .frame(height: 1.5)
            } else {
                GeometryReader { geo in
                    Path { path in
                        let y = geo.size.height / 2
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: geo.size.width, y: y))
                    }
                    .stroke(
                        Color(.tertiaryLabel).opacity(0.55),
                        style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [3, 4])
                    )
                }
                .frame(height: 2)
            }

            if animating && !active && !reduceMotion {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                    let t = context.date.timeIntervalSinceReferenceDate
                    let progress = CGFloat((sin(t * 2.6) + 1) * 0.5)
                    GeometryReader { geo in
                        Circle()
                            .fill(AuroraColor.warning)
                            .frame(width: 5, height: 5)
                            .position(x: 4 + progress * max(0, geo.size.width - 8), y: geo.size.height / 2)
                    }
                }
                .frame(height: 8)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 22)
    }

    // MARK: - Remote Services Section

    private var remoteServicesSection: some View {
        let unbound = store.boundVehicle == nil
        let findCarReady = isCarConnected && control.capabilities.supports(capability: "find_car", action: "announce")

        return VStack(alignment: .leading, spacing: AuroraMetrics.headerToCard) {
            AuroraSectionHeader(
                title: "远程服务",
                subtitle: "通过安全通道连接车辆"
            )
            .padding(.horizontal, 2)

            Button {
                AuroraHaptics.tap()
                onNavigate(.remote)
            } label: {
                HStack(spacing: 14) {
                    AuroraGlyphTile(.remote, size: .s44, tint: AuroraColor.brand)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("车外实况")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.primary)
                        Text("查看车辆摄像头")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer(minLength: 8)

                    HStack(spacing: 3) {
                        Text("进入查看")
                            .font(.caption.weight(.semibold))
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                    }
                    .foregroundStyle(AuroraColor.brand)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(AuroraColor.brandTint, in: Capsule())
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: AuroraMetrics.radiusLG, style: .continuous)
                        .fill(AuroraSurface.heroHighlight(scheme))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: AuroraMetrics.radiusLG, style: .continuous)
                        .stroke(AuroraColor.goldStroke, lineWidth: 1.0)
                )
                .auroraShadow(.card)
                .opacity(unbound ? 0.55 : 1.0)
                .contentShape(Rectangle())
            }
            .buttonStyle(AuroraPressStyle())

            HStack(spacing: 12) {
                Button {
                    AuroraHaptics.tap()
                    onNavigate(.lightShow)
                } label: {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .top) {
                            AuroraGlyphTile(.lights, size: .s38, tint: AuroraColor.brand)
                            Spacer(minLength: 0)
                            AuroraCornerBadge()
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text("灯语控制")
                                .font(AuroraType.cardTitle)
                                .foregroundStyle(.primary)
                            Text("查看与配置车辆场景")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .auroraCard(cornerRadius: AuroraMetrics.radiusMD)
                    .opacity(unbound ? 0.55 : 1.0)
                    .contentShape(Rectangle())
                }
                .buttonStyle(AuroraPressStyle())

                Button {
                    AuroraHaptics.firm()
                    if findCarReady {
                        control.announceFindCar()
                    } else if store.boundVehicle != nil {
                        store.connectVehicleControl()
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .top) {
                            AuroraGlyphTile(
                                .findCar,
                                size: .s38,
                                tint: findCarReady ? AuroraColor.brand : Color.secondary,
                                disabled: !findCarReady
                            )
                            Spacer(minLength: 0)
                            if !findCarReady {
                                Image(aurora: .locked)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(Color(.tertiaryLabel))
                            }
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text("寻车")
                                .font(AuroraType.cardTitle)
                                .foregroundStyle(findCarReady ? Color.primary : Color.secondary)
                            Text(findCarReady ? "播放定位提示音" : "车辆在线后可用")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .auroraCard(cornerRadius: AuroraMetrics.radiusMD)
                    .opacity(unbound ? 0.55 : 1.0)
                    .contentShape(Rectangle())
                }
                .buttonStyle(AuroraPressStyle())
            }
        }
    }

    // MARK: - Car Tools Grouped Section

    private var carToolsSection: some View {
        VStack(alignment: .leading, spacing: AuroraMetrics.headerToCard) {
            AuroraSectionHeader(
                title: "车机工具",
                subtitle: "使用本地能力时请连接车机热点"
            )
            .padding(.horizontal, 2)

            AuroraGroupedCard {
                AuroraNavRow(
                    symbol: .dashcam,
                    tint: AuroraFeature.dashcam.color,
                    title: "行车记录仪",
                    subtitle: "扫码读取车机存储中的录像"
                ) {
                    onNavigate(.dashcam)
                }

                AuroraInsetDivider()

                AuroraNavRow(
                    symbol: .installer,
                    tint: AuroraFeature.install.color,
                    title: "车机安装",
                    subtitle: "安装与管理中控屏、吸顶屏应用"
                ) {
                    onNavigate(.installer)
                }

                AuroraInsetDivider()

                AuroraNavRow(
                    symbol: .wallpaper,
                    tint: AuroraFeature.market.color,
                    title: "动态壁纸",
                    subtitle: control.wallpaperStatus.hasData ? control.wallpaperStatus.summaryText : "查看车机壁纸状态、预览与扫码上传 MP4"
                ) {
                    onNavigate(.wallpaper)
                }

                AuroraInsetDivider()

                AuroraNavRow(
                    symbol: .lightStudio,
                    tint: AuroraFeature.lights.color,
                    title: "灯语创作",
                    subtitle: "自定义文字、GIF 与车机直传"
                ) {
                    onNavigate(.lightStudio)
                }

                AuroraInsetDivider()

                AuroraNavRow(
                    symbol: .market,
                    tint: AuroraFeature.market.color,
                    title: "应用市场",
                    subtitle: "精选领克 900 车机适配软件"
                ) {
                    onNavigate(.carMarket)
                }
            }
        }
    }
}
