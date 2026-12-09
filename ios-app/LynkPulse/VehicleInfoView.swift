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

    private var heroGridColumns: [GridItem] {
        if horizontalSizeClass == .regular {
            return Array(repeating: GridItem(.flexible(), spacing: 10), count: 3)
        }
        return [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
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

        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("车辆状态")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.primary)
                    Text("\(sourceTag) · \(store.displayVehicleName)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    if let updated = control.lastVehicleInfoUpdatedAt {
                        Text("上次同步 \(Self.timeFormatter.string(from: updated))")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer(minLength: 4)

                HStack(spacing: 2) {
                    if !control.vehicleTelemetry.isEmpty {
                        Button {
                            AuroraHaptics.tap()
                            showPosterSheet = true
                        } label: {
                            Image(aurora: .share)
                                .symbolRenderingMode(.hierarchical)
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(.primary)
                                .frame(width: 38, height: 38)
                                .background(AuroraSurface.card(scheme), in: Circle())
                                .overlay(Circle().stroke(AuroraColor.cardStroke, lineWidth: AuroraStroke.hairline))
                                .auroraShadow(.raised)
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(AuroraPressStyle(scale: 0.93))
                        .accessibilityLabel("生成车况分享海报")
                    }

                    Button {
                        AuroraHaptics.tap()
                        showThresholdSheet = true
                    } label: {
                        ZStack(alignment: .topTrailing) {
                            Image(aurora: .alertThreshold, selected: !activeAlerts.isEmpty)
                                .symbolRenderingMode(.hierarchical)
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(activeAlerts.isEmpty ? AuroraColor.brand : AuroraColor.warning)
                                .frame(width: 38, height: 38)
                                .background(AuroraSurface.card(scheme), in: Circle())
                                .overlay(Circle().stroke(AuroraColor.cardStroke, lineWidth: AuroraStroke.hairline))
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
                        .foregroundStyle(.primary)
                        .frame(width: 38, height: 38)
                        .background(AuroraSurface.card(scheme), in: Circle())
                        .overlay(Circle().stroke(AuroraColor.cardStroke, lineWidth: AuroraStroke.hairline))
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
                        .font(.system(size: 10, weight: .semibold))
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
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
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
        .padding(16)
        .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
    }

    // MARK: - Bright Header & Refresh Controls Card

    private func statusHeaderCard(vehicle: BoundVehicle) -> some View {
        let isMatchedReady = control.phase.isReady && control.connectedBindingId == vehicle.bindingId

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                AuroraGlyphTile(
                    systemName: "gauge.with.dots.needle.67percent",
                    size: 48,
                    tint: AuroraFeature.vehicle.color
                )

                VStack(alignment: .leading, spacing: 3) {
                    Text(vehicle.vehicleName)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Text(control.statusDetail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    if let updated = control.lastVehicleInfoUpdatedAt {
                        HStack(spacing: 6) {
                            Text("同步于 \(Self.timeFormatter.string(from: updated))（\(Self.relativeFormatter.localizedString(for: updated, relativeTo: Date()))）")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(control.isShowingCachedTelemetry ? AuroraColor.warning : Color.secondary)
                            if control.isShowingCachedTelemetry {
                                AuroraStatusPill(text: "离线缓存", tint: AuroraColor.warning, showDot: false)
                            }
                        }
                    }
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
                        .foregroundStyle(control.lastFeedbackIsError ? AuroraColor.danger : AuroraColor.success)
                        .padding(.top, 1)
                    Text(feedback)
                        .font(.caption)
                        .foregroundStyle(control.lastFeedbackIsError ? AuroraColor.danger : Color.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(10)
                .background(
                    (control.lastFeedbackIsError ? AuroraColor.dangerTint : AuroraColor.successTint),
                    in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                )
            }

            HStack(spacing: 10) {
                Button {
                    AuroraHaptics.firm()
                    if isMatchedReady {
                        control.requestVehicleInfoStatus()
                    } else {
                        store.connectVehicleControl()
                    }
                } label: {
                    HStack(spacing: 6) {
                        if control.pendingCommandLabel != nil || control.phase == .connecting {
                            ProgressView()
                                .tint(.white)
                                .controlSize(.small)
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                        Text(isMatchedReady ? "刷新实时车况" : "连接并读取车况")
                    }
                }
                .buttonStyle(AuroraButtonStyle(kind: .primary))
                .disabled(control.pendingCommandLabel != nil)

                if control.phase != .idle {
                    Button(role: .destructive) {
                        control.disconnect()
                    } label: {
                        Text("断开")
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .danger, fullWidth: false))
                }
            }

            Toggle("页面打开时每 15 秒自动同步车况", isOn: $autoRefreshEnabled)
                .font(.footnote)
        }
        .padding(18)
        .auroraHeroCard()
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
                .padding(11)
                .background(alertBg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .padding(16)
        .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
    }

    // MARK: - Dual-Segment EV + Fuel Energy Banner

    @ViewBuilder
    private func flagshipEnergyBannerSection(
        snapshot: VehicleTelemetrySnapshot,
        metrics: VehicleTelemetryNumericMetrics
    ) -> some View {
        let hasEnergyBanner = metrics.totalRangeKm != nil || metrics.evRangeKm != nil || metrics.batterySocPct != nil || metrics.fuelPct != nil
        if hasEnergyBanner {
            VehicleDualEnergyCard(snapshot: snapshot, metrics: metrics, thresholds: control.alertThresholds)
        }
    }

    // MARK: - Hero KPI Grid (Apple Health Colorful Summary Cards)

    @ViewBuilder
    private func heroHighlightsCard(
        snapshot: VehicleTelemetrySnapshot,
        metrics: VehicleTelemetryNumericMetrics
    ) -> some View {
        let cards = buildHeroCards(snapshot, metrics: metrics)
        if !cards.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                AuroraSectionHeader(title: "核心车况速览")
                    .padding(.horizontal, 4)

                LazyVGrid(columns: heroGridColumns, spacing: 10) {
                    ForEach(cards) { card in
                        let tint = card.isAlert ? AuroraColor.warning : card.accent
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 8) {
                                Image(systemName: card.icon)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(tint)
                                    .frame(width: 26, height: 26)
                                    .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                                Text(card.title)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)

                                Spacer(minLength: 0)

                                if card.isAlert {
                                    Image(systemName: "exclamationmark.circle.fill")
                                        .font(.caption)
                                        .foregroundStyle(AuroraColor.warning)
                                }
                            }

                            Text(card.value)
                                .font(.system(.title3, design: .rounded).monospacedDigit().weight(.bold))
                                .foregroundStyle(card.isAlert ? AuroraColor.warning : Color.primary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .auroraCard(cornerRadius: AuroraMetrics.radiusMD)
                    }
                }
            }
        }
    }

    // MARK: - Four-Wheel Visual Car Diagram Card

    private func tirePressureCard(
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
                title: "四轮胎压与胎温",
                trailing: String(format: "安全 %.1f~%.1f bar", control.alertThresholds.minTirePressureBar, control.alertThresholds.maxTirePressureBar)
            )
            .padding(.horizontal, 4)

            HStack(alignment: .center, spacing: 14) {
                VStack(spacing: 26) {
                    if let fl { tireCalloutCard(fl, severity: flSev, align: .leading) }
                    if let rl { tireCalloutCard(rl, severity: rlSev, align: .leading) }
                }
                .frame(maxWidth: .infinity)

                Lynk900TopDownSilhouette(
                    flSeverity: flSev,
                    frSeverity: frSev,
                    rlSeverity: rlSev,
                    rrSeverity: rrSev
                )

                VStack(spacing: 26) {
                    if let fr { tireCalloutCard(fr, severity: frSev, align: .trailing) }
                    if let rr { tireCalloutCard(rr, severity: rrSev, align: .trailing) }
                }
                .frame(maxWidth: .infinity)
            }
            .padding(16)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        }
    }

    private func tireCalloutCard(
        _ tire: VehicleTireReading,
        severity: TelemetryAlertSeverity,
        align: HorizontalAlignment
    ) -> some View {
        let statusTint: Color = {
            switch severity {
            case .normal: return AuroraColor.success
            case .warning: return AuroraColor.warning
            case .critical: return AuroraColor.danger
            }
        }()

        return VStack(alignment: align, spacing: 3) {
            HStack(spacing: 4) {
                if align == .leading {
                    Circle().fill(statusTint).frame(width: 6, height: 6)
                }
                Text(tire.positionTitle)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                if align == .trailing {
                    Circle().fill(statusTint).frame(width: 6, height: 6)
                }
            }

            Text(tire.pressure ?? "--")
                .font(.system(.subheadline, design: .rounded).monospacedDigit().weight(.bold))
                .foregroundStyle(severity == .normal ? Color.primary : statusTint)
                .lineLimit(2)
                .minimumScaleFactor(0.8)

            if let temp = tire.temperature {
                Text("胎温 \(temp)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            if let status = tire.status {
                Text(severity == .warning && status == "正常" ? "偏离阈值" : status)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(statusTint)
            }
        }
        .frame(maxWidth: .infinity, alignment: align == .leading ? .leading : .trailing)
        .padding(10)
        .background(
            (severity == .normal ? Color(.tertiarySystemFill) : statusTint.opacity(0.11)),
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(severity == .normal ? Color.clear : statusTint.opacity(0.45), lineWidth: 1)
        )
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
                .background(Color(.tertiarySystemFill), in: Capsule())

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
                        systemName: "slider.horizontal.3",
                        size: 34,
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
        .padding(16)
        .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
    }

    private var waitingTelemetryCard: some View {
        AuroraEmptyState(
            icon: "waveform.path.ecg",
            title: "正在等待车况数据",
            message: control.phase.isReady
                ? "车控通道已连上，正在等待车机回报电量、续航、油量、里程与胎压等实时数据…"
                : "点击上方「连接并读取车况」或下拉刷新，即可获取电量、续航、油量、里程与胎压。"
        )
        .auroraCard(cornerRadius: AuroraMetrics.radiusXL)
    }

    private var unboundVehicleCard: some View {
        AuroraEmptyState(
            icon: "car.badge.gearshape",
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

    // MARK: - Helpers

    private struct HeroMetricCard: Identifiable {
        let id: String
        let title: String
        let value: String
        let icon: String
        let accent: Color
        let isAlert: Bool
    }

    private func buildHeroCards(
        _ s: VehicleTelemetrySnapshot,
        metrics: VehicleTelemetryNumericMetrics
    ) -> [HeroMetricCard] {
        var list: [HeroMetricCard] = []
        if let v = s.odometerKm {
            list.append(.init(id: "odo", title: "累计里程", value: v, icon: "speedometer", accent: AuroraFeature.apps.color, isAlert: false))
        }
        if let v = s.chargingState {
            list.append(.init(id: "charge", title: "充电状态", value: v, icon: "bolt.fill", accent: AuroraColor.success, isAlert: false))
        }
        if let v = s.gear {
            list.append(.init(id: "gear", title: "当前挡位", value: v, icon: "gearshape.2.fill", accent: AuroraFeature.lights.color, isAlert: false))
        }
        if let v = s.driveMode {
            list.append(.init(id: "drive_mode", title: "驾驶模式", value: v, icon: "steeringwheel", accent: AuroraFeature.install.color, isAlert: false))
        }
        if let v = s.cabinTemp {
            list.append(.init(id: "cabin", title: "车内温度", value: v, icon: "thermometer.medium", accent: AuroraFeature.market.color, isAlert: false))
        }
        if let v = s.outsideTemp {
            list.append(.init(id: "outside", title: "车外温度", value: v, icon: "cloud.sun.fill", accent: Color(.systemMint), isAlert: false))
        }
        if let v = s.suspensionHeight {
            list.append(.init(id: "susp", title: "空气悬架", value: v, icon: "arrow.up.and.down.circle", accent: Color(.systemPurple), isAlert: false))
        }
        if let v = s.lowVoltageV {
            list.append(.init(
                id: "lv",
                title: "12V 小电瓶",
                value: v,
                icon: "battery.100",
                accent: AuroraFeature.remote.color,
                isAlert: control.alertThresholds.isLowVoltageAlert(metrics.lowVoltageV)
            ))
        }
        return list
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

// MARK: - 1-Tap Shareable Car Status Poster Sheet (Bright Apple Fitness Summary Style)

private struct VehiclePosterPreviewSheet: View {
    let vehicleName: String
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
            snapshot: snapshot,
            metrics: metrics,
            thresholds: thresholds,
            updatedAt: updatedAt
        )
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    posterView
                        .shadow(color: Color.black.opacity(0.08), radius: 18, x: 0, y: 8)

                    if let saveFeedback {
                        Label(saveFeedback, systemImage: saveIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(saveIsError ? AuroraColor.danger : AuroraColor.success)
                    }

                    HStack(spacing: 12) {
                        Button {
                            savePosterToPhotos()
                        } label: {
                            Label(isSaving ? "保存中…" : "保存到相册", systemImage: "square.and.arrow.down")
                        }
                        .buttonStyle(AuroraButtonStyle(kind: .primary))
                        .disabled(isSaving || renderedImage == nil)

                        if let url = shareFileURL {
                            ShareLink(item: url, preview: SharePreview("\(vehicleName) 车况海报")) {
                                Label("分享给车友", systemImage: "square.and.arrow.up")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(AuroraFeature.vehicle.color)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 50)
                                    .background(AuroraFeature.vehicle.color.opacity(0.13), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .buttonStyle(AuroraPressStyle())
                        }
                    }
                    .padding(.horizontal, 4)
                }
                .padding(20)
            }
            .background(AuroraBackdrop())
            .auroraAccent(AuroraFeature.vehicle.color)
            .navigationTitle("车况分享海报")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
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
                    AuroraHaptics.firm()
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
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                AuroraGlyphTile(.vehicle, size: .s44, tint: AuroraFeature.vehicle.color)
                VStack(alignment: .leading, spacing: 2) {
                    Text(vehicleName)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text("领驭 900 · 实时车况快照")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(Self.stampFormatter.string(from: updatedAt))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Color.black.opacity(0.05), in: Capsule())
            }

            VehicleDualEnergyCard(snapshot: snapshot, metrics: metrics, thresholds: thresholds, animated: false)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                posterStatTile("累计里程", snapshot.odometerKm ?? "--", icon: "speedometer", tint: AuroraFeature.apps.color)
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
                        .background(AuroraSurface.warmTint(.light), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
            }

            AuroraRowDivider()

            HStack {
                Text("本机实时直采 · 领驭 900")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("v\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "2.1.1")")
                    .font(.caption2.monospaced().weight(.semibold))
                    .foregroundStyle(AuroraFeature.vehicle.color)
            }
        }
        .padding(20)
        .frame(width: 348)
        .auroraHeroCard(cornerRadius: 24, tint: AuroraFeature.vehicle.color)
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
        .background(AuroraSurface.warmTint(.light), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: - Reusable Dual-Energy Card (Bright Apple Fitness Activity-Ring Style)

struct VehicleDualEnergyCard: View {
    let snapshot: VehicleTelemetrySnapshot
    let metrics: VehicleTelemetryNumericMetrics
    let thresholds: VehicleAlertThresholds
    var animated: Bool = true

    var body: some View {
        let evKm = max(0, metrics.evRangeKm ?? 0)
        let fuelKm = max(0, metrics.fuelRangeKm ?? 0)
        let totalKm = max(evKm + fuelKm, metrics.totalRangeKm ?? 0)
        let evShare = totalKm > 0 ? min(1.0, max(0.0, evKm / totalKm)) : 0.0
        let evLow = thresholds.isLowEvRangeAlert(metrics.evRangeKm)
        let fuelLow = thresholds.isLowFuelAlert(metrics.fuelPct)
        let headlineRaw = snapshot.totalRangeKm ?? snapshot.evRangeKm ?? snapshot.batteryPercent ?? "--"
        let headlineParts = splitHeadlineValueAndUnit(headlineRaw)

        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                if let socText = snapshot.batteryPercent {
                    AuroraEnergyRing(
                        icon: "battery.100.bolt",
                        label: "电量",
                        value: ringValueText(socText, pct: metrics.batterySocPct),
                        progress: min(1, max(0, (metrics.batterySocPct ?? 0) / 100.0)),
                        tint: AuroraColor.success,
                        isAlert: false,
                        animated: animated
                    )
                }

                VStack(spacing: 4) {
                    let hasRange = snapshot.totalRangeKm != nil || snapshot.evRangeKm != nil
                    Text(hasRange ? "综合续航里程" : "当前表显电量")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)

                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text(headlineParts.number)
                            .font(.system(.largeTitle, design: .rounded).monospacedDigit().weight(.bold))
                            .foregroundStyle(.primary)
                        if !headlineParts.unit.isEmpty {
                            Text(headlineParts.unit)
                                .font(.system(.footnote, design: .rounded).weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)

                    if let gear = snapshot.gear {
                        Text(gear)
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3)
                            .background(Color(.tertiarySystemFill), in: Capsule())
                            .foregroundStyle(.primary)
                    }
                }
                .frame(maxWidth: .infinity)

                if let fuelText = snapshot.fuelLevel {
                    AuroraEnergyRing(
                        icon: "fuelpump.fill",
                        label: "油量",
                        value: ringValueText(fuelText, pct: metrics.fuelPct),
                        progress: min(1, max(0, (metrics.fuelPct ?? 0) / 100.0)),
                        tint: fuelLow ? AuroraColor.danger : AuroraColor.warning,
                        isAlert: fuelLow,
                        animated: animated
                    )
                }
            }

            if totalKm > 0 {
                AuroraRowDivider()

                VStack(spacing: 8) {
                    GeometryReader { geo in
                        let w = max(1, geo.size.width)
                        HStack(spacing: 3) {
                            if evKm > 0 {
                                Capsule()
                                    .fill(LinearGradient(
                                        colors: [AuroraColor.success, AuroraColor.success.opacity(0.76)],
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
                    }
                    .frame(height: 10)
                    .background(Color(.tertiarySystemFill), in: Capsule())

                    HStack {
                        if let evText = snapshot.evRangeKm {
                            HStack(spacing: 5) {
                                Circle().fill(AuroraColor.success).frame(width: 7, height: 7)
                                Text("纯电 \(evText)")
                                    .font(.caption.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(evLow ? AuroraColor.warning : AuroraColor.success)
                            }
                        }
                        Spacer()
                        if let fuelText = snapshot.fuelRangeKm {
                            HStack(spacing: 5) {
                                Circle().fill(AuroraColor.warning).frame(width: 7, height: 7)
                                Text("燃油 \(fuelText)")
                                    .font(.caption.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(AuroraColor.warning)
                            }
                        }
                    }
                }
            }

            if let fuelRaw = snapshot.fuelLevel, fuelRaw.contains("L") {
                Text("油箱余量 \(fuelRaw)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .padding(18)
        .auroraCard(cornerRadius: AuroraMetrics.radiusXL)
    }

    private func ringValueText(_ raw: String, pct: Double?) -> String {
        guard let pct else { return raw }
        return "\(Int(pct.rounded()))%"
    }

    private func splitHeadlineValueAndUnit(_ raw: String) -> (number: String, unit: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasSuffix(" km") {
            return (String(trimmed.dropLast(3)).trimmingCharacters(in: .whitespaces), "km")
        }
        if trimmed.hasSuffix("km") {
            return (String(trimmed.dropLast(2)).trimmingCharacters(in: .whitespaces), "km")
        }
        return (trimmed, "")
    }
}

// MARK: - Energy Ring Gauge (Apple Fitness Ring Style)

private struct AuroraEnergyRing: View {
    let icon: String
    let label: String
    let value: String
    let progress: Double
    let tint: Color
    let isAlert: Bool
    var animated: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    private let ringSize: CGFloat = 78
    private let lineWidth: CGFloat = 6.5

    private var shownProgress: Double {
        let clamped = min(1, max(0, progress))
        if animated && !reduceMotion && !appeared {
            return 0
        }
        return clamped
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(tint.opacity(0.16), lineWidth: lineWidth)

            if shownProgress > 0.001 {
                Circle()
                    .trim(from: 0, to: shownProgress)
                    .stroke(
                        tint,
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
            }

            VStack(spacing: 1) {
                Text(value)
                    .font(.system(.callout, design: .rounded).monospacedDigit().weight(.bold))
                    .foregroundStyle(isAlert ? AuroraColor.danger : Color.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
                HStack(spacing: 2) {
                    Image(systemName: icon)
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(tint)
                    Text(label)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 8)
        }
        .frame(width: ringSize, height: ringSize)
        .onAppear {
            guard animated, !reduceMotion, !appeared else {
                appeared = true
                return
            }
            withAnimation(.spring(response: 0.85, dampingFraction: 0.82)) {
                appeared = true
            }
        }
        .animation(.easeOut(duration: 0.50), value: progress)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label) \(value)")
    }
}

// MARK: - Top-Down Lynk & Co 900 Studio Stage for Four-Wheel TPMS

private struct Lynk900TopDownSilhouette: View {
    let flSeverity: TelemetryAlertSeverity
    let frSeverity: TelemetryAlertSeverity
    let rlSeverity: TelemetryAlertSeverity
    let rrSeverity: TelemetryAlertSeverity

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    @State private var pulseAlert = false
    @State private var tappedBounce = false

    private var hasAlert: Bool {
        [flSeverity, frSeverity, rlSeverity, rrSeverity].contains { $0 != .normal }
    }

    var body: some View {
        VStack(spacing: 5) {
            Text("↑ 车头")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)

            ZStack {
                Capsule()
                    .fill(Color(.tertiarySystemFill))
                    .frame(width: 102, height: 190)

                VStack(spacing: 74) {
                    HStack(spacing: 78) {
                        wheelIndicator(flSeverity, isLeft: true)
                        wheelIndicator(frSeverity, isLeft: false)
                    }
                    HStack(spacing: 78) {
                        wheelIndicator(rlSeverity, isLeft: true)
                        wheelIndicator(rrSeverity, isLeft: false)
                    }
                }
                .offset(y: 4)

                Image("Lynk900TopDown")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 94, height: 180)
                    .scaleEffect(tappedBounce ? 0.97 : 1.0)
                    .shadow(
                        color: Color.black.opacity(colorScheme == .dark ? 0.45 : 0.18),
                        radius: 8,
                        x: 0,
                        y: 4
                    )
            }
            .frame(width: 112, height: 196)
            .contentShape(Rectangle())
            .onTapGesture {
                AuroraHaptics.tap()
                withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) {
                    tappedBounce = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                        tappedBounce = false
                    }
                }
            }
            .accessibilityLabel("领克 900 四轮胎压俯视图")

            Text("车尾")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .onAppear {
            guard !reduceMotion, hasAlert else { return }
            withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                pulseAlert = true
            }
        }
    }

    private func wheelIndicator(_ sev: TelemetryAlertSeverity, isLeft: Bool) -> some View {
        let color: Color = {
            switch sev {
            case .normal: return AuroraColor.success
            case .warning: return AuroraColor.warning
            case .critical: return AuroraColor.danger
            }
        }()
        let isAlert = sev != .normal

        return HStack(spacing: 2) {
            if isLeft {
                Capsule()
                    .fill(color.opacity(0.65))
                    .frame(width: 7, height: 1.5)
            }
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(color)
                .frame(width: 6, height: 26)
                .scaleEffect(isAlert && pulseAlert ? 1.15 : 1.0)
            if !isLeft {
                Capsule()
                    .fill(color.opacity(0.65))
                    .frame(width: 7, height: 1.5)
            }
        }
    }
}

// MARK: - Custom Alert Thresholds Settings Sheet

private struct VehicleAlertThresholdSheet: View {
    @Binding var thresholds: VehicleAlertThresholds
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("启用本地车况异常提醒", isOn: $thresholds.enabled)
                } footer: {
                    Text("开启后，若胎压、12V 蓄电池电压、纯电续航或油量触发下方阈值，车辆信息页将自动高亮提醒。")
                }
                .auroraListRow()

                if thresholds.enabled {
                    Section("四轮胎压安全区间（bar）") {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("低胎压提醒阈值")
                                Spacer()
                                Text(String(format: "%.2f bar", thresholds.minTirePressureBar))
                                    .monospacedDigit()
                                    .foregroundStyle(AuroraFeature.vehicle.color)
                            }
                            Slider(value: $thresholds.minTirePressureBar, in: 1.80...2.65, step: 0.05)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("高胎压提醒阈值")
                                Spacer()
                                Text(String(format: "%.2f bar", thresholds.maxTirePressureBar))
                                    .monospacedDigit()
                                    .foregroundStyle(AuroraFeature.vehicle.color)
                            }
                            Slider(value: $thresholds.maxTirePressureBar, in: 2.75...3.60, step: 0.05)
                        }
                    }
                    .auroraListRow()

                    Section("蓄电池与能源提醒") {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("12V 小电瓶低电压阈值")
                                Spacer()
                                Text(String(format: "%.1f V", thresholds.minLowVoltageV))
                                    .monospacedDigit()
                                    .foregroundStyle(AuroraFeature.remote.color)
                            }
                            Slider(value: $thresholds.minLowVoltageV, in: 11.0...13.0, step: 0.1)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("纯电低续航提醒（0 为关闭）")
                                Spacer()
                                Text(thresholds.minEvRangeKm <= 0 ? "已关闭" : String(format: "%.0f km", thresholds.minEvRangeKm))
                                    .monospacedDigit()
                                    .foregroundStyle(AuroraFeature.vehicle.color)
                            }
                            Slider(value: $thresholds.minEvRangeKm, in: 0...100, step: 5)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("低油量提醒（0 为关闭）")
                                Spacer()
                                Text(thresholds.minFuelPct <= 0 ? "已关闭" : String(format: "%.0f%%", thresholds.minFuelPct))
                                    .monospacedDigit()
                                    .foregroundStyle(AuroraFeature.remote.color)
                            }
                            Slider(value: $thresholds.minFuelPct, in: 0...40, step: 5)
                        }
                    }
                    .auroraListRow()

                    Section {
                        Button("恢复默认推荐阈值") {
                            thresholds = .default
                            AuroraHaptics.tap()
                        }
                    }
                    .auroraListRow()
                }
            }
            .auroraListBackground()
            .auroraAccent(AuroraFeature.vehicle.color)
            .navigationTitle("车况提醒阈值")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}
