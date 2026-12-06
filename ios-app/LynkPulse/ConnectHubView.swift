import SwiftUI
import UIKit

/// 「互联」一级 Tab：三节点连接链路 + 远程服务（车外实况 / 灯语控制 / 寻车）+ 车机工具（行车记录仪 / 车机安装 / 动态壁纸等）
struct ConnectHubView: View {
    @ObservedObject var store: AppSessionStore
    @ObservedObject private var control: VehicleControlClient
    let onNavigate: (AppDestination) -> Void

    @Environment(\.colorScheme) private var scheme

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
                VStack(alignment: .leading, spacing: 22) {
                    headerView
                    linkChainCard
                    remoteServicesSection
                    carToolsSection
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
                    store.connectVehicleControl()
                }
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
        }
        .auroraAccent(AuroraColor.brand)
    }

    // MARK: - Header

    private var headerView: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("手车互联")
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(.primary)
            Text("查看连接状态，进入远程服务与车机工具")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - 3-Node Link Chain Card (手机 —— 安全服务 —— 车辆)

    private var linkChainCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("连接链路")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(store.boundVehicle?.vehicleName ?? "尚未绑定车辆")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.primary)
                }

                Spacer(minLength: 8)

                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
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
                    Text(linkStatusText)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(isCarConnected ? AuroraColor.success : Color.secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            isCarConnected ? AuroraColor.successTint : AuroraSurface.warmTint(scheme),
                            in: Capsule()
                        )
                }
                .buttonStyle(AuroraPressStyle(scale: 0.95))
            }

            HStack(spacing: 0) {
                chainNode(title: "手机", active: true)
                chainLine(active: isServiceReachable || store.boundVehicle != nil)
                chainNode(title: "安全服务", active: store.boundVehicle != nil)
                chainLine(active: isCarConnected)
                chainNode(title: "车辆", active: isCarConnected)
            }
            .padding(.vertical, 4)

            if let feedback = control.lastFeedback {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: control.lastFeedbackIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(control.lastFeedbackIsError ? AuroraColor.warning : AuroraColor.success)
                        .padding(.top, 1)
                    Text(feedback)
                        .font(.caption)
                        .foregroundStyle(control.lastFeedbackIsError ? AuroraColor.warning : Color.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                Text("车辆唤醒后会自动恢复连接")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(18)
        .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
    }

    private func chainNode(title: String, active: Bool) -> some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(active ? AuroraColor.successTint : AuroraSurface.warmTint(scheme))
                    .frame(width: 28, height: 28)
                Circle()
                    .fill(active ? AuroraColor.success : Color.secondary.opacity(0.6))
                    .frame(width: 8, height: 8)
            }
            Text(title)
                .font(.caption)
                .foregroundStyle(active ? Color.primary : Color.secondary)
        }
        .frame(width: 64)
    }

    private func chainLine(active: Bool) -> some View {
        Rectangle()
            .fill(active ? AuroraColor.success.opacity(0.55) : AuroraColor.separator)
            .frame(height: 1.5)
            .frame(maxWidth: .infinity)
            .padding(.bottom, 22)
    }

    // MARK: - Remote Services Section

    private var remoteServicesSection: some View {
        let unbound = store.boundVehicle == nil
        let findCarReady = isCarConnected && control.capabilities.supports(capability: "find_car", action: "announce")

        return VStack(alignment: .leading, spacing: 12) {
            AuroraSectionHeader(
                title: "远程服务",
                subtitle: "通过安全通道连接车辆"
            )
            .padding(.horizontal, 2)

            // Featured wide card: 车外实况
            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                onNavigate(.remote)
            } label: {
                HStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(AuroraColor.brandTint)
                            .frame(width: 48, height: 48)
                        Image(systemName: "record.circle")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(.primary)
                    }

                    VStack(alignment: .leading, spacing: 3) {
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
                    .foregroundStyle(.primary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 16)
                .background(
                    RoundedRectangle(cornerRadius: AuroraMetrics.radiusLG, style: .continuous)
                        .fill(AuroraSurface.heroHighlight(scheme))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: AuroraMetrics.radiusLG, style: .continuous)
                        .stroke(AuroraColor.goldStroke, lineWidth: 1.0)
                )
                .opacity(unbound ? 0.55 : 1.0)
                .contentShape(Rectangle())
            }
            .buttonStyle(AuroraPressStyle(scale: 0.98))

            // Dual cards: 灯语控制 + 寻车
            HStack(spacing: 12) {
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    onNavigate(.lightShow)
                } label: {
                    VStack(alignment: .leading, spacing: 14) {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(AuroraColor.brand)

                        VStack(alignment: .leading, spacing: 3) {
                            Text("灯语控制")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.primary)
                            Text("查看与配置车辆场景")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .auroraCard(cornerRadius: AuroraMetrics.radiusMD)
                    .opacity(unbound ? 0.55 : 1.0)
                    .contentShape(Rectangle())
                }
                .buttonStyle(AuroraPressStyle(scale: 0.97))

                Button {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    if findCarReady {
                        control.announceFindCar()
                    } else if store.boundVehicle != nil {
                        store.connectVehicleControl()
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 14) {
                        Image(systemName: "paperplane")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(findCarReady ? AuroraColor.brand : Color.secondary)

                        VStack(alignment: .leading, spacing: 3) {
                            Text("寻车")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(findCarReady ? Color.primary : Color.secondary)
                            Text(findCarReady ? "播放定位提示音" : "车辆在线后可用")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .auroraCard(cornerRadius: AuroraMetrics.radiusMD)
                    .opacity(unbound ? 0.55 : 1.0)
                    .contentShape(Rectangle())
                }
                .buttonStyle(AuroraPressStyle(scale: 0.97))
            }
        }
    }

    // MARK: - Car Tools Grouped Section

    private var carToolsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            AuroraSectionHeader(
                title: "车机工具",
                subtitle: "使用本地能力时请连接车机热点"
            )
            .padding(.horizontal, 2)

            AuroraGroupedCard {
                AuroraNavRow(
                    systemImage: "video",
                    colors: AuroraFeature.dashcam.badge,
                    title: "行车记录仪",
                    subtitle: "扫码读取车机存储中的录像"
                ) {
                    onNavigate(.dashcam)
                }

                AuroraInsetDivider()

                AuroraNavRow(
                    systemImage: "arrow.down.square",
                    colors: AuroraFeature.install.badge,
                    title: "车机安装",
                    subtitle: "安装与管理中控屏、吸顶屏应用"
                ) {
                    onNavigate(.installer)
                }

                AuroraInsetDivider()

                AuroraNavRow(
                    systemImage: "photo.on.rectangle",
                    colors: AuroraFeature.market.badge,
                    title: "动态壁纸",
                    subtitle: control.wallpaperStatus.hasData ? control.wallpaperStatus.summaryText : "查看车机壁纸状态与扫码上传 MP4"
                ) {
                    onNavigate(.wallpaper)
                }

                AuroraInsetDivider()

                AuroraNavRow(
                    systemImage: "wand.and.stars",
                    colors: AuroraFeature.lights.badge,
                    title: "灯语创作",
                    subtitle: "自定义文字、GIF 与车机直传"
                ) {
                    onNavigate(.lightStudio)
                }

                AuroraInsetDivider()

                AuroraNavRow(
                    systemImage: "bag",
                    colors: AuroraFeature.apps.badge,
                    title: "应用市场",
                    subtitle: "精选领克 900 车机适配软件"
                ) {
                    onNavigate(.carMarket)
                }
            }
        }
    }
}
