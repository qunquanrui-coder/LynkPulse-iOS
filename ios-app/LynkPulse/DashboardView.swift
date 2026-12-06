import SwiftUI
import UIKit

struct DashboardView: View {
    @ObservedObject var store: AppSessionStore
    let onNavigate: (AppDestination) -> Void

    @State private var showScanner = false
    @State private var showUnbindConfirm = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    cockpitHeroSection
                    shortcutSection
                    featureSection
                    connectionSection
                }
                .padding(.horizontal, AuroraMetrics.pagePadding)
                .padding(.top, 4)
                .padding(.bottom, 24)
            }
            .background(AuroraBackdrop())
            .refreshable {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                if store.boundVehicle != nil {
                    store.syncBoundVehicleStatus()
                    if store.vehicleControl.phase.isReady {
                        store.vehicleControl.requestVehicleInfoStatus()
                    }
                }
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
            .onAppear {
                if let vehicle = store.boundVehicle {
                    store.vehicleControl.loadCachedTelemetry(for: vehicle.bindingId)
                }
            }
            .navigationTitle("领驭 900")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        showScanner = true
                    } label: {
                        Label("扫一扫", systemImage: "qrcode.viewfinder")
                    }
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
        .auroraAccent(AuroraFeature.vehicle.color)
    }

    // MARK: - Hero

    private var cockpitHeroSection: some View {
        DashboardCockpitHeroCard(
            store: store,
            control: store.vehicleControl,
            onOpenVehicleInfo: {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                onNavigate(.vehicleInfo)
            },
            onOpenInstaller: {
                onNavigate(.installer)
            },
            onScan: {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                showScanner = true
            },
            onRequestUnbind: {
                showUnbindConfirm = true
            }
        )
    }

    // MARK: - Shortcuts (4 colorful tiles)

    private var shortcutSection: some View {
        let unbound = store.boundVehicle == nil
        return HStack(alignment: .top, spacing: 8) {
            AuroraShortcutTile(
                systemImage: "video.fill",
                colors: AuroraFeature.remote.badge,
                title: "远程查看",
                disabled: unbound
            ) {
                store.remoteHubTab = 1
                onNavigate(.remote)
            }

            AuroraShortcutTile(
                systemImage: "sparkles",
                colors: AuroraFeature.lights.badge,
                title: "远程灯语",
                disabled: unbound
            ) {
                store.remoteHubTab = 0
                onNavigate(.remote)
            }

            AuroraShortcutTile(
                systemImage: "video.badge.waveform.fill",
                colors: AuroraFeature.dashcam.badge,
                title: "记录仪"
            ) {
                onNavigate(.dashcam)
            }

            AuroraShortcutTile(
                systemImage: "arrow.down.app.fill",
                colors: AuroraFeature.install.badge,
                title: "车机安装"
            ) {
                onNavigate(.installer)
            }
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 8)
        .auroraCard(cornerRadius: AuroraMetrics.radiusXL)
    }

    // MARK: - Feature list

    private var featureSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            AuroraSectionHeader(title: "车控与互联", subtitle: "车况、灯语创作与车机生态")
                .padding(.horizontal, 4)

            AuroraGroupedCard {
                VehicleInfoRow(
                    control: store.vehicleControl,
                    isBound: store.boundVehicle != nil
                ) {
                    onNavigate(.vehicleInfo)
                }

                AuroraInsetDivider()

                AuroraNavRow(
                    systemImage: "wand.and.stars",
                    colors: AuroraFeature.lights.badge,
                    title: "灯语创作工作室",
                    subtitle: "364×28 / 246×8 · GIF / 视频 / 收藏夹"
                ) {
                    onNavigate(.lightStudio)
                }

                AuroraInsetDivider()

                AuroraNavRow(
                    systemImage: "bag.fill",
                    colors: AuroraFeature.market.badge,
                    title: "车机应用市场",
                    subtitle: "音乐、影视与车机工具"
                ) {
                    onNavigate(.carMarket)
                }

                AuroraInsetDivider()

                AuroraNavRow(
                    systemImage: "square.grid.2x2.fill",
                    colors: AuroraFeature.apps.badge,
                    title: "车机应用管理",
                    subtitle: "多屏空间体检、清数据与权限"
                ) {
                    onNavigate(.carApps)
                }
            }
        }
    }

    // MARK: - ADB & Diagnostics

    private var connectionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            AuroraSectionHeader(title: "连接与诊断")
                .padding(.horizontal, 4)

            AuroraGroupedCard {
                AuroraNavRow(
                    systemImage: "wifi",
                    colors: store.connectedDeviceInfo == nil
                        ? AuroraFeature.tools.badge
                        : AuroraFeature.vehicle.badge,
                    title: "车机热点 ADB 调试通道",
                    subtitle: adbDetailText
                ) {
                    onNavigate(.installer)
                } trailing: {
                    AuroraStatusPill(
                        text: adbBadgeText,
                        tint: adbPillTint
                    )
                }

                AuroraInsetDivider()

                AuroraNavRow(
                    systemImage: "wrench.and.screwdriver.fill",
                    colors: AuroraFeature.tools.badge,
                    title: "诊断工具与运行日志",
                    subtitle: "二维码解析、APK 指纹校验、RSA 密钥与日志（\(store.logs.count) 条）"
                ) {
                    onNavigate(.tools)
                }
            }
        }
    }

    private var adbDetailText: String {
        if let info = store.connectedDeviceInfo {
            let targetLabel = store.selectedUserId == AppSessionStore.defaultUserSentinel
                ? "默认空间"
                : "user \(store.selectedUserId)"
            return "\(info.manufacturer) \(info.model) · Android \(info.androidVersion) · \(targetLabel)"
        }
        return "连接车机热点后支持一键推送自定义 APK 与多屏管理"
    }

    private var adbBadgeText: String {
        switch store.connectionState {
        case .connected: return "已连接"
        case .connecting: return "连接中"
        case .failed: return "连接失败"
        case .disconnected: return "未连接"
        }
    }

    private var adbPillTint: Color {
        switch store.connectionState {
        case .connected: return AuroraColor.success
        case .connecting: return AuroraColor.warning
        case .failed: return AuroraColor.danger
        case .disconnected: return Color.secondary
        }
    }
}

