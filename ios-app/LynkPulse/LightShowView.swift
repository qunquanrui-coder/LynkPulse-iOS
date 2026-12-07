import SwiftUI
import UIKit

struct LightShowView: View {
    @ObservedObject var store: AppSessionStore
    @ObservedObject var control: VehicleControlClient

    @Environment(\.colorScheme) private var scheme

    @State private var selectedSlot: LightSceneSlot?
    @State private var searchText: String = ""
    @State private var selectedSourceFilter: String = "all"
    @State private var showLibrarySection: Bool = false

    private var isMatchedReady: Bool {
        guard let vehicle = store.boundVehicle else { return false }
        return control.phase.isReady && control.connectedBindingId == vehicle.bindingId
    }

    private var playableLibrary: [LightLibraryItem] {
        control.lightLibrary.filter { !$0.isGazeStyle }
    }

    private var filteredLibrary: [LightLibraryItem] {
        playableLibrary.filter { item in
            let matchesSource: Bool
            switch selectedSourceFilter {
            case "all": matchesSource = true
            case "factory": matchesSource = item.isFactory || item.source == "factory"
            default: matchesSource = !item.isFactory && item.source == selectedSourceFilter
            }
            guard matchesSource else { return false }
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            if query.isEmpty { return true }
            return item.label.localizedCaseInsensitiveContains(query)
                || item.key.localizedCaseInsensitiveContains(query)
                || item.sourceLabel.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if store.boundVehicle != nil {
                    statusControlCard
                    tenScenesSection
                    carLibrarySection
                } else {
                    AuroraEmptyState(
                        icon: "bolt.slash",
                        title: "尚未绑定车辆",
                        message: "请先在「首页」扫描车机端绑定二维码，绑定后即可查看与配置全部 10 项灯语场景。"
                    )
                    .auroraCard(cornerRadius: AuroraMetrics.radiusXL)
                }
            }
            .auroraPageContainer(topPadding: 10, bottomPadding: 28)
        }
        .background(AuroraBackdrop())
        .auroraAccent(AuroraColor.brand)
        .onAppear {
            if let vehicle = store.boundVehicle {
                control.loadCachedTelemetry(for: vehicle.bindingId)
                if control.phase == .idle {
                    store.connectVehicleControl()
                }
            }
        }
        .refreshable {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            if isMatchedReady {
                control.syncVehicleStatus()
            } else if store.boundVehicle != nil {
                store.connectVehicleControl()
            }
            try? await Task.sleep(nanoseconds: 500_000_000)
        }
        .sheet(item: $selectedSlot) { slot in
            LightSceneEditorSheet(
                slot: slot,
                control: control,
                isMatchedReady: isMatchedReady,
                onConnect: { store.connectVehicleControl() }
            )
        }
    }

    // MARK: - Top Status & Quick Action Bar

    private var statusControlCard: some View {
        let scenes = control.lightScenes
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                WarmIconTile(
                    systemImage: scenes.active ? "bolt.fill" : "sparkles",
                    tint: AuroraColor.brand,
                    size: 44
                )

                VStack(alignment: .leading, spacing: 3) {
                    Text(scenes.activeLabel ?? store.displayVehicleName)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(control.statusDetail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 6)

                AuroraStatusPill(
                    text: control.phase.title,
                    tint: phaseTint,
                    pulsing: isMatchedReady
                )
            }

            if let feedback = control.lastFeedback {
                let isSafety = control.isParkingSafetyRejection
                let bannerTint = isSafety
                    ? AuroraColor.warning
                    : (control.lastFeedbackIsError ? AuroraColor.danger : AuroraColor.success)
                let bannerBg = isSafety
                    ? AuroraColor.warningTint
                    : (control.lastFeedbackIsError ? AuroraColor.dangerTint : AuroraColor.successTint)
                let bannerIcon = isSafety
                    ? "exclamationmark.shield.fill"
                    : (control.lastFeedbackIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")

                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: bannerIcon)
                        .font(.caption)
                        .foregroundStyle(bannerTint)
                        .padding(.top, 1)
                    VStack(alignment: .leading, spacing: 2) {
                        if isSafety {
                            Text("行车安全限制")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(bannerTint)
                        }
                        Text(feedback)
                            .font(.caption)
                            .foregroundStyle(isSafety || control.lastFeedbackIsError ? bannerTint : Color.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(11)
                .background(bannerBg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            if !isMatchedReady {
                Button {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    store.connectVehicleControl()
                } label: {
                    HStack(spacing: 6) {
                        if control.phase == .connecting {
                            ProgressView()
                                .tint(.white)
                                .controlSize(.small)
                        } else {
                            Image(systemName: "antenna.radiowaves.left.and.right")
                        }
                        Text(control.phase == .connecting ? "连接车辆控制通道…" : "连接车辆同步灯语配置")
                    }
                }
                .buttonStyle(AuroraButtonStyle(kind: .primary))
                .disabled(control.phase == .connecting)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        quickActionChip("同步配置", icon: "arrow.clockwise", tint: AuroraColor.brand) {
                            control.syncVehicleStatus()
                        }
                        if control.capabilities.supports(capability: "lights", action: "pause") {
                            quickActionChip("暂停", icon: "pause.fill", tint: AuroraColor.warning) {
                                control.pauseLights()
                            }
                        }
                        if control.capabilities.supports(capability: "lights", action: "resume") {
                            quickActionChip("恢复", icon: "play.fill", tint: AuroraColor.success) {
                                control.resumeLights()
                            }
                        }
                        if control.capabilities.supports(capability: "lights", action: "stop_all") {
                            quickActionChip("停止全部", icon: "stop.fill", tint: AuroraColor.danger) {
                                control.stopAllLights()
                            }
                        }
                    }
                    .disabled(control.pendingCommandLabel != nil)
                }
            }
        }
        .padding(16)
        .auroraHeroCard(cornerRadius: AuroraMetrics.radiusLG)
    }

    private func quickActionChip(_ title: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            Label(title, systemImage: icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(tint)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(AuroraSurface.warmTint(scheme), in: Capsule())
        }
        .buttonStyle(AuroraPressStyle(scale: 0.96))
    }

    // MARK: - 10 Light Scene Slots

    private var tenScenesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("选择场景后查看或修改配置")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("全部 \(LightSceneSlot.allCases.count) 项")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 2)

            VStack(spacing: 10) {
                ForEach(LightSceneSlot.allCases) { slot in
                    sceneRowCard(slot: slot)
                }
            }
        }
    }

    private func sceneRowCard(slot: LightSceneSlot) -> some View {
        let subtitle = control.lightScenes.subtitle(for: slot, library: control.lightLibrary)
        let isActiveScene = control.lightScenes.activeSceneKey?.lowercased() == slot.rawValue

        return Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            selectedSlot = slot
        } label: {
            HStack(spacing: 14) {
                WarmIconTile(
                    systemImage: slot.systemImage,
                    tint: AuroraColor.brand,
                    size: 42
                )

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(slot.title)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.primary)
                        if isActiveScene {
                            Text("生效中")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(AuroraColor.success)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(AuroraColor.successTint, in: Capsule())
                        }
                    }

                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color(.tertiaryLabel))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .auroraCard(
                cornerRadius: AuroraMetrics.radiusLG,
                accent: isActiveScene ? AuroraColor.brand : nil
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(AuroraPressStyle(scale: 0.985))
    }

    // MARK: - Car Light Library Section

    private var carLibrarySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                withAnimation(AuroraMotion.gentle) {
                    showLibrarySection.toggle()
                }
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("车机灯语库")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.primary)
                        Text("共 \(playableLibrary.count) 项可点播灯语（注视样式已归入「注视灯语」）")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: showLibrarySection ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 2)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showLibrarySection {
                VStack(spacing: 12) {
                    HStack(spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: "magnifyingglass")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            TextField("搜索灯语名称或来源…", text: $searchText)
                                .font(.subheadline)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(AuroraSurface.card(scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(AuroraColor.cardStroke, lineWidth: AuroraStroke.hairline))

                        if isMatchedReady && control.capabilities.supports(capability: "lights.library", action: "catalog") {
                            Button {
                                control.refreshLightLibrary()
                            } label: {
                                Image(systemName: "arrow.clockwise")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(AuroraColor.brand)
                                    .frame(width: 38, height: 38)
                                    .background(AuroraSurface.card(scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(AuroraColor.cardStroke, lineWidth: AuroraStroke.hairline))
                                    .frame(minWidth: 44, minHeight: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(AuroraPressStyle(scale: 0.94))
                            .accessibilityLabel("刷新灯语库")
                        }
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            sourceFilterPill("全部", id: "all")
                            sourceFilterPill("原厂", id: "factory")
                            sourceFilterPill("系统自带", id: "builtin")
                            sourceFilterPill("灯语市场", id: "market")
                            sourceFilterPill("AI 创作", id: "ai")
                            sourceFilterPill("本地导入", id: "import")
                        }
                    }

                    if filteredLibrary.isEmpty {
                        AuroraEmptyState(
                            icon: "sparkles",
                            title: playableLibrary.isEmpty ? "暂无车机灯语库" : "无匹配灯语",
                            message: playableLibrary.isEmpty ? "连接车辆后会自动同步车机灯语库目录。" : "试试换个关键词或来源筛选。",
                            compact: true
                        )
                        .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
                    } else {
                        LazyVGrid(
                            columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                            spacing: 10
                        ) {
                            ForEach(filteredLibrary) { item in
                                Button {
                                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                                    control.playLightShow(item)
                                } label: {
                                    VStack(alignment: .leading, spacing: 8) {
                                        HStack {
                                            Text(item.sourceLabel)
                                                .font(.caption2.weight(.semibold))
                                                .foregroundStyle(AuroraColor.brand)
                                                .padding(.horizontal, 7)
                                                .padding(.vertical, 3)
                                                .background(AuroraColor.brandTint, in: Capsule())
                                            Spacer()
                                            Text(item.typeLabel)
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }
                                        Text(item.label)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(12)
                                    .auroraCard(cornerRadius: AuroraMetrics.radiusMD)
                                }
                                .buttonStyle(AuroraPressStyle(scale: 0.97))
                                .disabled(!isMatchedReady || control.pendingCommandLabel != nil)
                            }
                        }
                    }
                }
            }
        }
    }

    private func sourceFilterPill(_ title: String, id: String) -> some View {
        let active = selectedSourceFilter == id
        return Button {
            selectedSourceFilter = id
        } label: {
            Text(title)
                .font(.caption.weight(active ? .semibold : .medium))
                .foregroundStyle(active ? Color.white : Color.primary)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    Capsule().fill(active ? AuroraColor.brand : AuroraSurface.card(scheme))
                )
                .overlay(
                    Capsule().stroke(active ? Color.clear : AuroraColor.cardStroke, lineWidth: AuroraStroke.hairline)
                )
        }
        .buttonStyle(AuroraPressStyle(scale: 0.96))
    }

    private var phaseTint: Color {
        switch control.phase {
        case .idle: return Color.secondary
        case .connecting, .waitingCar: return AuroraColor.warning
        case .ready: return AuroraColor.success
        case .error: return AuroraColor.danger
        }
    }
}

