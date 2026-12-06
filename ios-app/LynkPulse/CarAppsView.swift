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
    @State private var searchText = ""
    @State private var appFilter: AppFilter = .all
    @State private var pendingUninstallApp: CarInstalledApp?
    @State private var pendingClearDataApp: CarInstalledApp?
    @State private var showHudEnableConfirm = false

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
            VStack(spacing: 20) {
                spaceSection
                if let status = store.carMaintenanceStatus {
                    healthSection(status)
                } else if let note = store.carMaintenanceNote {
                    noteCard(note)
                }
                if !store.carThirdPartyApps.isEmpty {
                    appsSection
                }
            }
            .padding(.horizontal, AuroraMetrics.pagePadding)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .background(AuroraBackdrop())
        .auroraAccent(AuroraFeature.apps.color)
        .navigationTitle("车机应用管理")
        .searchable(text: $searchText, prompt: "搜索应用名或包名")
        .onAppear {
            if store.selectedUserId == AppSessionStore.defaultUserSentinel {
                store.selectedUserId = store.connectedDeviceInfo?.users.first?.id ?? 12
            }
            if store.connectedDeviceInfo != nil && store.carThirdPartyApps.isEmpty && !store.isRefreshingCarApps {
                store.refreshCarAppsAndHealth()
            }
        }
        .confirmationDialog(
            "确认清除该第三方应用的数据？",
            isPresented: Binding(
                get: { pendingClearDataApp != nil },
                set: { if !$0 { pendingClearDataApp = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let app = pendingClearDataApp {
                Button("清除数据（\(app.displayName)）", role: .destructive) {
                    store.clearCarAppData(app)
                    pendingClearDataApp = nil
                }
            }
            Button("取消", role: .cancel) {
                pendingClearDataApp = nil
            }
        } message: {
            if let app = pendingClearDataApp {
                Text("将对 user \(activeUserId) 执行 `pm clear --user \(activeUserId) \(app.packageName)`，会清空登录态与缓存设置。")
            }
        }
        .confirmationDialog(
            "确认从 user \(activeUserId) 卸载该第三方应用？",
            isPresented: Binding(
                get: { pendingUninstallApp != nil },
                set: { if !$0 { pendingUninstallApp = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let app = pendingUninstallApp {
                Button("卸载 \(app.displayName)", role: .destructive) {
                    store.uninstallThirdPartyApp(app)
                    pendingUninstallApp = nil
                }
            }
            Button("取消", role: .cancel) {
                pendingUninstallApp = nil
            }
        } message: {
            if let app = pendingUninstallApp {
                Text("将仅执行标准 `pm uninstall --user \(activeUserId) \(app.packageName)`，绝不触碰系统应用。")
            }
        }
        .confirmationDialog(
            "确认安全开启 LIGHTBOX HUD 通知无障碍？",
            isPresented: $showHudEnableConfirm,
            titleVisibility: .visible
        ) {
            Button("确认增量开启（保留现有服务）") {
                store.enableCarHudAccessibility()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("该操作会先读取车机当前已启用的无障碍服务列表，仅增量追加 LIGHTBOX HUD 服务并回读校验，不会覆盖原有无障碍设置。")
        }
    }

    // MARK: - Space (hero)

    @ViewBuilder
    private var spaceSection: some View {
        if let info = store.connectedDeviceInfo {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 14) {
                    AuroraIconBadge(
                        systemImage: "car.fill",
                        colors: AuroraFeature.apps.badge,
                        size: 52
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
                .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: AuroraMetrics.radiusMD, style: .continuous))

                Button {
                    store.refreshCarAppsAndHealth()
                } label: {
                    HStack(spacing: 8) {
                        if store.isRefreshingCarApps {
                            ProgressView()
                        } else {
                            Image(systemName: "arrow.clockwise.circle.fill")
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
            AuroraIconBadge(
                systemImage: failed ? "exclamationmark.triangle.fill" : "info.circle.fill",
                colors: failed ? AuroraFeature.dashcam.badge : AuroraFeature.apps.badge,
                size: 34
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
                title: "LIGHTBOX 套件体检",
                subtitle: "user \(status.userId)"
            )

            AuroraGroupedCard {
                SuiteStatusRow(
                    icon: "lightbulb.fill",
                    colors: AuroraFeature.lights.badge,
                    title: "LIGHTBOX MAX",
                    installed: status.lightboxInstalled,
                    version: maxVersionText
                )
                AuroraInsetDivider()
                SuiteStatusRow(
                    icon: "rectangle.topthird.inset.filled",
                    colors: AuroraFeature.remote.badge,
                    title: "LIGHTBOX 吸顶屏",
                    installed: status.rearInstalled,
                    version: status.rearVersionName.map { "v\($0)" }
                )
                AuroraInsetDivider()
                SuiteStatusRow(
                    icon: "photo.fill",
                    colors: AuroraFeature.install.badge,
                    title: "LIGHTBOX 壁纸",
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
                        showHudEnableConfirm = true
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

            Picker("筛选", selection: $appFilter) {
                ForEach(AppFilter.allCases) { item in
                    Text(item.rawValue).tag(item)
                }
            }
            .pickerStyle(.segmented)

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
                            onClearData: { pendingClearDataApp = pair.element },
                            onUninstall: { pendingUninstallApp = pair.element }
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

    private var badgeIcon: String {
        if !app.isInstalled { return "exclamationmark.triangle.fill" }
        if app.isLightboxFamily { return "lightbulb.fill" }
        return "square.grid.2x2.fill"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                AuroraIconBadge(systemImage: badgeIcon, colors: badgeColors, size: 40)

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
    let icon: String
    let colors: [Color]
    let title: String
    let installed: Bool
    let version: String?

    var body: some View {
        HStack(spacing: 12) {
            AuroraIconBadge(systemImage: icon, colors: colors, size: 34)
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