// MARK: - Bright Cockpit Hero Card

private struct DashboardCockpitHeroCard: View {
    @ObservedObject var store: AppSessionStore
    @ObservedObject var control: VehicleControlClient
    let onOpenVehicleInfo: () -> Void
    let onOpenInstaller: () -> Void
    let onScan: () -> Void
    let onRequestUnbind: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var barProgress: CGFloat = 0

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<11: return "早上好"
        case 11..<14: return "中午好"
        case 14..<18: return "下午好"
        default: return "晚上好"
        }
    }

    var body: some View {
        let hasTelemetry = control.telemetryMetrics.totalRangeKm != nil
            || control.telemetryMetrics.evRangeKm != nil
            || control.telemetryMetrics.batterySocPct != nil
        let alerts = control.alertThresholds.evaluateAlerts(
            metrics: control.telemetryMetrics,
            tires: control.vehicleTelemetry.tires
        )

        VStack(alignment: .leading, spacing: 16) {
            header

            if store.boundVehicle != nil && hasTelemetry {
                telemetryBlock(alerts: alerts)
            }

            updateBanner

            if let msg = store.vehicleBindingStatus {
                Text(msg)
                    .font(.footnote)
                    .foregroundStyle(store.vehicleBindingError ? AuroraColor.danger : Color.secondary)
            }

            actionBar
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .auroraHeroCard()
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            AuroraIconBadge(
                systemImage: store.boundVehicle == nil ? "car.badge.gearshape" : "car.fill",
                colors: AuroraFeature.vehicle.badge,
                size: 48
            )

            VStack(alignment: .leading, spacing: 3) {
                Text(greeting)
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                Text(store.boundVehicle?.vehicleName ?? "领驭 900 智能座舱")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                if let vehicle = store.boundVehicle {
                    Text(vehicle.lightboxVersion.isEmpty
                         ? "绑定 ID · \(vehicle.bindingId.prefix(10))…"
                         : "车机服务 v\(vehicle.lightboxVersion) · LynkPulse")
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                } else {
                    Text("扫描车机绑定二维码，解锁车况、远程看车与灯语创作")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 4)

            VStack(alignment: .trailing, spacing: 8) {
                if store.boundVehicle != nil {
                    AuroraStatusPill(
                        text: control.phase.isReady ? "实时在线" : "已绑定",
                        tint: control.phase.isReady ? AuroraColor.success : AuroraColor.warning,
                        pulsing: control.phase.isReady
                    )
                }

                if store.boundVehicles.count > 1 {
                    Menu {
                        ForEach(store.boundVehicles) { vehicle in
                            Button {
                                store.selectBoundVehicle(vehicle)
                            } label: {
                                if vehicle.bindingId == store.boundVehicle?.bindingId {
                                    Label(vehicle.vehicleName, systemImage: "checkmark")
                                } else {
                                    Text(vehicle.vehicleName)
                                }
                            }
                        }
                    } label: {
                        Image(systemName: "arrow.left.arrow.right.circle.fill")
                            .font(.title3)
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(AuroraFeature.vehicle.color)
                    }
                }
            }
        }
    }

    // MARK: Telemetry

    private func telemetryBlock(alerts: [VehicleTelemetryAlertItem]) -> some View {
        Button(action: onOpenVehicleInfo) {
            VStack(alignment: .leading, spacing: 14) {
                let evKm = max(0, control.telemetryMetrics.evRangeKm ?? 0)
                let fuelKm = max(0, control.telemetryMetrics.fuelRangeKm ?? 0)
                let totalKm = max(evKm + fuelKm, control.telemetryMetrics.totalRangeKm ?? 0)
                let evShare = totalKm > 0 ? min(1.0, max(0.0, evKm / totalKm)) : 0.0

                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(totalKm > 0 ? "综合续航里程" : "当前表显电量")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Text(control.vehicleTelemetry.totalRangeKm
                             ?? control.vehicleTelemetry.evRangeKm
                             ?? control.vehicleTelemetry.batteryPercent
                             ?? "--")
                            .font(.system(size: 42, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(.primary)
                            .minimumScaleFactor(0.7)
                            .lineLimit(1)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 6) {
                        if let gear = control.vehicleTelemetry.gear {
                            Text(gear)
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(Color(.tertiarySystemFill), in: Capsule())
                                .foregroundStyle(.primary)
                        }
                        if let odo = control.vehicleTelemetry.odometerKm {
                            Text("总里程 \(odo)")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                if totalKm > 0 {
                    VStack(spacing: 8) {
                        GeometryReader { geo in
                            let w = max(1, geo.size.width)
                            HStack(spacing: 3) {
                                if evKm > 0 {
                                    Capsule()
                                        .fill(LinearGradient(
                                            colors: [AuroraPalette.emerald, AuroraPalette.cyan],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        ))
                                        .frame(width: max(8, w * CGFloat(evShare)))
                                }
                                if fuelKm > 0 {
                                    Capsule()
                                        .fill(AuroraPalette.fuelGradient)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .mask(
                                Rectangle()
                                    .scaleEffect(x: max(0.001, barProgress), y: 1, anchor: .leading)
                            )
                        }
                        .frame(height: 10)
                        .background(Color(.tertiarySystemFill), in: Capsule())
                        .onAppear {
                            guard !reduceMotion else {
                                barProgress = 1
                                return
                            }
                            withAnimation(.spring(response: 0.9, dampingFraction: 0.86)) {
                                barProgress = 1
                            }
                        }

                        HStack {
                            if let ev = control.vehicleTelemetry.evRangeKm {
                                Label("纯电 \(ev)", systemImage: "bolt.fill")
                                    .font(.caption.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(AuroraColor.success)
                            }
                            Spacer()
                            if let fuel = control.vehicleTelemetry.fuelRangeKm {
                                Label("燃油 \(fuel)", systemImage: "fuelpump.fill")
                                    .font(.caption.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(AuroraColor.warning)
                            }
                        }
                    }
                }

                HStack(spacing: 8) {
                    if let soc = control.vehicleTelemetry.batteryPercent {
                        AuroraMetricChip(icon: "battery.100.bolt", label: "电量", value: soc, tint: AuroraColor.success)
                    }
                    if let fuel = control.vehicleTelemetry.fuelLevel {
                        AuroraMetricChip(icon: "fuelpump.fill", label: "油量", value: fuel, tint: AuroraColor.warning)
                    }
                    if let cabin = control.vehicleTelemetry.cabinTemp {
                        AuroraMetricChip(icon: "thermometer.medium", label: "车内", value: cabin, tint: AuroraPalette.electricBlue)
                    }
                }

                HStack {
                    if let firstAlert = alerts.first {
                        Label("\(firstAlert.title)（共 \(alerts.count) 项）", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AuroraColor.warning)
                    } else {
                        Label(
                            control.isShowingCachedTelemetry ? "显示最近缓存 · 点击查看详情与刷新" : "点击查看四轮胎压、油电占比与趋势图表",
                            systemImage: "chart.xyaxis.line"
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color(.tertiaryLabel))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: OTA banner

    @ViewBuilder
    private var updateBanner: some View {
        if let vehicle = store.boundVehicle, vehicle.lightboxUpdateAvailable {
            HStack(spacing: 10) {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.title3)
                    .foregroundStyle(AuroraColor.warning)
                VStack(alignment: .leading, spacing: 2) {
                    Text("车机端有可用更新 v\(vehicle.lightboxLatestVersion)")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.primary)
                    if !vehicle.lightboxLatestNotes.isEmpty {
                        Text(vehicle.lightboxLatestNotes)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer()
                Button("去更新", action: onOpenInstaller)
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(AuroraColor.warning, in: Capsule())
                    .foregroundStyle(.white)
            }
            .padding(12)
            .background(AuroraColor.warningTint, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    // MARK: Actions

    private var actionBar: some View {
        HStack(spacing: 10) {
            if store.boundVehicle != nil {
                Button {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    store.syncBoundVehicleStatus()
                    if control.phase.isReady {
                        control.requestVehicleInfoStatus()
                    }
                } label: {
                    HStack(spacing: 6) {
                        if store.isSyncingVehicle {
                            ProgressView()
                                .controlSize(.small)
                                .tint(.white)
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                        Text("同步车况")
                    }
                }
                .buttonStyle(AuroraButtonStyle(kind: .primary))
                .disabled(store.isSyncingVehicle)

                Button(action: onScan) {
                    Image(systemName: "qrcode.viewfinder")
                }
                .buttonStyle(AuroraButtonStyle(kind: .secondary, fullWidth: false))
                .accessibilityLabel("扫码")

                Button(action: onRequestUnbind) {
                    Image(systemName: "link.badge.minus")
                }
                .buttonStyle(AuroraButtonStyle(kind: .danger, fullWidth: false))
                .accessibilityLabel("解除绑定")
            } else {
                Button(action: onScan) {
                    HStack(spacing: 6) {
                        if store.isSyncingVehicle {
                            ProgressView().tint(.white)
                        } else {
                            Image(systemName: "qrcode.viewfinder")
                        }
                        Text(store.isSyncingVehicle ? "正在绑定…" : "扫码绑定车辆 / 记录仪")
                    }
                }
                .buttonStyle(AuroraButtonStyle(kind: .primary))
                .disabled(store.isSyncingVehicle)

                Button {
                    store.fetchBoundVehiclesFromCloud()
                } label: {
                    Label("云端恢复", systemImage: "icloud.and.arrow.down")
                }
                .buttonStyle(AuroraButtonStyle(kind: .secondary, fullWidth: false))
                .disabled(store.isSyncingVehicle)
            }
        }
    }
}

// MARK: - Vehicle info row (observes telemetry)

private struct VehicleInfoRow: View {
    @ObservedObject var control: VehicleControlClient
    let isBound: Bool
    let action: () -> Void

    var body: some View {
        AuroraNavRow(
            systemImage: "gauge.with.dots.needle.67percent",
            colors: AuroraFeature.vehicle.badge,
            title: "车辆信息",
            subtitle: control.vehicleTelemetry.compactSummary
                ?? (isBound ? "续航、胎压、油电占比与趋势" : "绑定车辆后可用"),
            action: action
        )
    }
}
