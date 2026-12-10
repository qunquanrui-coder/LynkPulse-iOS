import Charts
import Photos
import SwiftUI
import UIKit

private enum VehicleDetailCategory: String, CaseIterable, Identifiable {
    case overview = "总览"
    case chassis = "底盘"
    case powertrain = "动力"
    case energy = "能耗"
    case health = "健康"
    case wallpaper = "壁纸"

    var id: String { rawValue }
}

struct VehicleInfoView: View {
    @ObservedObject var store: AppSessionStore
    @ObservedObject var control: VehicleControlClient
    var onNavigate: ((AppDestination) -> Void)? = nil

    @AppStorage("car_line_art_color") private var lineArtColorRaw: String = CarLineArtColor.classicOrange.rawValue
    @AppStorage("vehicle_show_all_telemetry_fields") private var showAllTelemetryFields = false
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var searchText = ""
    @State private var selectedCategory: VehicleDetailCategory = .overview
    @State private var autoRefreshEnabled = false
    @State private var showEngineeringSection = false
    @State private var copiedRawHint = false
    @State private var showThresholdSheet = false
    @State private var showPosterSheet = false
    @State private var selectedTrendTab = 0
    @State private var scrubbedDay: String? = nil
    @State private var ringsAppeared = false

    private var lineArtColor: CarLineArtColor {
        CarLineArtColor.load(raw: lineArtColorRaw)
    }

    private var activeTelemetry: VehicleTelemetrySnapshot {
        if showAllTelemetryFields && !control.vehicleState.isEmpty {
            return VehicleTelemetrySnapshot.parse(from: control.vehicleState, includeAllFields: true)
        }
        return control.vehicleTelemetry
    }