// MARK: - Single Scene Configuration Sheet

private struct LightSceneEditorSheet: View {
    let slot: LightSceneSlot
    @ObservedObject var control: VehicleControlClient
    let isMatchedReady: Bool
    let onConnect: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @State private var selectedSide: LightDisplaySide = .both
    @State private var gazePark: Bool = false
    @State private var gazeAutoHold: Bool = false
    @State private var gazeStyle: String = "gaze_blade"
    @State private var libraryQuery: String = ""
    @State private var showClearConfirm: Bool = false

    private var slotState: LightSceneSlotState {
        control.lightScenes.state(for: slot)
    }

    private var availableGazeStyles: [GazeStyleOption] {
        GazeStyleOption.mergedOptions(
            from: control.lightLibrary,
            currentStyle: control.lightScenes.gaze.style
        )
    }

    private var matchedLibraryItems: [LightLibraryItem] {
        let base = control.lightLibrary.filter { !$0.isGazeStyle }
        let q = libraryQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return base }
        return base.filter {
            $0.label.localizedCaseInsensitiveContains(q) || $0.key.localizedCaseInsensitiveContains(q)
        }
    }

    private func labelForBuiltinKey(_ key: String) -> String {
        if let catalogMatch = control.builtinLights.first(where: { $0.key == key }) {
            return catalogMatch.label
        }
        return LightSceneSlot.defaultBuiltinLabel(for: key)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    currentStatusCard

                    if let feedback = control.lastFeedback {
                        let isSafety = control.isParkingSafetyRejection
                        let tint = isSafety
                            ? AuroraColor.warning
                            : (control.lastFeedbackIsError ? AuroraColor.danger : AuroraColor.success)
                        let bg = isSafety
                            ? AuroraColor.warningTint
                            : (control.lastFeedbackIsError ? AuroraColor.dangerTint : AuroraColor.successTint)
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: isSafety ? "exclamationmark.shield.fill" : (control.lastFeedbackIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill"))
                                .foregroundStyle(tint)
                                .font(.caption)
                                .padding(.top, 2)
                            Text(feedback)
                                .font(.caption)
                                .foregroundStyle(tint)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(12)
                        .background(bg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    if !isMatchedReady {
                        Button {
                            onConnect()
                        } label: {
                            Label("连接车辆以修改此场景", systemImage: "antenna.radiowaves.left.and.right")
                        }
                        .buttonStyle(AuroraButtonStyle(kind: .primary))
                    }

                    if slot.isGaze {
                        gazeEditorSection
                    } else if slot.supportsBuiltinApply {
                        builtinEditorSection
                    } else {
                        libraryOnlySection
                    }

                    if !slot.isGaze && control.capabilities.supports(capability: "lights.scene", action: "clear") {
                        Button(role: .destructive) {
                            showClearConfirm = true
                        } label: {
                            Label("清除「\(slot.title)」当前配置", systemImage: "trash")
                        }
                        .buttonStyle(AuroraButtonStyle(kind: .danger))
                        .disabled(!isMatchedReady || control.pendingCommandLabel != nil)
                    }
                }
                .auroraPageContainer(topPadding: 12, bottomPadding: 28)
            }
            .background(AuroraBackdrop())
            .auroraAccent(AuroraColor.brand)
            .navigationTitle(slot.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
            .onAppear {
                if slot.isGaze {
                    gazePark = control.lightScenes.gaze.park
                    gazeAutoHold = control.lightScenes.gaze.autohold
                    let normalized = GazeStyleOption.normalizeStyleKey(control.lightScenes.gaze.style)
                    gazeStyle = normalized.isEmpty ? "gaze_blade" : normalized
                }
            }
            .confirmationDialog(
                "确认清除「\(slot.title)」配置？",
                isPresented: $showClearConfirm,
                titleVisibility: .visible
            ) {
                Button("确认清除", role: .destructive) {
                    control.clearLightScene(scene: slot)
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("确认后将清除车机端该场景的已保存配置。")
            }
        }
    }

    // MARK: - Current Config Summary

    private var currentStatusCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                WarmIconTile(systemImage: slot.systemImage, tint: AuroraColor.brand, size: 42)
                VStack(alignment: .leading, spacing: 3) {
                    Text(slot.title)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.primary)
                    Text(slot.defaultSubtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            AuroraRowDivider()

            if slot.isGaze {
                AuroraInfoRow(label: "当前状态", value: control.lightScenes.gaze.formattedSummary(using: control.lightLibrary))
                if let style = control.lightScenes.gaze.style, !style.isEmpty {
                    AuroraRowDivider()
                    AuroraInfoRow(label: "样式标识", value: GazeStyleOption.normalizeStyleKey(style))
                }
            } else {
                AuroraInfoRow(label: "当前配置", value: slotState.displaySummary)
                if let front = slotState.frontLabel, !front.isEmpty {
                    AuroraRowDivider()
                    AuroraInfoRow(label: "前屏灯语", value: front)
                }
                if let rear = slotState.rearLabel, !rear.isEmpty {
                    AuroraRowDivider()
                    AuroraInfoRow(label: "后屏灯语", value: rear)
                }
            }
        }
        .padding(16)
        .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
    }

    // MARK: - Built-in Editor (7 Scenes)

    private var builtinEditorSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                Text("生效屏幕")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)

                Picker("生效屏幕", selection: $selectedSide) {
                    ForEach(LightDisplaySide.allCases) { side in
                        Text(side.title).tag(side)
                    }
                }
                .pickerStyle(.segmented)
            }
            .padding(16)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("可用内置灯效")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Spacer()
                    Text("\(slot.builtinWhitelistKeys.count) 项")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                VStack(spacing: 8) {
                    ForEach(slot.builtinWhitelistKeys, id: \.self) { key in
                        let title = labelForBuiltinKey(key)
                        Button {
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            control.applyBuiltinLight(scene: slot, key: key, side: selectedSide, label: title)
                        } label: {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    Text("\(selectedSide.title)")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text("立即应用")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(AuroraColor.brand)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(AuroraColor.brandTint, in: Capsule())
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .background(AuroraSurface.warmTint(scheme), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(AuroraPressStyle(scale: 0.98))
                        .disabled(!isMatchedReady || control.pendingCommandLabel != nil)
                    }
                }

                Text("提示：点击应用会立即写入并切换播放当前灯效（若正在播放其他灯语将被替换）；更换时请保持车辆停稳并挂入 P 挡。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }
            .padding(16)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        }
    }

    // MARK: - Nested Gaze Editor (7 Built-ins + Installed Market Gaze Styles)

    private var gazeEditorSection: some View {
        let bothDisabled = !gazePark && !gazeAutoHold
        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 12) {
                Text("触发时机（可分别启用）")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)

                Toggle("P 挡驻车时启用", isOn: $gazePark)
                    .font(.subheadline)
                AuroraRowDivider()
                Toggle("AUTO HOLD 时启用", isOn: $gazeAutoHold)
                    .font(.subheadline)

                if bothDisabled {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(AuroraColor.warning)
                            .padding(.top, 1)
                        Text("两个触发时机均已关闭，保存后将立即停用正在播放的注视灯语。")
                            .font(.caption)
                            .foregroundStyle(AuroraColor.warning)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(10)
                    .background(AuroraColor.warningTint, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
            .padding(16)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("注视灯语样式")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Spacer()
                    if isMatchedReady && control.capabilities.supports(capability: "lights.library", action: "catalog") {
                        Button {
                            control.refreshLightLibrary()
                        } label: {
                            Label("同步市场样式", systemImage: "arrow.clockwise")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AuroraColor.brand)
                        }
                    }
                }

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(availableGazeStyles) { opt in
                        let selected = gazeStyle == opt.id
                        Button {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            gazeStyle = opt.id
                        } label: {
                            HStack(spacing: 6) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(opt.label)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(selected ? AuroraColor.brand : Color.primary)
                                        .lineLimit(1)
                                    Text(opt.sourceTag)
                                        .font(.system(size: 10))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 2)
                                if selected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.caption)
                                        .foregroundStyle(AuroraColor.brand)
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(selected ? AuroraSurface.heroHighlight(scheme) : AuroraSurface.warmTint(scheme))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(selected ? AuroraColor.goldStroke : Color.clear, lineWidth: 1)
                            )
                        }
                        .buttonStyle(AuroraPressStyle(scale: 0.97))
                    }
                }

                Text("包含 7 款原厂内置注视样式与车机已安装的市场注视样式。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(16)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)

            Button {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                control.setGazeScene(park: gazePark, autohold: gazeAutoHold, style: gazeStyle)
            } label: {
                Text(bothDisabled ? "保存并停用注视灯语" : "保存注视灯语设置")
            }
            .buttonStyle(AuroraButtonStyle(kind: bothDisabled ? .danger : .primary))
            .disabled(!isMatchedReady || control.pendingCommandLabel != nil)
        }
    }

    // MARK: - Library-Only Safety Scenes (`reverse` & `emergency`)

    private var libraryOnlySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "info.circle.fill")
                    .foregroundStyle(AuroraColor.brand)
                    .font(.caption)
                    .padding(.top, 2)
                Text("「\(slot.title)」属于安全优先场景，请直接从下方车机灯语库中选择条目播放。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .background(AuroraSurface.heroHighlight(scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("搜索车机灯语库…", text: $libraryQuery)
                    .font(.subheadline)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(AuroraSurface.card(scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(AuroraColor.cardStroke, lineWidth: AuroraStroke.hairline))

            if matchedLibraryItems.isEmpty {
                AuroraEmptyState(
                    icon: "sparkles",
                    title: "暂无可播放灯语",
                    message: "连接车机后点击同步即可拉取车机灯语库。",
                    actionTitle: isMatchedReady ? "刷新灯语库" : nil,
                    action: isMatchedReady ? { control.refreshLightLibrary() } : nil,
                    compact: true
                )
                .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
            } else {
                VStack(spacing: 8) {
                    ForEach(matchedLibraryItems.prefix(30)) { item in
                        Button {
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            control.playLightShow(item)
                        } label: {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.label)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Text("\(item.sourceLabel) · \(item.typeLabel)")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text("播放")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(AuroraColor.brand)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(AuroraColor.brandTint, in: Capsule())
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .auroraCard(cornerRadius: AuroraMetrics.radiusMD)
                        }
                        .buttonStyle(AuroraPressStyle(scale: 0.98))
                        .disabled(!isMatchedReady || control.pendingCommandLabel != nil)
                    }
                }
            }
        }
    }
}
