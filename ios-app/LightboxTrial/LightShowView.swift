import SwiftUI
import UIKit

struct LightShowView: View {
    @ObservedObject var store: AppSessionStore
    @ObservedObject var control: VehicleControlClient
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var searchText = ""
    @State private var typeFilter = "全部"
    @State private var confirmPlayItem: LightLibraryItem?
    @State private var confirmBuiltin: BuiltinLightPreset?
    @State private var confirmFindCar = false

    private let typeOptions = ["全部", "动态", "静态", "实时", "爆闪"]

    private var filteredItems: [LightLibraryItem] {
        control.lightLibrary.filter { item in
            let matchesType = (typeFilter == "全部") || (item.typeLabel == typeFilter)
            let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let matchesQuery = trimmed.isEmpty
                || item.label.localizedCaseInsensitiveContains(trimmed)
                || item.sourceLabel.localizedCaseInsensitiveContains(trimmed)
                || item.key.localizedCaseInsensitiveContains(trimmed)
            return matchesType && matchesQuery
        }
    }

    private var gridColumns: [GridItem] {
        if horizontalSizeClass == .regular {
            return [GridItem(.adaptive(minimum: 200, maximum: 280), spacing: 12)]
        }
        return [
            GridItem(.flexible(), spacing: 12),
            GridItem(.flexible(), spacing: 12)
        ]
    }