    private static let timeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "yyyy/M/d HH:mm"
        return df
    }()

    private static let relativeFormatter: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.locale = Locale(identifier: "zh_Hans_CN")
        f.unitsStyle = .short
        return f
    }()

    private var isSearching: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var displayedPrimarySections: [VehicleTelemetrySection] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return control.vehicleTelemetry.primarySections }
        return control.vehicleTelemetry.sections.compactMap { section in
            if section.title.localizedCaseInsensitiveContains(q) {
                return section
            }
            let matched = section.metrics.filter {
                $0.label.localizedCaseInsensitiveContains(q)
                    || $0.value.localizedCaseInsensitiveContains(q)
                    || $0.rawKey.localizedCaseInsensitiveContains(q)
            }
            guard !matched.isEmpty else { return nil }
            return VehicleTelemetrySection(id: section.id, title: section.title, systemImage: section.systemImage, metrics: matched)
        }
    }

    private var engineeringMetricCount: Int {
        control.vehicleTelemetry.engineeringSections.reduce(0) { $0 + $1.metrics.count }
    }

    private var activeAlerts: [VehicleTelemetryAlertItem] {
        control.alertThresholds.evaluateAlerts(
            metrics: control.telemetryMetrics,
            tires: control.vehicleTelemetry.tires
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AuroraMetrics.pageSpacing) {
                if let vehicle = store.boundVehicle {
                    warmStatusTopHeader(vehicle: vehicle)

                    if !control.vehicleTelemetry.isEmpty {
                        if !isSearching {
                            if !activeAlerts.isEmpty {
                                activeAlertsCard(alerts: activeAlerts)
                            }

                            todayEnergyRingsCard(
                                snapshot: control.vehicleTelemetry,
                                metrics: control.telemetryMetrics
                            )

                            threeCompactKpiRow(
                                snapshot: control.vehicleTelemetry,
                                metrics: control.telemetryMetrics
                            )

                            vehicleOverviewTireCard(
                                snapshot: control.vehicleTelemetry,
                                tires: control.vehicleTelemetry.tires,
                                metrics: control.telemetryMetrics
                            )

                            categoryPillBar

                            categoryContentSection
                        } else {
                            ForEach(Array(displayedPrimarySections.enumerated()), id: \.element.id) { pair in
                                primaryMetricsSection(pair.element, index: pair.offset)
                            }
                        }
                    } else {
                        waitingTelemetryCard
                    }
                } else {
                    unboundVehicleCard
                }
            }
            .auroraPageContainer(topPadding: 14, bottomPadding: 28)
        }
        .background(AuroraBackdrop())
        .auroraAccent(AuroraColor.brand)
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showThresholdSheet) {
            VehicleAlertThresholdSheet(thresholds: $control.alertThresholds)
        }
        .sheet(isPresented: $showPosterSheet) {
            if store.boundVehicle != nil {
                VehiclePosterPreviewSheet(
                    vehicleName: store.displayVehicleName,
                    lineArtColor: lineArtColor,
                    snapshot: control.vehicleTelemetry,
                    metrics: control.telemetryMetrics,
                    thresholds: control.alertThresholds,
                    updatedAt: control.lastVehicleInfoUpdatedAt ?? Date()
                )
            }
        }
        .refreshable {
            guard let vehicle = store.boundVehicle else { return }
            AuroraHaptics.tap()
            if control.phase.isReady && control.connectedBindingId == vehicle.bindingId {
                control.requestVehicleInfoStatus()
            } else {
                store.connectVehicleControl()
            }
            try? await Task.sleep(nanoseconds: 600_000_000)
        }
        .onChange(of: selectedTrendTab) { _ in
            scrubbedDay = nil
        }
        .onAppear {
            copiedRawHint = false
            if let vehicle = store.boundVehicle {
                control.loadCachedTelemetry(for: vehicle.bindingId)
                if control.phase == .idle {
                    store.connectVehicleControl()
                } else if control.phase.isReady && (control.vehicleTelemetry.isEmpty || control.isShowingCachedTelemetry) {
                    control.requestVehicleInfoStatus()
                }
            }
        }
        .task(id: autoRefreshEnabled) {
            guard autoRefreshEnabled else { return }
            while !Task.isCancelled && autoRefreshEnabled {
                try? await Task.sleep(nanoseconds: 15_000_000_000)
                guard !Task.isCancelled, autoRefreshEnabled else { break }
                if let vehicle = store.boundVehicle,
                   control.phase.isReady,
                   control.connectedBindingId == vehicle.bindingId,
                   control.pendingCommandLabel == nil {
                    control.requestVehicleInfoStatus()
                }
            }
        }
    }

    // MARK: - Warm Luxury Vehicle Status Sections (v6)

    private func warmStatusTopHeader(vehicle: BoundVehicle) -> some View {
        let isMatchedReady = control.phase.isReady && control.connectedBindingId == vehicle.bindingId
        let sourceTag = control.isShowingCachedTelemetry ? "缓存数据" : (isMatchedReady ? "实时数据" : "待同步")
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))

        return VStack(alignment: .leading, spacing: 6) {
            layout {
                VStack(alignment: .leading, spacing: 3) {
                    AuroraPageHeading(title: "车辆状态", subtitle: "\(sourceTag) · \(store.displayVehicleName)")
                    if let updated = control.lastVehicleInfoUpdatedAt {
                        Text("上次同步 \(Self.timeFormatter.string(from: updated))")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 2) {
                    if !control.vehicleTelemetry.isEmpty {
                        AuroraCircleIconButton(
                            symbol: .share,
                            accessibilityLabel: "生成车况分享海报"
                        ) {
                            showPosterSheet = true
                        }
                    }

                    Button {
                        AuroraHaptics.tap()
                        showThresholdSheet = true
                    } label: {
                        ZStack(alignment: .topTrailing) {
                            Image(aurora: .alertThreshold, selected: !activeAlerts.isEmpty)
                                .symbolRenderingMode(.hierarchical)
                                .font(.callout.weight(.medium))
                                .foregroundStyle(activeAlerts.isEmpty ? AuroraColor.brand : AuroraColor.warning)
                                .frame(width: 38, height: 38)
                                .background(AuroraSurface.card(scheme), in: Circle())
                                .overlay(
                                    Circle().stroke(
                                        AuroraColor.goldStroke.opacity(scheme == .dark ? 0.42 : 0.52),
                                        lineWidth: AuroraStroke.hairline
                                    )
                                )
                                .auroraShadow(.raised)
                            if !activeAlerts.isEmpty {
                                Circle()
                                    .fill(AuroraColor.danger)
                                    .frame(width: 8, height: 8)
                                    .offset(x: -1, y: 1)
                            }
                        }
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(AuroraPressStyle(scale: 0.93))
                    .accessibilityLabel("车况提醒阈值")

                    Button {
                        AuroraHaptics.firm()
                        if isMatchedReady {
                            control.requestVehicleInfoStatus()
                            if control.canQueryWallpaperStatus {
                                control.refreshWallpaperStatus()
                            }
                        } else {
                            store.connectVehicleControl()
                        }
                    } label: {
                        AuroraRefreshGlyph(
                            isSpinning: control.pendingCommandLabel != nil || control.phase == .connecting,
                            size: 15
                        )
                        .foregroundStyle(scheme == .dark ? AuroraColor.brand : Color.primary)
                        .frame(width: 38, height: 38)
                        .background(AuroraSurface.card(scheme), in: Circle())
                        .overlay(
                            Circle().stroke(
                                AuroraColor.goldStroke.opacity(scheme == .dark ? 0.42 : 0.52),
                                lineWidth: AuroraStroke.hairline
                            )
                        )
                        .auroraShadow(.raised)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(AuroraPressStyle(scale: 0.93))
                    .disabled(control.pendingCommandLabel != nil)
                    .accessibilityLabel("刷新车辆状态")
                }
            }

            if let feedback = control.lastFeedback, control.lastFeedbackIsError {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(AuroraColor.danger)
                        .padding(.top, 1)
                    Text(feedback)
                        .font(.caption)
                        .foregroundStyle(AuroraColor.danger)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 4)
            }
        }
    }

    private func todayEnergyRingsCard(
        snapshot: VehicleTelemetrySnapshot,
        metrics: VehicleTelemetryNumericMetrics
    ) -> some View {
        let socProgress = min(1.0, max(0.0, (metrics.batterySocPct ?? 0) / 100.0))
        let fuelProgress = min(1.0, max(0.0, (metrics.fuelPct ?? 0) / 100.0))
        let socDisplay = metrics.batterySocPct.map { "\(Int($0.rounded()))%" } ?? (snapshot.batteryPercent ?? "--")
        let fuelDisplay = metrics.fuelPct.map { "\(Int($0.rounded()))%" } ?? (snapshot.fuelLevel ?? "--")

        return VStack(alignment: .leading, spacing: 18) {
            Text("今日能量")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            HStack(alignment: .center, spacing: 8) {
                energyRingGauge(
                    progress: socProgress,
                    valueText: socDisplay,
                    label: "电量",
                    tint: AuroraColor.success
                )

                VStack(spacing: 4) {
                    Text("综合续航")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    AuroraValueText(
                        raw: snapshot.totalRangeKm ?? snapshot.evRangeKm ?? "--",
                        style: .large,
                        showsDetail: false,
                        alignment: .center
                    )
                }
                .frame(maxWidth: .infinity)

                energyRingGauge(
                    progress: fuelProgress,
                    valueText: fuelDisplay,
                    label: "油量",
                    tint: AuroraColor.warning
                )
            }

            HStack(spacing: 10) {
                energySplitPill(label: "纯电", value: snapshot.evRangeKm ?? "--", dotColor: AuroraColor.success)
                energySplitPill(label: "燃油", value: snapshot.fuelRangeKm ?? "--", dotColor: AuroraColor.warning)
            }
        }
        .padding(18)
        .auroraHeroCard(cornerRadius: AuroraMetrics.radiusXL)
        .onAppear {
            if reduceMotion {
                ringsAppeared = true
            } else {
                withAnimation(.easeOut(duration: 0.6)) {
                    ringsAppeared = true
                }
            }
        }
    }

    private func energyRingGauge(progress: Double, valueText: String, label: String, tint: Color) -> some View {
        let shown = ringsAppeared ? progress : 0
        let ringSize: CGFloat = 82
        let lineWidth: CGFloat = 9
        let radius = (ringSize - lineWidth) / 2
        let endAngle = Angle.degrees(-90 + shown * 360)
        return ZStack {
            Circle()
                .stroke(AuroraSurface.warmTint(scheme), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: CGFloat(shown))
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if shown > 0.03 {
                Circle()
                    .fill(Color.white.opacity(0.92))
                    .frame(width: 4, height: 4)
                    .offset(
                        x: cos(CGFloat(endAngle.radians)) * radius,
                        y: sin(CGFloat(endAngle.radians)) * radius
                    )
            }
            VStack(spacing: 1) {
                AuroraValueText(raw: valueText, style: .small, showsDetail: false, alignment: .center)
                Text(label)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8)
        }
        .frame(width: ringSize, height: ringSize)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(valueText)
    }

    private func energySplitPill(label: String, value: String, dotColor: Color) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(dotColor)
                .frame(width: 6, height: 6)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer(minLength: 4)
            AuroraValueText(raw: value, style: .small, showsDetail: false, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(AuroraSurface.warmTint(scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func threeCompactKpiRow(
        snapshot: VehicleTelemetrySnapshot,
        metrics: VehicleTelemetryNumericMetrics
    ) -> some View {
        let lvAlert = control.alertThresholds.isLowVoltageAlert(metrics.lowVoltageV)
        return HStack(spacing: 10) {
            compactKpiTile(
                title: "12V 电池",
                rawValue: snapshot.lowVoltageV ?? "--",
                isAlert: lvAlert
            )
            compactKpiTile(
                title: "车内温度",
                rawValue: snapshot.cabinTemp ?? "--",
                isAlert: false
            )
            compactKpiTile(
                title: "总里程",
                rawValue: snapshot.odometerKm ?? "--",
                isAlert: false
            )
        }
    }

    private func compactKpiTile(title: String, rawValue: String, isAlert: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                if isAlert {
                    Image(aurora: .warning, selected: true)
                        .font(.caption2)
                        .foregroundStyle(AuroraColor.warning)
                }
                Text(title)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            AuroraValueText(
                raw: rawValue,
                style: .medium,
                color: isAlert ? AuroraColor.warning : .primary,
                showsDetail: false
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            isAlert ? AuroraColor.warningTint : AuroraSurface.card(scheme),
            in: RoundedRectangle(cornerRadius: AuroraMetrics.radiusMD, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AuroraMetrics.radiusMD, style: .continuous)
                .stroke(isAlert ? AuroraColor.warning.opacity(0.35) : AuroraColor.cardStroke, lineWidth: AuroraStroke.hairline)
        )
        .auroraShadow(.card)
        .accessibilityElement(children: .combine)
    }

    private func vehicleOverviewTireCard(
        snapshot: VehicleTelemetrySnapshot,
        tires: [VehicleTireReading],
        metrics: VehicleTelemetryNumericMetrics
    ) -> some View {
        let fl = tires.first(where: { $0.id == "fl" }) ?? tires.first
        let fr = tires.first(where: { $0.id == "fr" }) ?? (tires.count > 1 ? tires[1] : nil)
        let rl = tires.first(where: { $0.id == "rl" }) ?? (tires.count > 2 ? tires[2] : nil)
        let rr = tires.first(where: { $0.id == "rr" }) ?? (tires.count > 3 ? tires[3] : nil)

        let flSev = control.alertThresholds.tireSeverity(pressureBar: metrics.tirePressuresBar["fl"], rawStatus: fl?.status)
        let frSev = control.alertThresholds.tireSeverity(pressureBar: metrics.tirePressuresBar["fr"], rawStatus: fr?.status)
        let rlSev = control.alertThresholds.tireSeverity(pressureBar: metrics.tirePressuresBar["rl"], rawStatus: rl?.status)
        let rrSev = control.alertThresholds.tireSeverity(pressureBar: metrics.tirePressuresBar["rr"], rawStatus: rr?.status)

        return VStack(alignment: .leading, spacing: 12) {
            AuroraSectionHeader(
                title: "车辆概览",
                subtitle: "关键状态围绕车辆集中呈现"
            )
            .padding(.horizontal, 2)

            VStack(spacing: 14) {
                HStack(alignment: .center, spacing: 10) {
                    VStack(spacing: 22) {
                        warmTireBox(label: "左前", tire: fl, severity: flSev)
                        warmTireBox(label: "左后", tire: rl, severity: rlSev)
                    }
                    .frame(maxWidth: .infinity)

                    Lynk900TopDownLineArtView(
                        colorChoice: lineArtColor,
                        flSeverity: flSev,
                        frSeverity: frSev,
                        rlSeverity: rlSev,
                        rrSeverity: rrSev
                    )

                    VStack(spacing: 22) {
                        warmTireBox(label: "右前", tire: fr, severity: frSev)
                        warmTireBox(label: "右后", tire: rr, severity: rrSev)
                    }
                    .frame(maxWidth: .infinity)
                }

                if let susp = snapshot.suspensionHeight {
                    AuroraRowDivider()
                    HStack {
                        Text("空气悬架")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(susp)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                    }
                }
            }
            .padding(16)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        }
    }

    private func warmTireBox(label: String, tire: VehicleTireReading?, severity: TelemetryAlertSeverity) -> some View {
        let tint: Color = {
            switch severity {
            case .normal: return Color.primary
            case .warning: return AuroraColor.warning
            case .critical: return AuroraColor.danger
            }
        }()
        let dotColor: Color = {
            switch severity {
            case .normal: return tire != nil ? AuroraColor.success : Color.secondary.opacity(0.45)
            case .warning: return AuroraColor.warning
            case .critical: return AuroraColor.danger
            }
        }()

        let boxFill: Color = {
            switch severity {
            case .normal: return AuroraSurface.warmTint(scheme)
            case .warning: return AuroraColor.warningTint
            case .critical: return AuroraColor.dangerTint
            }
        }()

        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                if severity == .normal {
                    Circle()
                        .fill(dotColor)
                        .frame(width: 5.5, height: 5.5)
                } else {
                    Image(aurora: .warning, selected: true)
                        .font(AuroraType.badge)
                        .foregroundStyle(tint)
                }
                Text(tire?.positionTitle ?? label)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            AuroraValueText(raw: tire?.pressure ?? "--", style: .small, color: tint, showsDetail: true)
            if let temp = tire?.temperature, !temp.isEmpty {
                Text(temp)
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            boxFill,
            in: RoundedRectangle(cornerRadius: AuroraMetrics.radiusSM, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AuroraMetrics.radiusSM, style: .continuous)
                .stroke(severity == .normal ? AuroraColor.cardStroke.opacity(0.55) : tint.opacity(0.45), lineWidth: severity == .normal ? AuroraStroke.hairline : AuroraStroke.regular)
        )
        .accessibilityElement(children: .combine)
    }

    private var categoryPillBar: some View {
        AuroraSegmented(
            selection: $selectedCategory,
            options: VehicleDetailCategory.allCases.map { ($0, $0.rawValue) },
            scrollable: true
        )
        .onChange(of: selectedCategory) { category in
            if category == .wallpaper && !control.wallpaperStatus.hasData && control.phase.isReady {
                control.refreshWallpaperStatus()
            }
        }
    }

    @ViewBuilder
    private var categoryContentSection: some View {
        switch selectedCategory {
        case .overview:
            VStack(spacing: 16) {
                categoryMetricsCard(
                    sectionIds: showAllTelemetryFields
                        ? ["driving", "climate", "environment", "trip", "owner_insights", "suspension", "thermal", "energy_usage", "other"]
                        : ["driving", "climate", "environment", "trip", "owner_insights"],
                    includeEngineering: showAllTelemetryFields,
                    fallbackAllPrimary: true
                )
                if let share = control.telemetryMetrics.powertrainShare {
                    powertrainShareCard(share: share)
                }
                if !control.telemetryHistory.isEmpty {
                    telemetryTrendsCard(records: control.telemetryHistory)
                }
                VStack(spacing: 0) {
                    Toggle("显示全部车机字段（含 0 值与未介入状态）", isOn: $showAllTelemetryFields)
                        .font(.footnote)
                        .padding(14)
                    AuroraRowDivider()
                        .padding(.horizontal, 14)
                    Toggle("页面打开时每 15 秒自动同步车况", isOn: $autoRefreshEnabled)
                        .font(.footnote)
                        .padding(14)
                }
                .auroraCard(cornerRadius: AuroraMetrics.radiusMD)
            }
        case .chassis:
            categoryMetricsCard(sectionIds: ["suspension", "tires", "driving"], includeEngineering: true)
        case .powertrain:
            categoryMetricsCard(sectionIds: ["battery", "powertrain"], includeEngineering: true)
        case .energy:
            VStack(spacing: 16) {
                categoryMetricsCard(sectionIds: ["energy_usage", "trip", "climate"], includeEngineering: true)
                if !control.telemetryHistory.isEmpty {
                    telemetryTrendsCard(records: control.telemetryHistory)
                }
            }
        case .health:
            VStack(spacing: 16) {
                categoryMetricsCard(sectionIds: ["battery", "thermal", "owner_insights", "other"], includeEngineering: true)
                if !activeTelemetry.engineeringSections.isEmpty || !control.vehicleState.isEmpty {
                    engineeringParametersCard
                }
            }
        case .wallpaper:
            wallpaperCategoryCard
        }
    }

    @ViewBuilder
    private func categoryMetricsCard(
        sectionIds: [String],
        includeEngineering: Bool = false,
        fallbackAllPrimary: Bool = false
    ) -> some View {
        let baseSections = includeEngineering
            ? activeTelemetry.sections
            : activeTelemetry.primarySections
        let matched = baseSections.filter { sectionIds.contains($0.id) }
        let metricsList = matched.flatMap(\.metrics)
        let finalMetrics = (!metricsList.isEmpty || !fallbackAllPrimary)
            ? metricsList
            : activeTelemetry.primarySections.flatMap(\.metrics)

        if finalMetrics.isEmpty {
            AuroraEmptyState(
                icon: "gauge.with.dots.needle.33percent",
                title: "当前分类暂无更多车机数据",
                message: "点击右上角刷新按钮，从车机同步最新实时遥测。",
                compact: true
            )
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        } else {
            VStack(spacing: 0) {
                ForEach(Array(finalMetrics.enumerated()), id: \.element.id) { idx, metric in
                    AuroraInfoRow(label: metric.label, value: metric.value)
                        .padding(.horizontal, 16)
                    if idx < finalMetrics.count - 1 {
                        AuroraRowDivider()
                            .padding(.horizontal, 16)
                    }
                }
            }
            .padding(.vertical, 6)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        }
    }

    private var wallpaperCategoryCard: some View {
        let wp = control.wallpaperStatus
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("车机动态壁纸状态")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.primary)
                Spacer()
                Button {
                    AuroraHaptics.tap()
                    if control.phase.isReady {
                        control.refreshWallpaperStatus()
                    } else {
                        store.connectVehicleControl()
                    }
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AuroraColor.brand)
                }
            }

            if wp.hasData {
                VStack(spacing: 0) {
                    AuroraInfoRow(label: "当前壁纸", value: wp.selected ?? "未指定")
                    AuroraRowDivider()
                    AuroraInfoRow(label: "壁纸类型", value: wp.friendlyType)
                    AuroraRowDivider()
                    AuroraInfoRow(
                        label: "服务启用",
                        value: wp.enabled == true ? "已启用" : (wp.enabled == false ? "未启用" : "未知"),
                        valueColor: wp.enabled == true ? AuroraColor.success : Color.secondary
                    )
                    AuroraRowDivider()
                    AuroraInfoRow(
                        label: "运行状态",
                        value: wp.active == true ? "运行中" : (wp.active == false ? "未运行" : "未知"),
                        valueColor: wp.active == true ? AuroraColor.success : Color.secondary
                    )
                    AuroraRowDivider()
                    AuroraInfoRow(
                        label: "授权状态",
                        value: wp.authorized == true ? "已授权" : (wp.authorized == false ? "未授权" : "未知"),
                        valueColor: wp.authorized == true ? AuroraColor.success : AuroraColor.warning
                    )
                }
            } else {
                Text("车机壁纸状态暂未同步。点击右上角「刷新」查询，或前往动态壁纸页扫码上传自定义 MP4。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let onNavigate {
                Button {
                    AuroraHaptics.tap()
                    onNavigate(.wallpaper)
                } label: {
                    Label("前往动态壁纸（扫码上传 MP4）", systemImage: "qrcode.viewfinder")
                }
                .buttonStyle(AuroraButtonStyle(kind: .primary, size: .compact))
            }
        }
        .padding(AuroraMetrics.cardPadding)
        .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
    }

    // MARK: - Custom Threshold Alerts Card

    private func activeAlertsCard(alerts: [VehicleTelemetryAlertItem]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("车况异常提醒（\(alerts.count)）", systemImage: "bell.badge.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AuroraColor.warning)
                Spacer()
                Button("调整阈值") {
                    showThresholdSheet = true
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(AuroraColor.warning)
            }

            ForEach(alerts) { alert in
                let isCritical = alert.severity == .critical
                let alertColor = isCritical ? AuroraColor.danger : AuroraColor.warning
                let alertBg = isCritical ? AuroraColor.dangerTint : AuroraColor.warningTint

                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: isCritical ? "exclamationmark.octagon.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(alertColor)
                        .font(.subheadline)
                        .padding(.top, 1)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(alert.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(alertColor)
                        Text(alert.detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(12)
                .background(alertBg, in: RoundedRectangle(cornerRadius: AuroraMetrics.radiusSM, style: .continuous))
            }
        }
        .padding(AuroraMetrics.cardPadding)
        .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
    }

    // MARK: - EV vs Engine Mileage Share Card

    private func powertrainShareCard(share: VehiclePowertrainShare) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            AuroraSectionHeader(title: "油电出行占比")
                .padding(.horizontal, 4)

            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("纯电行驶占比")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(share.evPercentText)
                            .font(.system(.title, design: .rounded).monospacedDigit().weight(.bold))
                            .foregroundStyle(AuroraColor.success)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("燃油占比 \(share.enginePercentText)")
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(AuroraColor.warning)
                        Text(String(format: "合计 %.0f km", share.combinedKm))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }

                GeometryReader { geo in
                    let totalW = max(1, geo.size.width)
                    let evW = max(8, totalW * CGFloat(share.evRatio))
                    HStack(spacing: 3) {
                        Capsule()
                            .fill(LinearGradient(
                                colors: [AuroraColor.success, AuroraColor.success.opacity(0.76)],
                                startPoint: .leading,
                                endPoint: .trailing
                            ))
                            .frame(width: min(totalW - 8, evW))
                        Capsule()
                            .fill(AuroraPalette.fuelGradient)
                    }
                }
                .frame(height: 10)
                .background(AuroraSurface.warmTint(scheme), in: Capsule())

                HStack {
                    Label(String(format: "纯电 %.0f km", share.evTotalKm), systemImage: "bolt.fill")
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(AuroraColor.success)
                    Spacer()
                    Label(String(format: "燃油 %.0f km", share.engineTotalKm), systemImage: "fuelpump.fill")
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(AuroraColor.warning)
                }
            }
            .padding(16)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        }
    }

    // MARK: - Interactive Touch-Scrubbing Swift Charts Card

    private struct TrendChartPoint: Identifiable {
        var id: String { day }
        let day: String
        let val: Double
    }

    private func currentTrendSeries(records: [VehicleTelemetryDailyRecord]) -> (points: [TrendChartPoint], unit: String, title: String, tint: Color, isBar: Bool, emptyMessage: String) {
        let slice = Array(records.suffix(30))
        switch selectedTrendTab {
        case 0:
            let pts = slice.compactMap { rec -> TrendChartPoint? in
                guard let v = rec.lowVoltageSohPct else { return nil }
                return TrendChartPoint(day: shortDay(rec.day), val: v)
            }
            return (pts, "%", "12V 健康度", AuroraFeature.vehicle.color, false, "暂未采集到 12V 小电瓶健康度数据")
        case 1:
            let pts = slice.compactMap { rec -> TrendChartPoint? in
                guard let v = rec.cellDeltaMv else { return nil }
                return TrendChartPoint(day: shortDay(rec.day), val: v)
            }
            return (pts, "mV", "电芯压差", AuroraFeature.market.color, false, "暂未采集到高压电芯压差数据")
        case 2:
            let deltas = VehicleTelemetryHistoryStore.dailyMileageDeltas(from: slice)
            let pts = deltas.map { TrendChartPoint(day: shortDay($0.day), val: $0.deltaKm) }
            return (pts, "km", "单日行驶", AuroraFeature.remote.color, true, "至少需要连续 2 天里程快照即可自动计算每日行驶里程")
        default:
            let pts = slice.compactMap { rec -> TrendChartPoint? in
                guard let v = rec.odometerKm else { return nil }
                return TrendChartPoint(day: shortDay(rec.day), val: v)
            }
            return (pts, "km", "累计里程", AuroraFeature.apps.color, true, "暂未采集到累计里程数据")
        }
    }

    private func telemetryTrendsCard(records: [VehicleTelemetryDailyRecord]) -> some View {
        let series = currentTrendSeries(records: records)
        let activePoint = scrubbedDay.flatMap { d in series.points.first(where: { $0.day == d }) }

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                AuroraSectionHeader(
                    title: "车况长期趋势",
                    subtitle: activePoint == nil ? "按住图表左右滑动查看每日读数" : nil
                )
                Spacer(minLength: 8)
                if let pt = activePoint {
                    Text("\(pt.day) · \(formatChartValue(pt.val, unit: series.unit))")
                        .font(.caption.monospacedDigit().weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(series.tint, in: Capsule())
                }
            }
            .padding(.horizontal, 4)

            VStack(alignment: .leading, spacing: 12) {
                AuroraSegmented(
                    selection: $selectedTrendTab,
                    options: [
                        (0, "12V 健康"),
                        (1, "电芯压差"),
                        (2, "每日里程"),
                        (3, "累计里程")
                    ]
                )

                HStack(spacing: 6) {
                    Circle()
                        .fill(series.tint)
                        .frame(width: 8, height: 8)
                    Text(series.title)
                        .font(.caption.weight(.semibold))
                    Text("单位 \(series.unit)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }

                if series.points.isEmpty {
                    emptyChartPlaceholder(series.emptyMessage)
                        .frame(minHeight: 165)
                } else {
                    Chart(series.points) { item in
                        if series.isBar {
                            BarMark(
                                x: .value("日期", item.day),
                                y: .value(series.title, item.val)
                            )
                            .foregroundStyle(
                                scrubbedDay == nil || scrubbedDay == item.day
                                    ? AnyShapeStyle(series.tint)
                                    : AnyShapeStyle(series.tint.opacity(0.28))
                            )
                            .cornerRadius(5)
                        } else {
                            AreaMark(
                                x: .value("日期", item.day),
                                y: .value(series.title, item.val)
                            )
                            .foregroundStyle(AuroraChart.area(series.tint))

                            LineMark(
                                x: .value("日期", item.day),
                                y: .value(series.title, item.val)
                            )
                            .foregroundStyle(series.tint)
                            .lineStyle(StrokeStyle(lineWidth: 2.4))
                            .interpolationMethod(.catmullRom)

                            PointMark(
                                x: .value("日期", item.day),
                                y: .value(series.title, item.val)
                            )
                            .foregroundStyle(series.tint)
                            .symbolSize(scrubbedDay == item.day ? 76 : 26)
                        }

                        if let active = activePoint, active.day == item.day {
                            RuleMark(x: .value("日期", active.day))
                                .foregroundStyle(series.tint.opacity(0.5))
                                .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [4, 3]))
                        }
                    }
                    .chartYScale(domain: .automatic(includesZero: series.isBar && selectedTrendTab == 2))
                    .chartYAxis {
                        AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                            AxisGridLine(stroke: StrokeStyle(lineWidth: AuroraStroke.hairline, dash: [3, 4]))
                                .foregroundStyle(AuroraChart.grid)
                            AxisValueLabel {
                                if let v = value.as(Double.self) {
                                    Text(formatChartAxis(v))
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(AuroraChart.axis)
                                }
                            }
                        }
                    }
                    .chartXAxis {
                        AxisMarks(values: .automatic(desiredCount: 4)) { value in
                            AxisValueLabel {
                                if let d = value.as(String.self) {
                                    Text(d)
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(AuroraChart.axis)
                                }
                            }
                        }
                    }
                    .chartOverlay { proxy in
                        GeometryReader { geo in
                            Rectangle()
                                .fill(.clear)
                                .contentShape(Rectangle())
                                .gesture(
                                    DragGesture(minimumDistance: 0)
                                        .onChanged { value in
                                            let plotFrame = geo[proxy.plotAreaFrame]
                                            let relX = value.location.x - plotFrame.origin.x
                                            guard relX >= 0, relX <= plotFrame.width else { return }
                                            if let day: String = proxy.value(atX: relX) {
                                                if scrubbedDay != day {
                                                    scrubbedDay = day
                                                    AuroraHaptics.select()
                                                }
                                            }
                                        }
                                        .onEnded { _ in
                                            scrubbedDay = nil
                                        }
                                )
                        }
                    }
                    .frame(height: 180)
                }

                Text(
                    records.count < 2
                        ? "已记录今日车况快照（\(records.last?.day ?? "--")），后续每天同步将自动生成趋势曲线。"
                        : "已本地归档 \(records.count) 天记录（\(records.first?.day ?? "") ~ \(records.last?.day ?? "")），仅保存在本机。"
                )
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
            .padding(16)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        }
    }

    private func formatChartValue(_ value: Double, unit: String) -> String {
        if abs(value.rounded() - value) < 0.05 {
            return String(format: "%.0f %@", value, unit)
        }
        return String(format: "%.1f %@", value, unit)
    }

    private func formatChartAxis(_ value: Double) -> String {
        let v = abs(value)
        if v >= 10_000 {
            return String(format: "%.1fw", value / 10_000)
        }
        if abs(value.rounded() - value) < 0.05 {
            return String(format: "%.0f", value)
        }
        return String(format: "%.1f", value)
    }

    // MARK: - Primary Metrics & Engineering Cards

    private func sectionFeature(at index: Int) -> AuroraFeature {
        let order: [AuroraFeature] = [.vehicle, .install, .remote, .market, .apps, .lights]
        return order[index % order.count]
    }

    private func primaryMetricsSection(_ section: VehicleTelemetrySection, index: Int) -> some View {
        let feat = sectionFeature(at: index)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                AuroraGlyphTile(
                    systemName: section.systemImage,
                    size: 28,
                    tint: feat.color
                )
                Text(section.title)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.primary)
                Spacer()
            }
            .padding(.horizontal, 4)

            VStack(spacing: 0) {
                ForEach(Array(section.metrics.enumerated()), id: \.element.id) { idx, metric in
                    if idx > 0 {
                        AuroraRowDivider()
                    }
                    metricRow(metric)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        }
    }

    private var engineeringParametersCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            DisclosureGroup(
                isExpanded: $showEngineeringSection
            ) {
                VStack(alignment: .leading, spacing: 8) {
                    AuroraRowDivider()
                        .padding(.top, 8)

                    ForEach(control.vehicleTelemetry.engineeringSections) { section in
                        Text(section.title)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(AuroraFeature.apps.color)
                            .padding(.top, 8)
                        ForEach(section.metrics) { metric in
                            metricRow(metric)
                        }
                    }

                    if !control.vehicleState.isEmpty {
                        Button {
                            UIPasteboard.general.string = control.formattedRawTelemetryForDebug
                            copiedRawHint = true
                            AuroraHaptics.tap()
                        } label: {
                            Label(
                                copiedRawHint ? "已复制原始车况字段（可直接粘贴反馈）" : "复制原始车况字段（排障用）",
                                systemImage: copiedRawHint ? "checkmark.circle.fill" : "doc.on.doc"
                            )
                        }
                        .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact))
                        .padding(.top, 6)
                    }
                }
            } label: {
                HStack(spacing: 12) {
                    AuroraGlyphTile(
                        .tools,
                        size: .s34,
                        tint: AuroraFeature.tools.color
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        Text("更多专业 / 工程参数")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.primary)
                        Text("共 \(engineeringMetricCount) 项底层传感器与控制状态")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(AuroraMetrics.cardPadding)
        .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
    }

    @ViewBuilder
    private var waitingTelemetryCard: some View {
        if control.phase == .connecting || control.phase == .waitingCar || control.phase.isReady {
            AuroraSkeletonCard(
                message: control.phase.isReady
                    ? "车控通道已连上，正在读取电量、续航、油量与四轮胎压…"
                    : "正在唤醒车辆并同步实时车况数据…",
                rows: 4
            )
        } else {
            AuroraEmptyState(
                icon: AuroraSymbol.diagnostics.outline,
                title: "正在等待车况数据",
                message: "点击右上角刷新按钮或下拉页面，即可同步电量、续航、油量、里程与四轮胎压。"
            )
            .auroraCard(cornerRadius: AuroraMetrics.radiusXL)
        }
    }

    private var unboundVehicleCard: some View {
        AuroraEmptyState(
            icon: AuroraSymbol.vehicle.outline,
            title: "尚未绑定车辆",
            message: "请先在「首页」扫描车机端绑定二维码，绑定后即可远程查看续航、油量、里程、电量与胎压状态。"
        )
        .auroraCard(cornerRadius: AuroraMetrics.radiusXL)
    }

    private func metricRow(_ metric: VehicleTelemetryMetric) -> some View {
        AuroraInfoRow(label: metric.label, value: metric.value)
    }

    private func emptyChartPlaceholder(_ message: String) -> some View {
        AuroraEmptyState(
            icon: "chart.line.uptrend.xyaxis",
            title: "暂无趋势数据",
            message: message,
            compact: true
        )
        .frame(maxHeight: .infinity)
    }

    private func shortDay(_ yyyyMMdd: String) -> String {
        if yyyyMMdd.count >= 10 {
            return String(yyyyMMdd.suffix(5))
        }
        return yyyyMMdd
    }
}

