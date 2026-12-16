import SwiftUI
import UIKit

struct CarAppsView: View {
    enum AppFilter: String, CaseIterable, Identifiable {
        case all = "全部"
        case installed = "已安装"
        case residue = "卸载残留"
        var id: String { rawValue }
    }

    @ObservedObject var store: AppSessionStore
    @Environment(\.colorScheme) private var scheme
    @State private var searchText = ""
    @State private var appFilter: AppFilter = .all
    @State private var activeDialog: CarAppsDialog?

    private enum CarAppsDialog {
        case clearData(CarInstalledApp)
        case uninstall(CarInstalledApp)
        case enableHud
    }

    private var accent: Color { AuroraFeature.apps.color }

    private var filteredApps: [CarInstalledApp] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return store.carThirdPartyApps.filter { app in
            switch appFilter {
            case .all: break
            case .installed: guard app.isInstalled else { return false }
            case .residue: guard !app.isInstalled else { return false }
            }
            guard !query.isEmpty else { return true }
            return app.displayName.localizedCaseInsensitiveContains(query)
                || app.packageName.localizedCaseInsensitiveContains(query)
        }
    }

    private var activeUserId: Int {
        store.selectedUserId == AppSessionStore.defaultUserSentinel ? 12 : store.selectedUserId
    }

    var body: some View {
        ScrollView {
            VStack(spacing: AuroraMetrics.pageSpacing) {
                spaceSection
                if store.isRefreshingCarApps && store.carMaintenanceStatus == nil && store.carThirdPartyApps.isEmpty {
                    AuroraSkeletonCard(message: "正在扫描 user \(activeUserId) 应用与权限状态…", rows: 3)
                } else if let status = store.carMaintenanceStatus {
                    healthSection(status)
                } else if let note = store.carMaintenanceNote {
                    noteCard(note)
                }
                if !store.carThirdPartyApps.isEmpty {
                    appsSection
                }
            }
            .auroraPageContainer(topPadding: 10, bottomPadding: 28)
        }
        .background(AuroraBackdrop())
        .auroraAccent(AuroraFeature.apps.color)
        .navigationTitle("车机应用管理")
        .searchable(text: $searchText, prompt: "搜索应用名或包名")
        .onAppear {
            if let users = store.connectedDeviceInfo?.users, !users.isEmpty {
                if !users.contains(where: { $0.id == store.selectedUserId }) {
                    store.selectedUserId = users.first(where: { $0.id == 12 })?.id ?? users[0].id
                }
            } else if store.selectedUserId == AppSessionStore.defaultUserSentinel {
                store.selectedUserId = 12
            }
            if store.connectedDeviceInfo != nil && store.carThirdPartyApps.isEmpty && !store.isRefreshingCarApps {
                store.refreshCarAppsAndHealth()
            }
        }
        .confirmationDialog(
            dialogTitle,
            isPresented: Binding(
                get: { activeDialog != nil },
                set: { if !$0 { activeDialog = nil } }
            ),
            titleVisibility: .visible
        ) {
            switch activeDialog {
            case .clearData(let app):
                Button("清除数据（\(app.displayName)）", role: .destructive) {
                    store.clearCarAppData(app)
                    activeDialog = nil
                }
            case .uninstall(let app):
                Button("卸载 \(app.displayName)", role: .destructive) {
                    store.uninstallThirdPartyApp(app)
                    activeDialog = nil
                }
            case .enableHud:
                Button("确认增量开启（保留现有服务）") {
                    store.enableCarHudAccessibility()
                    activeDialog = nil
                }
            case nil:
                EmptyView()
            }
            Button("取消", role: .cancel) {
                activeDialog = nil
            }
        } message: {
            Text(dialogMessage)
        }
    }

    private var dialogTitle: String {
        switch activeDialog {
        case .clearData: return "确认清除该第三方应用的数据？"
        case .uninstall: return "确认从 user \(activeUserId) 卸载该第三方应用？"
        case .enableHud: return "确认安全开启车机 HUD 通知无障碍？"
        case nil: return ""
        }
    }

    private var dialogMessage: String {
        switch activeDialog {
        case .clearData(let app):
            return "将对 user \(activeUserId) 执行 `pm clear --user \(activeUserId) \(app.packageName)`，会清空登录态与缓存设置。"
        case .uninstall(let app):
            return "将仅执行标准 `pm uninstall --user \(activeUserId) \(app.packageName)`，绝不触碰系统应用。"
        case .enableHud:
            return "该操作会先读取车机当前已启用的无障碍服务列表，仅增量追加车机 HUD 服务并回读校验，不会覆盖原有无障碍设置。"
        case nil:
            return ""
        }
    }

    // MARK: - Space (hero)

    @ViewBuilder
    private var spaceSection: some View {
        if let info = store.connectedDeviceInfo {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 14) {
                    AuroraGlyphTile(
                        .vehicle,
                        size: .s52,
                        tint: AuroraFeature.apps.color
                    )
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(info.manufacturer) \(info.model)")
                            .font(.title3.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Text("Android \(info.androidVersion)")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    AuroraStatusPill(text: "已连接", tint: AuroraColor.success)
                }

                HStack {
                    Text("管理目标空间")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 8)
                    Picker("管理目标空间", selection: $store.selectedUserId) {
                        if info.users.isEmpty {
                            Text("中控屏（user 12）").tag(12)
                            Text("副驾屏（user 13）").tag(13)
                            Text("后排吸顶屏（user 100）").tag(100)
                            Text("后排屏（user 10）").tag(10)
                            Text("系统主空间（user 0）").tag(0)
                        } else {
                            ForEach(info.users) { user in
                                Text(user.displayLabel).tag(user.id)
                            }
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(AuroraSurface.warmTint(scheme), in: RoundedRectangle(cornerRadius: AuroraMetrics.radiusMD, style: .continuous))

                Button {
                    store.refreshCarAppsAndHealth()
                } label: {
                    HStack(spacing: 8) {
                        if store.isRefreshingCarApps {
                            AuroraInlineSpinner(onPrimary: true)
                        } else {
                            Image(aurora: .refresh)
                        }
                        Text(store.isRefreshingCarApps ? "正在读取 user \(activeUserId) 应用与权限状态…" : "扫描 user \(activeUserId) 应用与权限体检")
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(AuroraButtonStyle(kind: .primary))
                .disabled(store.isRefreshingCarApps)
            }
            .padding(18)
            .auroraHeroCard()
        } else {
            AuroraEmptyState(
                icon: "square.grid.2x2.fill",
                title: "尚未连接车机",
                message: "请先在「车机安装」页连接车机 ADB，即可管理各屏第三方应用与权限状态。"
            )
            .auroraCard(cornerRadius: AuroraMetrics.radiusXL)
        }
    }

    private func noteCard(_ note: String) -> some View {
        let failed = note.contains("失败")
        return HStack(alignment: .top, spacing: 12) {
            AuroraGlyphTile(
                failed ? .warning : .info,
                size: .s34,
                tint: failed ? AuroraFeature.dashcam.color : AuroraFeature.apps.color,
                selected: true
            )
            VStack(alignment: .leading, spacing: 3) {
                Text("状态提示")
                    .font(.subheadline.weight(.semibold))
                Text(note)
                    .font(.footnote)
                    .foregroundStyle(failed ? AuroraColor.danger : Color.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(AuroraMetrics.cardPadding + 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .auroraCard()
    }

    // MARK: - Health

    @ViewBuilder
    private func healthSection(_ status: CarMaintenanceStatus) -> some View {
        let maxVersionText: String? = status.lightboxVersionName.map { name in
            if let code = status.lightboxVersionCode {
                return "v\(name) (\(code))"
            }
            return "v\(name)"
        }

        VStack(alignment: .leading, spacing: 12) {
            AuroraSectionHeader(
                title: "车机互联套件体检",
                subtitle: "user \(status.userId)"
            )

            AuroraGroupedCard {
                SuiteStatusRow(
                    symbol: .lights,
                    colors: AuroraFeature.lights.badge,
                    title: "车机主程序（中控）",
                    installed: status.lightboxInstalled,
                    version: maxVersionText
                )
                AuroraInsetDivider()
                SuiteStatusRow(
                    symbol: .installer,
                    colors: AuroraFeature.remote.badge,
                    title: "后排吸顶屏服务",
                    installed: status.rearInstalled,
                    version: status.rearVersionName.map { "v\($0)" }
                )
                AuroraInsetDivider()
                SuiteStatusRow(
                    symbol: .wallpaper,
                    colors: AuroraFeature.install.badge,
                    title: "动态壁纸组件",
                    installed: status.wallpaperInstalled,
                    version: status.wallpaperVersionName.map { "v\($0)" }
                )
            }

            if status.lightboxInstalled || status.rearInstalled {
                AuroraGroupedCard {
                    if status.lightboxInstalled {
                        PermissionBadgeRow(
                            title: "中控悬浮窗权限（SYSTEM_ALERT_WINDOW）",
                            ok: status.lightboxOverlayAllowed
                        )
                    }
                    if status.rearInstalled {
                        if status.lightboxInstalled {
                            AuroraInsetDivider(leading: 14)
                        }
                        PermissionBadgeRow(
                            title: "后排全屏小按钮权限",
                            ok: status.rearOverlayAllowed
                        )
                    }
                    if status.lightboxInstalled {
                        AuroraInsetDivider(leading: 14)
                        PermissionBadgeRow(
                            title: "HUD 通知无障碍服务",
                            ok: status.hudAccessibilityEnabled,
                            detail: status.hudAccessibilityDeclared ? nil : "当前版本未声明"
                        )
                    }
                }
            }

            VStack(spacing: 10) {
                Button {
                    store.repairCarLightboxPermissions()
                } label: {
                    Label("修复悬浮窗与服务", systemImage: "wrench.and.screwdriver")
                }
                .buttonStyle(AuroraButtonStyle(kind: .primary))
                .disabled(store.isRefreshingCarApps || (!status.lightboxInstalled && !status.rearInstalled))

                if status.lightboxInstalled && status.hudAccessibilityDeclared && !status.hudAccessibilityEnabled && status.userId <= 99 {
                    Button {
                        activeDialog = .enableHud
                    } label: {
                        Label("开启 HUD 无障碍", systemImage: "accessibility")
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .secondary))
                    .disabled(store.isRefreshingCarApps)
                }
            }

            if let note = store.carMaintenanceNote {
                Text(note)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
            }
        }
    }

    // MARK: - Apps

    private var appsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            AuroraSectionHeader(
                title: "第三方应用",
                subtitle: "共 \(filteredApps.count) 个"
            )

            AuroraSegmented(
                selection: $appFilter,
                options: AppFilter.allCases.map { ($0, $0.rawValue) }
            )

            if filteredApps.isEmpty {
                AuroraEmptyState(
                    icon: "magnifyingglass",
                    title: "没有匹配的应用",
                    message: "换一个筛选条件或搜索词试试。",
                    compact: true
                )
                .auroraCard()
            } else {
                AuroraGroupedCard {
                    ForEach(Array(filteredApps.enumerated()), id: \.element.id) { pair in
                        if pair.offset > 0 {
                            AuroraInsetDivider()
                        }
                        CarAppRow(
                            app: pair.element,
                            disabled: store.isRefreshingCarApps,
                            onClearData: { activeDialog = .clearData(pair.element) },
                            onUninstall: { activeDialog = .uninstall(pair.element) }
                        )
                    }
                }
            }
        }
    }
}

private struct CarAppRow: View {
    let app: CarInstalledApp
    let disabled: Bool
    let onClearData: () -> Void
    let onUninstall: () -> Void

    private var badgeColors: [Color] {
        if !app.isInstalled { return AuroraFeature.remote.badge }
        if app.isLightboxFamily { return AuroraFeature.lights.badge }
        return AuroraFeature.apps.badge
    }

    private var badgeSymbol: AuroraSymbol {
        if !app.isInstalled { return .warning }
        if app.isLightboxFamily { return .lights }
        return .apps
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                AuroraGlyphTile(badgeSymbol, size: .s38, tint: (badgeColors.last ?? AuroraColor.brand))

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(app.displayName)
                            .font(.body.weight(.semibold))
                            .lineLimit(1)
                        if app.isLightboxFamily {
                            AuroraStatusPill(text: "官方套件", tint: AuroraFeature.lights.color, showDot: false)
                        }
                        if !app.isInstalled {
                            AuroraStatusPill(text: "卸载残留", tint: AuroraColor.warning, showDot: false)
                        }
                    }
                    Text(app.packageName)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 8) {
                Spacer(minLength: 0)
                if app.isInstalled {
                    Button(action: onClearData) {
                        Text("清数据")
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact, fullWidth: false))
                    .disabled(disabled)
                }
                Button(role: .destructive, action: onUninstall) {
                    Text(app.isInstalled ? "卸载" : "清理")
                }
                .buttonStyle(AuroraButtonStyle(kind: .danger, size: .compact, fullWidth: false))
                .disabled(disabled)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }
}

private struct SuiteStatusRow: View {
    let symbol: AuroraSymbol
    let colors: [Color]
    let title: String
    let installed: Bool
    let version: String?

    var body: some View {
        HStack(spacing: 12) {
            AuroraGlyphTile(symbol, size: .s34, tint: (colors.last ?? AuroraColor.brand))
                .opacity(installed ? 1 : 0.5)
            Text(title)
                .font(.body)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Spacer(minLength: 8)
            if installed {
                AuroraStatusPill(text: version ?? "已安装", tint: AuroraColor.success, showDot: false)
            } else {
                Text("未安装")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }
}

private struct PermissionBadgeRow: View {
    let title: String
    let ok: Bool
    var detail: String? = nil

    var body: some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.subheadline)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 8)
            if let detail {
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Label(ok ? "已开启" : "未开启", systemImage: ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(ok ? AuroraColor.success : AuroraColor.warning)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }
}