    private var isMatchedReady: Bool {
        guard let vehicle = store.boundVehicle else { return false }
        return control.phase.isReady && control.connectedBindingId == vehicle.bindingId
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                if let vehicle = store.boundVehicle {
                    controlHeroCard(vehicle: vehicle)

                    if isMatchedReady,
                       !control.builtinLights.isEmpty,
                       control.capabilities.supports(capability: "lights", action: "apply_builtin") {
                        builtinLightsSection
                    }

                    lightLibrarySection(vehicle: vehicle)

                    if !control.vehicleState.isEmpty && !snapshotKeys.isEmpty {
                        sceneStatusSection
                    }
                } else {
                    AuroraEmptyState(
                        icon: "sparkles",
                        title: "尚未绑定车辆",
                        message: "请先在「首页」扫描车机 LIGHTBOX MAX 中的绑定二维码，完成安全绑定后再使用远程灯语与场景控制。"
                    )
                    .auroraCard(cornerRadius: AuroraMetrics.radiusXL)
                }
            }
            .padding(.horizontal, AuroraMetrics.pagePadding)
            .padding(.top, 8)
            .padding(.bottom, isMatchedReady ? 96 : 28)
        }
        .background(AuroraBackdrop())
        .auroraAccent(AuroraFeature.lights.color)
        .searchable(text: $searchText, prompt: "搜索灯语名称或来源")
        .refreshable {
            guard store.boundVehicle != nil else { return }
            if control.phase.isReady {
                control.refreshLightLibrary()
            } else {
                store.connectVehicleControl()
            }
            try? await Task.sleep(nanoseconds: 500_000_000)
        }
        .safeAreaInset(edge: .bottom) {
            if isMatchedReady {
                floatingQuickControlDock
            }
        }
        .confirmationDialog(
            "确认在车机播放灯语？",
            isPresented: Binding(
                get: { confirmPlayItem != nil },
                set: { if !$0 { confirmPlayItem = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let item = confirmPlayItem {
                Button("确认播放「\(item.label)」") {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    control.playLightShow(item)
                    confirmPlayItem = nil
                }
            }
            Button("取消", role: .cancel) {
                confirmPlayItem = nil
            }
        } message: {
            Text("请确保车辆已停稳并挂 P 挡，播放前车机会自动复核授权与安全条件。")
        }
        .confirmationDialog(
            "确认切换车机内置灯效？",
            isPresented: Binding(
                get: { confirmBuiltin != nil },
                set: { if !$0 { confirmBuiltin = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let preset = confirmBuiltin {
                Button("应用「\(preset.label)」") {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    control.applyBuiltinLight(key: preset.key, label: preset.label)
                    confirmBuiltin = nil
                }
            }
            Button("取消", role: .cancel) { confirmBuiltin = nil }
        }
        .confirmationDialog("确认寻车播报？", isPresented: $confirmFindCar, titleVisibility: .visible) {
            Button("确认播报") {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                control.announceFindCar()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("车机将通过车外扬声器播报提示音，请注意周围环境与公共场所规定。")
        }
        .onAppear {
            if let vehicle = store.boundVehicle,
               control.phase == .idle,
               control.connectedBindingId != vehicle.bindingId {
                store.connectVehicleControl()
            }
        }
    }

    // MARK: - Bright Control Hero

    private func controlHeroCard(vehicle: BoundVehicle) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 12) {
                AuroraIconBadge(
                    systemImage: "sparkles",
                    colors: AuroraFeature.lights.badge,
                    size: 48
                )

                VStack(alignment: .leading, spacing: 3) {
                    Text(vehicle.vehicleName)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Text(control.statusDetail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 4)

                AuroraStatusPill(
                    text: control.phase.title,
                    tint: phaseColor,
                    pulsing: isMatchedReady
                )
            }

            if let feedback = control.lastFeedback {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: control.lastFeedbackIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(control.lastFeedbackIsError ? AuroraColor.warning : AuroraColor.success)
                        .padding(.top, 1)
                    Text(feedback)
                        .font(.caption)
                        .foregroundStyle(control.lastFeedbackIsError ? AuroraColor.warning : Color.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(10)
                .background(
                    (control.lastFeedbackIsError ? AuroraColor.warningTint : AuroraColor.successTint),
                    in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                )
            }

            HStack(spacing: 10) {
                if control.phase == .idle || isErrorPhase || (control.connectedBindingId != nil && control.connectedBindingId != vehicle.bindingId) {
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        store.connectVehicleControl()
                    } label: {
                        Label("连接车辆控制", systemImage: "bolt.horizontal.circle.fill")
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .primary))
                } else {
                    Button {
                        control.refreshLightLibrary()
                    } label: {
                        Label("刷新灯语库", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .primary, size: .compact))
                    .disabled(!isMatchedReady || control.pendingCommandLabel != nil)

                    Button {
                        control.syncVehicleStatus()
                    } label: {
                        Label("同步状态", systemImage: "arrow.triangle.2.circlepath")
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact, fullWidth: false))
                    .disabled(!isMatchedReady || control.pendingCommandLabel != nil)

                    Button {
                        control.disconnect()
                    } label: {
                        Text("断开")
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .danger, size: .compact, fullWidth: false))
                }
            }

            if isMatchedReady && hasExtraSceneControls {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        if control.capabilities.supports(capability: "lights.scene", action: "set_gaze") {
                            sceneActionChip("开启凝视", icon: "eye.fill", tint: AuroraFeature.lights.color) {
                                control.setGazeScene(enabled: true)
                            }
                            sceneActionChip("关闭凝视", icon: "eye.slash", tint: .secondary) {
                                control.setGazeScene(enabled: false)
                            }
                        }
                        if control.capabilities.supports(capability: "lights.scene", action: "clear") {
                            sceneActionChip("清除场景", icon: "xmark.circle", tint: .secondary) {
                                control.clearLightScene()
                            }
                        }
                        if control.capabilities.supports(capability: "wallpaper", action: "status") {
                            sceneActionChip("壁纸状态", icon: "photo.on.rectangle", tint: AuroraFeature.market.color) {
                                control.refreshWallpaperStatus()
                            }
                        }
                        if control.capabilities.supports(capability: "dashcam", action: "status") {
                            sceneActionChip("记录仪状态", icon: "video.badge.checkmark", tint: AuroraFeature.install.color) {
                                control.refreshDashcamRemoteStatus()
                            }
                        }
                        if control.capabilities.supports(capability: "dashcam", action: "start") {
                            sceneActionChip("开启记录仪", icon: "video.fill", tint: AuroraFeature.dashcam.color) {
                                control.startDashcamRemote()
                            }
                        }
                        if control.capabilities.supports(capability: "dashcam", action: "stop") {
                            sceneActionChip("停止记录仪", icon: "video.slash", tint: AuroraColor.warning) {
                                control.stopDashcamRemote()
                            }
                        }
                    }
                    .disabled(control.pendingCommandLabel != nil)
                }
            }
        }
        .padding(18)
        .auroraHeroCard()
    }

    private var hasExtraSceneControls: Bool {
        control.capabilities.supports(capability: "lights.scene", action: "clear")
            || control.capabilities.supports(capability: "lights.scene", action: "set_gaze")
            || control.capabilities.supports(capability: "wallpaper", action: "status")
            || control.capabilities.supports(capability: "dashcam", action: "status")
            || control.capabilities.supports(capability: "dashcam", action: "start")
    }

    private func sceneActionChip(_ title: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            Label(title, systemImage: icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(tint)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Color(.tertiarySystemFill), in: Capsule())
        }
        .buttonStyle(AuroraPressStyle(scale: 0.96))
    }

    // MARK: - Builtin Light Effects Carousel (Apple Home Scene Style)

    private var builtinLightsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            AuroraSectionHeader(
                title: "内置灯效",
                subtitle: "共 \(control.builtinLights.count) 款车机预设 · 自动校验配置版本"
            )
            .padding(.horizontal, 4)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Array(control.builtinLights.enumerated()), id: \.element.id) { pair in
                        let preset = pair.element
                        let badgeColors = builtinBadgeColors(at: pair.offset)
                        Button {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            confirmBuiltin = preset
                        } label: {
                            HStack(spacing: 10) {
                                AuroraIconBadge(
                                    systemImage: "lightbulb.led.fill",
                                    colors: badgeColors,
                                    size: 36
                                )
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(preset.label)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    Text("点击切换")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                            .auroraCard(cornerRadius: AuroraMetrics.radiusMD)
                        }
                        .buttonStyle(AuroraPressStyle(scale: 0.97))
                    }
                }
                .padding(.horizontal, 2)
                .padding(.vertical, 2)
            }
            .disabled(control.pendingCommandLabel != nil)
        }
    }

    private func builtinBadgeColors(at index: Int) -> [Color] {
        let palettes: [[Color]] = [
            AuroraFeature.lights.badge,
            AuroraFeature.apps.badge,
            AuroraFeature.market.badge,
            AuroraFeature.remote.badge
        ]
        return palettes[index % palettes.count]
    }

    // MARK: - Visual 2-Column Light Show Library Grid (Shortcuts Style)

    private func lightLibrarySection(vehicle: BoundVehicle) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            AuroraSectionHeader(
                title: "车机灯语库",
                subtitle: "共 \(filteredItems.count) 款 · 驻车 P 挡安全校验"
            )
            .padding(.horizontal, 4)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(typeOptions, id: \.self) { opt in
                        let selected = typeFilter == opt
                        let optTint = typeStyle(for: opt).color
                        Button {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            withAnimation(.easeInOut(duration: 0.18)) {
                                typeFilter = opt
                            }
                        } label: {
                            Text(opt)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(selected ? Color.white : Color.primary)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(
                                    selected ? optTint : Color(.secondarySystemGroupedBackground),
                                    in: Capsule()
                                )
                                .overlay(
                                    Capsule().stroke(selected ? Color.clear : AuroraColor.cardStroke, lineWidth: 0.5)
                                )
                        }
                        .buttonStyle(AuroraPressStyle(scale: 0.96))
                    }
                }
                .padding(.horizontal, 2)
            }

            if !control.phase.isReady && control.lightLibrary.isEmpty {
                AuroraEmptyState(
                    icon: "sparkles.tv",
                    title: "尚未读取灯语库",
                    message: "点击上方「连接车辆控制」即可读取车机灯语库。",
                    compact: true
                )
                .auroraCard()
            } else if filteredItems.isEmpty {
                AuroraEmptyState(
                    icon: "line.3.horizontal.decrease.circle",
                    title: control.lightLibrary.isEmpty ? "车机未返回灯语" : "没有匹配的灯语",
                    message: control.lightLibrary.isEmpty
                        ? "请确认车机 LIGHTBOX MAX 版本后点击「刷新灯语库」。"
                        : "当前筛选条件下没有灯语，换一个分类试试。",
                    compact: true
                )
                .auroraCard()
            } else {
                LazyVGrid(columns: gridColumns, spacing: 12) {
                    ForEach(filteredItems) { item in
                        let style = typeStyle(for: item.typeLabel)
                        let enabled = isMatchedReady && control.pendingCommandLabel == nil

                        VStack(alignment: .leading, spacing: 10) {
                            HStack(alignment: .top) {
                                AuroraIconBadge(
                                    systemImage: style.icon,
                                    colors: style.badge,
                                    size: 38
                                )
                                Spacer()
                                AuroraStatusPill(text: item.typeLabel, tint: style.color, showDot: false)
                            }

                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.label)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(2)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(item.sourceLabel)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }

                            Spacer(minLength: 0)

                            Button {
                                confirmPlayItem = item
                            } label: {
                                Label("点亮播放", systemImage: "play.fill")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(enabled ? style.color : Color.secondary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(
                                        (enabled ? style.color.opacity(0.13) : Color(.tertiarySystemFill)),
                                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    )
                            }
                            .buttonStyle(AuroraPressStyle(scale: 0.97))
                            .disabled(!enabled)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
                        .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
                    }
                }
            }

            Text("手机仅发送灯语编号，素材留在车机端；播放前车机会独立校验官方授权、P 挡与安全车速。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
        }
    }

    // MARK: - Scene Status

    private var sceneStatusSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            AuroraSectionHeader(title: "灯语与场景状态")
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                ForEach(Array(snapshotKeys.enumerated()), id: \.element) { pair in
                    let key = pair.element
                    let parts = key.split(separator: ".", maxSplits: 1).map(String.init)
                    let namespace = parts.count == 2 ? parts[0] : ""
                    let subKey = parts.count == 2 ? parts[1] : key

                    if pair.offset > 0 {
                        AuroraRowDivider()
                    }

                    AuroraInfoRow(
                        label: VehicleTelemetrySnapshot.friendlyMetricLabel(namespace: namespace, subKey: subKey),
                        value: VehicleTelemetrySnapshot.friendlyMetricValue(subKey: subKey, value: control.vehicleState[key] ?? "")
                    )
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        }
    }

    // MARK: - Floating Bottom Quick Control Dock

    private var floatingQuickControlDock: some View {
        HStack(spacing: 8) {
            if control.capabilities.supports(capability: "lights", action: "pause") {
                dockButton("暂停", icon: "pause.fill", tint: AuroraColor.warning) {
                    control.pauseLights()
                }
            }
            if control.capabilities.supports(capability: "lights", action: "resume") {
                dockButton("恢复", icon: "play.fill", tint: AuroraColor.success) {
                    control.resumeLights()
                }
            }
            dockButton("停止", icon: "stop.fill", tint: AuroraFeature.remote.color) {
                control.stopLightShow()
            }
            if control.capabilities.supports(capability: "lights", action: "stop_all") {
                dockButton("全停", icon: "power", tint: AuroraColor.danger) {
                    control.stopAllLights()
                }
            }
            if control.capabilities.supports(capability: "find_car", action: "announce") {
                dockButton("寻车", icon: "speaker.wave.2.fill", tint: AuroraFeature.install.color) {
                    confirmFindCar = true
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(AuroraColor.cardStroke, lineWidth: 0.5)
        )
        .shadow(color: Color.black.opacity(0.08), radius: 12, x: 0, y: 4)
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
        .disabled(control.pendingCommandLabel != nil)
    }

    private func dockButton(_ title: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.caption.weight(.bold))
                Text(title)
                    .font(.caption2.weight(.semibold))
            }
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(AuroraPressStyle(scale: 0.95))
    }

    private func typeStyle(for typeLabel: String) -> (icon: String, color: Color, badge: [Color]) {
        switch typeLabel {
        case "动态":
            return ("sparkles", AuroraFeature.lights.color, AuroraFeature.lights.badge)
        case "静态":
            return ("photo.artframe", AuroraFeature.apps.color, AuroraFeature.apps.badge)
        case "实时":
            return ("waveform.path.ecg", AuroraFeature.vehicle.color, AuroraFeature.vehicle.badge)
        case "爆闪":
            return ("bolt.fill", AuroraFeature.remote.color, AuroraFeature.remote.badge)
        default:
            return ("lightbulb.led.fill", AuroraFeature.lights.color, AuroraFeature.lights.badge)
        }
    }

    /// Explicit whitelist for light/wallpaper/find-car/dashcam status only; all vehicle telemetry lives in VehicleInfoView.
    private var snapshotKeys: [String] {
        let allowedPrefixes = ["lights.", "wallpaper.", "find_car.", "dashcam."]
        return control.vehicleState.keys
            .filter { key in
                let lk = key.lowercased()
                guard allowedPrefixes.contains(where: { lk.hasPrefix($0) }) else { return false }
                let val = control.vehicleState[key]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                guard !val.isEmpty else { return false }
                if lk.hasPrefix("lights.scenes.") && (val == "0" || val.lowercased() == "false") {
                    return false
                }
                let leaf = lk.split(separator: ".").last.map(String.init) ?? lk
                return !["available", "supported", "revision", "configrevision", "config_revision", "t", "read_only"].contains(leaf)
            }
            .sorted()
            .prefix(24)
            .map { $0 }
    }

    private var isErrorPhase: Bool {
        if case .error = control.phase { return true }
        return false
    }

    private var phaseColor: Color {
        switch control.phase {
        case .idle: return Color.secondary
        case .connecting, .waitingCar: return AuroraColor.warning
        case .ready: return AuroraColor.success
        case .error: return AuroraColor.danger
        }
    }
}