// MARK: - 1-Tap Shareable Car Status Poster Sheet 2.0 (Warm Sand-Gold Luxury)

private struct VehiclePosterPreviewSheet: View {
    let vehicleName: String
    let lineArtColor: CarLineArtColor
    let snapshot: VehicleTelemetrySnapshot
    let metrics: VehicleTelemetryNumericMetrics
    let thresholds: VehicleAlertThresholds
    let updatedAt: Date

    @Environment(\.dismiss) private var dismiss
    @State private var renderedImage: UIImage?
    @State private var shareFileURL: URL?
    @State private var saveFeedback: String?
    @State private var saveIsError = false
    @State private var isSaving = false

    private var posterView: some View {
        VehicleSharePosterCard(
            vehicleName: vehicleName,
            lineArtColor: lineArtColor,
            snapshot: snapshot,
            metrics: metrics,
            thresholds: thresholds,
            updatedAt: updatedAt
        )
    }

    var body: some View {
        AuroraSheetContainer(title: "车况分享海报", onDismiss: { dismiss() }) {
            ScrollView {
                VStack(spacing: AuroraMetrics.pageSpacing) {
                    posterView
                        .auroraShadow(.raised)

                    if let saveFeedback {
                        Label(saveFeedback, aurora: saveIsError ? .warning : .success, selected: true)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(saveIsError ? AuroraColor.danger : AuroraColor.success)
                    }

                    HStack(spacing: 12) {
                        Button {
                            savePosterToPhotos()
                        } label: {
                            Label(isSaving ? "保存中…" : "保存到相册", aurora: .download)
                        }
                        .buttonStyle(AuroraButtonStyle(kind: .primary))
                        .disabled(isSaving || renderedImage == nil)

                        if let url = shareFileURL {
                            ShareLink(item: url, preview: SharePreview("\(vehicleName) 车况海报")) {
                                Label("分享给车友", aurora: .share)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 48)
                                    .background(AuroraColor.softSecondaryPill, in: Capsule(style: .continuous))
                                    .overlay(
                                        Capsule(style: .continuous)
                                            .stroke(AuroraColor.goldStroke.opacity(0.45), lineWidth: AuroraStroke.hairline)
                                    )
                            }
                            .buttonStyle(AuroraPressStyle())
                        }
                    }
                    .padding(.horizontal, 4)
                }
                .auroraPageContainer(topPadding: 14, bottomPadding: 28)
            }
            .background(AuroraBackdrop())
            .auroraAccent(AuroraFeature.vehicle.color)
            .onAppear {
                renderPosterImage()
            }
        }
    }

    @MainActor
    private func renderPosterImage() {
        let exportCanvas = posterView
            .environment(\.colorScheme, .light)
            .padding(16)
            .background(AuroraSurface.page(.light))
        let renderer = ImageRenderer(content: exportCanvas)
        renderer.scale = 3.0
        guard let uiImage = renderer.uiImage else { return }
        renderedImage = uiImage
        if let png = uiImage.pngData() {
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("LynkPulse-Status-\(Int(Date().timeIntervalSince1970)).png")
            try? png.write(to: url, options: .atomic)
            shareFileURL = url
        }
    }

    private func savePosterToPhotos() {
        guard let image = renderedImage, !isSaving else { return }
        isSaving = true
        saveFeedback = nil
        Task {
            defer { Task { @MainActor in self.isSaving = false } }
            let status: PHAuthorizationStatus
            let current = PHPhotoLibrary.authorizationStatus(for: .addOnly)
            if current != .notDetermined {
                status = current
            } else {
                status = await withCheckedContinuation { cont in
                    PHPhotoLibrary.requestAuthorization(for: .addOnly) { cont.resume(returning: $0) }
                }
            }
            guard status == .authorized || status == .limited else {
                await MainActor.run {
                    saveIsError = true
                    saveFeedback = "未获得相册写入权限，请在「设置 → 领驭 900 → 照片」中允许添加照片。"
                }
                return
            }
            do {
                try await PHPhotoLibrary.shared().performChanges {
                    PHAssetChangeRequest.creationRequestForAsset(from: image)
                }
                await MainActor.run {
                    AuroraHaptics.success()
                    saveIsError = false
                    saveFeedback = "高清车况海报已保存到 iPhone 系统相册。"
                }
            } catch {
                await MainActor.run {
                    saveIsError = true
                    saveFeedback = "保存失败：\(error.localizedDescription)"
                }
            }
        }
    }
}

private struct VehicleSharePosterCard: View {
    let vehicleName: String
    let lineArtColor: CarLineArtColor
    let snapshot: VehicleTelemetrySnapshot
    let metrics: VehicleTelemetryNumericMetrics
    let thresholds: VehicleAlertThresholds
    let updatedAt: Date

    private static let stampFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm"
        return df
    }()

    var body: some View {
        let evPct = min(1, max(0, (metrics.batterySocPct ?? 0) / 100.0))
        let fuelPct = min(1, max(0, (metrics.fuelPct ?? 0) / 100.0))
        let fuelLow = thresholds.isLowFuelAlert(metrics.fuelPct)
        let headlineRaw = snapshot.totalRangeKm ?? snapshot.evRangeKm ?? snapshot.batteryPercent ?? "--"

        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(vehicleName)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text("领驭 900 · 实时车况快照")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Text(Self.stampFormatter.string(from: updatedAt))
                    .font(AuroraType.badge)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(AuroraSurface.warmTint(.light), in: Capsule())
            }

            // 工业钢笔 3/4 车图（含激光雷达 + 引擎盖车标，自动跟随 5 色原厂车漆）
            Lynk900SideLineArtView(colorChoice: lineArtColor, state: .online, animated: false)
                .frame(maxWidth: .infinity)
                .frame(height: 118)
                .padding(.vertical, 2)

            // 暖沙双能量环 + 综合续航主数值
            HStack(spacing: 12) {
                posterRing(
                    value: snapshot.batteryPercent ?? "--",
                    label: "纯电",
                    progress: evPct,
                    tint: AuroraColor.success
                )

                VStack(spacing: 4) {
                    Text("综合续航")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                    AuroraValueText(raw: headlineRaw, style: .large, showsDetail: false, alignment: .center)
                    if let gear = snapshot.gear {
                        Text(gear)
                            .font(AuroraType.badge)
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3)
                            .background(AuroraSurface.warmTint(.light), in: Capsule())
                    }
                }
                .frame(maxWidth: .infinity)

                posterRing(
                    value: snapshot.fuelLevel ?? "--",
                    label: "油量",
                    progress: fuelPct,
                    tint: fuelLow ? AuroraColor.danger : AuroraColor.warning
                )
            }
            .padding(AuroraMetrics.cardPaddingCompact)
            .background(AuroraSurface.card(.light), in: RoundedRectangle(cornerRadius: AuroraMetrics.radiusMD, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AuroraMetrics.radiusMD, style: .continuous)
                    .stroke(AuroraColor.cardStroke, lineWidth: AuroraStroke.hairline)
            )

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                posterStatTile("累计里程", snapshot.odometerKm ?? "--", icon: "speedometer", tint: AuroraColor.brand)
                posterStatTile("纯电出行占比", metrics.powertrainShare?.evPercentText ?? (snapshot.chargingState ?? "--"), icon: "bolt.fill", tint: AuroraColor.success)
                posterStatTile("12V 小电瓶", snapshot.lowVoltageV ?? "--", icon: "battery.100", tint: AuroraColor.warning)
                posterStatTile("车内 / 车外温度", "\(snapshot.cabinTemp ?? "--") / \(snapshot.outsideTemp ?? "--")", icon: "thermometer.medium", tint: AuroraFeature.market.color)
            }

            if snapshot.tires.contains(where: \.hasData) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(snapshot.tires) { tire in
                        HStack(alignment: .top, spacing: 6) {
                            Text(tire.positionTitle)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Spacer(minLength: 4)
                            AuroraValueText(
                                raw: tire.pressure ?? "--",
                                style: .small,
                                showsDetail: true,
                                alignment: .trailing
                            )
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(AuroraSurface.warmTint(.light), in: RoundedRectangle(cornerRadius: AuroraMetrics.radiusSM, style: .continuous))
                    }
                }
            }

            AuroraRowDivider()

            HStack {
                Text("本机实时直采 · 领驭 900")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("v\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "2.2.1")")
                    .font(.caption2.monospaced().weight(.semibold))
                    .foregroundStyle(AuroraFeature.vehicle.color)
            }
        }
        .padding(AuroraMetrics.cardPaddingHero)
        .frame(width: 348)
        .auroraHeroCard(cornerRadius: AuroraMetrics.radiusXL, tint: AuroraFeature.vehicle.color)
    }

    private func posterRing(value: String, label: String, progress: Double, tint: Color) -> some View {
        ZStack {
            Circle()
                .stroke(tint.opacity(0.16), lineWidth: 5.5)
            if progress > 0.001 {
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(tint, style: StrokeStyle(lineWidth: 5.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            VStack(spacing: 1) {
                Text(value)
                    .font(.caption.monospacedDigit().weight(.bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(label)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 6)
        }
        .frame(width: 68, height: 68)
    }

    private func posterStatTile(_ title: String, _ value: String, icon: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Text(value)
                .font(.system(.subheadline, design: .rounded).monospacedDigit().weight(.bold))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(11)
        .background(AuroraSurface.warmTint(.light), in: RoundedRectangle(cornerRadius: AuroraMetrics.radiusSM, style: .continuous))
    }
}

// MARK: - Custom Alert Thresholds Settings Sheet (Warm Card Form)

private struct VehicleAlertThresholdSheet: View {
    @Binding var thresholds: VehicleAlertThresholds
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        AuroraSheetContainer(title: "车况提醒阈值", onDismiss: { dismiss() }) {
            ScrollView {
                VStack(alignment: .leading, spacing: AuroraMetrics.pageSpacing) {
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle("启用本地车况异常提醒", isOn: $thresholds.enabled)
                            .font(.subheadline.weight(.semibold))
                        Text("开启后，若胎压、12V 蓄电池电压、纯电续航或油量触发下方阈值，车辆状态页将自动高亮提醒。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(AuroraMetrics.cardPadding)
                    .auroraCard(cornerRadius: AuroraMetrics.radiusLG)

                    if thresholds.enabled {
                        VStack(alignment: .leading, spacing: AuroraMetrics.headerToCard) {
                            AuroraSectionHeader(title: "四轮胎压安全区间（bar）")
                                .padding(.horizontal, 2)

                            VStack(spacing: 14) {
                                thresholdSliderRow(
                                    title: "低胎压提醒阈值",
                                    valueText: String(format: "%.2f bar", thresholds.minTirePressureBar),
                                    value: $thresholds.minTirePressureBar,
                                    range: 1.80...2.65,
                                    step: 0.05
                                )
                                AuroraRowDivider()
                                thresholdSliderRow(
                                    title: "高胎压提醒阈值",
                                    valueText: String(format: "%.2f bar", thresholds.maxTirePressureBar),
                                    value: $thresholds.maxTirePressureBar,
                                    range: 2.75...3.60,
                                    step: 0.05
                                )
                            }
                            .padding(AuroraMetrics.cardPadding)
                            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
                        }

                        VStack(alignment: .leading, spacing: AuroraMetrics.headerToCard) {
                            AuroraSectionHeader(title: "蓄电池与能源提醒")
                                .padding(.horizontal, 2)

                            VStack(spacing: 14) {
                                thresholdSliderRow(
                                    title: "12V 小电瓶低电压阈值",
                                    valueText: String(format: "%.1f V", thresholds.minLowVoltageV),
                                    value: $thresholds.minLowVoltageV,
                                    range: 11.0...13.0,
                                    step: 0.1
                                )
                                AuroraRowDivider()
                                thresholdSliderRow(
                                    title: "纯电低续航提醒（0 为关闭）",
                                    valueText: thresholds.minEvRangeKm <= 0 ? "已关闭" : String(format: "%.0f km", thresholds.minEvRangeKm),
                                    value: $thresholds.minEvRangeKm,
                                    range: 0...100,
                                    step: 5
                                )
                                AuroraRowDivider()
                                thresholdSliderRow(
                                    title: "低油量提醒（0 为关闭）",
                                    valueText: thresholds.minFuelPct <= 0 ? "已关闭" : String(format: "%.0f%%", thresholds.minFuelPct),
                                    value: $thresholds.minFuelPct,
                                    range: 0...40,
                                    step: 5
                                )
                            }
                            .padding(AuroraMetrics.cardPadding)
                            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
                        }

                        Button {
                            thresholds = .default
                            AuroraHaptics.tap()
                        } label: {
                            Text("恢复默认推荐阈值")
                        }
                        .buttonStyle(AuroraButtonStyle(kind: .secondary))
                    }

                    Button {
                        AuroraHaptics.success()
                        dismiss()
                    } label: {
                        Text("完成并生效")
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .primary))
                }
                .auroraPageContainer(topPadding: 14, bottomPadding: 28)
            }
            .background(AuroraBackdrop())
            .auroraAccent(AuroraFeature.vehicle.color)
        }
    }

    private func thresholdSliderRow(
        title: String,
        valueText: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                Spacer()
                Text(valueText)
                    .font(.subheadline.monospacedDigit().weight(.semibold))
                    .foregroundStyle(AuroraColor.brand)
            }
            Slider(value: value, in: range, step: step)
                .tint(AuroraColor.brand)
        }
    }
}
