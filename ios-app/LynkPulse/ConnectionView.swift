import Foundation
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct ConnectionView: View {
    @ObservedObject var store: AppSessionStore

    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @FocusState private var editing: Field?
    @State private var pickingAPK = false
    @State private var documentsFiles: [URL] = []
    @State private var pendingUninstallKind: OfficialCarPackageKind?
    @State private var showADBAdvanced = false

    private enum Field { case host, port }

    private var isConnected: Bool {
        store.connectedDeviceInfo != nil
    }

    private var resolvedRearUserId: Int {
        store.resolvedRearUserId
    }

    private var installedCarVersionText: String? {
        if let v = CarVersionComparator.normalize(store.carMaintenanceStatus?.lightboxVersionName) {
            return v
        }
        return CarVersionComparator.normalize(store.boundVehicle?.lightboxVersion)
    }

    private var installedCarVersionCode: Int? {
        store.carMaintenanceStatus?.lightboxVersionCode
    }

    private var latestCarVersionText: String? {
        if let v = CarVersionComparator.normalize(store.otaMetadata[.lightboxMax]?.versionName) {
            return v
        }
        return CarVersionComparator.normalize(store.boundVehicle?.lightboxLatestVersion)
    }

    private var latestCarVersionCode: Int? {
        if let code = store.otaMetadata[.lightboxMax]?.versionCode, code > 0 {
            return code
        }
        if let code = store.boundVehicle?.lightboxLatestVersionCode, code > 0 {
            return code
        }
        return nil
    }

    private var carUpdateAvailable: Bool {
        CarVersionComparator.isUpdateAvailable(
            installed: installedCarVersionText,
            installedCode: installedCarVersionCode,
            latest: latestCarVersionText,
            latestCode: latestCarVersionCode,
            cloudUpdateHint: store.boundVehicle?.lightboxUpdateAvailable == true
        )
    }

    var body: some View {
        ScrollView {
            VStack(spacing: AuroraMetrics.pageSpacing) {
                adbConnectionCard
                if store.boundVehicle != nil || store.otaMetadata[.lightboxMax] != nil {
                    carVersionComparisonCard
                }
                if let info = store.connectedDeviceInfo {
                    deviceInfoSection(info)
                }
                installProgressFeedback
                official4StepCardsSection
                otherAppsSection
                preFlightSafetyCard
            }
            .auroraPageContainer(topPadding: 10, bottomPadding: 28)
        }
        .background(AuroraBackdrop())
        .auroraAccent(AuroraColor.brand)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("完成") { editing = nil }
            }
        }
        .sheet(isPresented: $pickingAPK) {
            DocumentAPKPicker(
                onPick: { url in
                    pickingAPK = false
                    store.importCustomAPK(from: url)
                },
                onCancel: {
                    pickingAPK = false
                }
            )
        }
        .onAppear {
            store.refreshNetworkInfo()
            store.reloadCachedOfficialAPKs()
            documentsFiles = LocalInspection.listDocumentsFiles()
            if store.otaMetadata.isEmpty && !store.isCheckingOTA {
                store.refreshOfficialCatalog()
            }
        }
        .confirmationDialog(
            "彻底卸载并清理多空间残留？",
            isPresented: Binding(
                get: { pendingUninstallKind != nil },
                set: { if !$0 { pendingUninstallKind = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let kind = pendingUninstallKind {
                Button("彻底卸载 \(kind.title)", role: .destructive) {
                    pendingUninstallKind = nil
                    store.uninstallOfficialPackage(kind)
                }
            }
            Button("取消", role: .cancel) { pendingUninstallKind = nil }
        } message: {
            Text("将从车机全部用户空间（user 0 / 10 / 12 / 13 / 100）卸载该组件，用于解决覆盖安装签名冲突问题。")
        }
    }

    // MARK: - 1. Wireless ADB Connection Card

    private var adbConnectionCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                AuroraGlyphTile(
                    isConnected ? .shieldCheck : .installer,
                    size: .s44,
                    tint: isConnected ? AuroraColor.success : AuroraColor.brand,
                    selected: isConnected
                )

                VStack(alignment: .leading, spacing: 3) {
                    Text(isConnected ? "车机无线调试已连接" : "连接车机无线调试")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.primary)
                    Text("本机局域网 IP：\(store.localWiFiIP ?? "未检测到 Wi-Fi")")
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 6)

                AuroraStatusPill(
                    text: isConnected ? "已认证" : "待连接",
                    tint: isConnected ? AuroraColor.success : AuroraColor.warning,
                    pulsing: isConnected
                )
            }

            HStack(spacing: 10) {
                Button {
                    AuroraHaptics.firm()
                    store.startDiscovery(fullSubnet: false)
                } label: {
                    HStack(spacing: 6) {
                        if store.isScanning {
                            AuroraInlineSpinner(onPrimary: true)
                        } else {
                            Image(systemName: "dot.radiowaves.left.and.right")
                        }
                        Text(store.isScanning ? "正在扫描热点网关…" : "自动发现车机")
                    }
                }
                .buttonStyle(AuroraButtonStyle(kind: .primary, size: .compact))
                .disabled(store.isScanning)

                Button {
                    withAnimation(AuroraMotion.gentle) {
                        showADBAdvanced.toggle()
                    }
                } label: {
                    Text(showADBAdvanced ? "收起手动" : "手动地址")
                }
                .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact, fullWidth: false))
            }

            if !store.discoveredTargets.isEmpty {
                VStack(spacing: 8) {
                    ForEach(store.discoveredTargets) { target in
                        Button {
                            store.selectTarget(target)
                            store.connectAuthenticated()
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "car.fill")
                                    .font(.caption)
                                    .foregroundStyle(AuroraColor.brand)
                                Text("\(target.host):\(target.port)")
                                    .font(.caption.monospaced().weight(.semibold))
                                    .foregroundStyle(.primary)
                                Text(target.source.rawValue)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text("连接")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(AuroraColor.brand)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(AuroraSurface.warmTint(scheme), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(AuroraPressStyle(scale: 0.98))
                    }
                }
            }

            if showADBAdvanced || !store.host.isEmpty {
                VStack(spacing: 10) {
                    HStack(spacing: 8) {
                        TextField("车机 IP（如 192.168.43.1）", text: $store.host)
                            .keyboardType(.decimalPad)
                            .focused($editing, equals: .host)
                            .font(.subheadline.monospaced())
                            .auroraField()

                        TextField("端口", text: $store.port)
                            .keyboardType(.numberPad)
                            .focused($editing, equals: .port)
                            .font(.subheadline.monospaced())
                            .frame(width: 82)
                            .auroraField()
                    }

                    HStack(spacing: 8) {
                        Button {
                            editing = nil
                            store.connectAuthenticated()
                        } label: {
                            Text(isConnected ? "重新握手认证" : "ADB 握手连接")
                        }
                        .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact))
                        .disabled(store.endpoint == nil)

                        Button {
                            editing = nil
                            store.startDiscovery(fullSubnet: true)
                        } label: {
                            Text("全网段 /24")
                        }
                        .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact, fullWidth: false))
                        .disabled(store.isScanning)

                        if isConnected {
                            Button(role: .destructive) {
                                store.disconnect()
                            } label: {
                                Text("断开")
                            }
                            .buttonStyle(AuroraButtonStyle(kind: .danger, size: .compact, fullWidth: false))
                        } else {
                            Button {
                                editing = nil
                                store.runReadOnlyProbe()
                            } label: {
                                if store.isProbing {
                                    AuroraInlineSpinner()
                                } else {
                                    Text("只读探测")
                                }
                            }
                            .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact, fullWidth: false))
                            .disabled(store.endpoint == nil || store.isProbing)
                        }
                    }

                    if let probeResult = store.probeResult {
                        statusNotice(probeResult, isError: store.probeFailed)
                    }
                }
            }

            if case .connecting(let detail) = store.connectionState {
                HStack(spacing: 8) {
                    AuroraInlineSpinner()
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else if case .failed(let message) = store.connectionState {
                statusNotice(message, isError: true)
            }
        }
        .padding(16)
        .auroraHeroCard(cornerRadius: AuroraMetrics.radiusLG)
    }

    // MARK: - 1.5 Car Version Comparison & Changelog Card (v2.3)

    private var carVersionComparisonCard: some View {
        let installedTag = CarVersionComparator.displayTag(installedCarVersionText)
        let latestTag = CarVersionComparator.displayTag(latestCarVersionText)
        let notes = store.boundVehicle?.lightboxLatestNotes.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let meta = store.otaMetadata[.lightboxMax]
        let cached = store.cachedOfficialAPKs[.lightboxMax]
        let hasNewerOnline: Bool = {
            guard let meta, let cached else { return false }
            return meta.versionCode > cached.versionCode && meta.versionCode > 0
        }()
        let canPushCachedNow = cached != nil && isConnected && !hasNewerOnline
        let isLargePackage = (meta?.size ?? cached?.size ?? 0) >= 100_000_000
        let versionLayout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 10))

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                AuroraGlyphTile(
                    .carUpdate,
                    size: .s44,
                    tint: carUpdateAvailable ? AuroraColor.brand : AuroraColor.success,
                    selected: carUpdateAvailable
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text("车机版本与日志")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Text(store.boundVehicle?.displayName ?? "车机主程序（中控屏）")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 6)
                AuroraStatusPill(
                    text: carUpdateAvailable ? "可升级" : (installedTag != nil ? "已最新" : "在线可下"),
                    tint: carUpdateAvailable ? AuroraColor.warning : AuroraColor.success,
                    showDot: false
                )
            }

            versionLayout {
                VStack(alignment: .leading, spacing: 3) {
                    Text("车机当前版本")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(installedTag ?? "待读取")
                        .font(.subheadline.monospacedDigit().weight(.bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(AuroraSurface.warmTint(scheme), in: RoundedRectangle(cornerRadius: AuroraMetrics.radiusSM, style: .continuous))

                if !dynamicTypeSize.isAccessibilitySize {
                    Image(systemName: "arrow.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AuroraColor.brand)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text("官方最新版本")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(latestTag ?? "查询中")
                        .font(.subheadline.monospacedDigit().weight(.bold))
                        .foregroundStyle(carUpdateAvailable ? AuroraColor.brand : AuroraColor.success)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(
                    (carUpdateAvailable ? AuroraColor.brandTint : AuroraSurface.warmTint(scheme)),
                    in: RoundedRectangle(cornerRadius: AuroraMetrics.radiusSM, style: .continuous)
                )
            }

            if !notes.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("更新说明")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(notes)
                        .font(.caption)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AuroraSurface.warmTint(scheme), in: RoundedRectangle(cornerRadius: AuroraMetrics.radiusSM, style: .continuous))
            }

            if isLargePackage {
                let pkgSizeText = ByteCountFormatter.string(fromByteCount: meta?.size ?? cached?.size ?? 0, countStyle: .file)
                HStack(alignment: .top, spacing: 6) {
                    Image(aurora: .info)
                        .font(.caption)
                        .foregroundStyle(AuroraColor.brand)
                        .padding(.top, 1)
                    Text("新版车机安装包体积较大（约 \(pkgSizeText)），建议先在 5G / 家庭 Wi-Fi 预下载缓存，上车推送安装期间请保持屏幕常亮。")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if carUpdateAvailable {
                Button {
                    AuroraHaptics.firm()
                    if canPushCachedNow {
                        store.selectedUserId = 12
                        store.installOfficialPackage(.lightboxMax)
                    } else {
                        store.downloadOfficialPackage(.lightboxMax)
                    }
                } label: {
                    Text(
                        canPushCachedNow
                            ? "立即推送更新到中控屏（\(CarVersionComparator.displayTag(cached?.versionName) ?? "")）"
                            : "下载新版车机主程序\(latestTag.map { " \($0)" } ?? "")"
                    )
                }
                .buttonStyle(AuroraButtonStyle(kind: .primary, size: .compact))
                .disabled(store.downloadingKind != nil || store.isInstalling)
            }
        }
        .padding(16)
        .auroraCard(cornerRadius: AuroraMetrics.radiusLG, accent: carUpdateAvailable)
    }

    private func deviceInfoSection(_ info: ADBDeviceInfo) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            AuroraSectionHeader(
                title: "已连接车机与维护",
                subtitle: "ADB 已认证 · 可直接清理车机残留缓存与多空间卸载"
            )
            .padding(.horizontal, 2)

            VStack(alignment: .leading, spacing: 8) {
                AuroraInfoRow(label: "已连车机", value: "\(info.manufacturer) \(info.model)")
                AuroraRowDivider()
                AuroraInfoRow(label: "系统与分辨率", value: "Android \(info.androidVersion) · \(info.screenSize)")

                if !info.users.isEmpty {
                    AuroraRowDivider()
                    VStack(alignment: .leading, spacing: 3) {
                        Text("检测到的用户空间")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(info.users.map(\.displayLabel).joined(separator: " · "))
                            .font(.caption2.monospaced())
                            .foregroundStyle(.primary)
                            .textSelection(.enabled)
                    }
                    .padding(.vertical, 2)
                }

                if !info.lightboxPackages.isEmpty {
                    AuroraRowDivider()
                    VStack(alignment: .leading, spacing: 3) {
                        Text("车机已安装互联套件")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(info.lightboxPackages.joined(separator: "\n"))
                            .font(.caption2.monospaced())
                            .foregroundStyle(.primary)
                            .textSelection(.enabled)
                    }
                    .padding(.vertical, 2)
                }

                AuroraRowDivider()

                HStack(spacing: 10) {
                    Button {
                        AuroraHaptics.firm()
                        store.cleanCarResidualCache()
                    } label: {
                        Label("清理车机残留缓存", aurora: .cleanCache)
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact))
                    .disabled(store.isInstalling)

                    Menu {
                        ForEach(OfficialCarPackageKind.allCases) { kind in
                            Button(role: .destructive) {
                                pendingUninstallKind = kind
                            } label: {
                                Label("彻底卸载 \(kind.title)", aurora: .uninstall)
                            }
                        }
                    } label: {
                        Label("多空间彻底卸载", aurora: .uninstall)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AuroraColor.danger)
                            .padding(.horizontal, 12)
                            .frame(height: 44)
                            .background(AuroraColor.dangerSoftFill, in: Capsule())
                            .overlay(Capsule().stroke(AuroraColor.dangerSoftStroke, lineWidth: AuroraStroke.hairline))
                    }
                    .disabled(store.isInstalling)
                }
                .padding(.top, 2)
            }
            .padding(16)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        }
    }

    // MARK: - 2. Official 4-Step Install Cards (Single Unified Section, No Duplicates)

    private var official4StepCardsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                AuroraSectionHeader(
                    title: "车机互联组件",
                    subtitle: "建议提前在 5G / 家庭 Wi-Fi 下查新版并缓存，上车连热点后一键安装"
                )
                Spacer(minLength: 8)
                if store.isCheckingOTA {
                    HStack(spacing: 5) {
                        AuroraInlineSpinner()
                        Text("查询中")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(AuroraSurface.warmTint(scheme), in: Capsule())
                } else {
                    Button {
                        AuroraHaptics.tap()
                        store.refreshOfficialCatalog()
                    } label: {
                        Label("查新版", systemImage: "arrow.clockwise")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact, fullWidth: false))
                    .disabled(store.downloadingKind != nil)
                }
            }
            .padding(.horizontal, 2)

            // Card A: 车机主程序（中控屏）
            officialStepCard(
                kind: .lightboxMax,
                eyebrow: nil,
                headline: "车机主程序（中控屏）",
                description: "自动获取适配当前车机的正式版本，保留原有设置并自动补开悬浮窗权限",
                targetUser: 12,
                showReadRearButton: false
            )

            // Card B: 后排娱乐屏版本
            officialStepCard(
                kind: .lightboxRear,
                eyebrow: "后排娱乐屏 · 目标空间 user \(resolvedRearUserId)",
                headline: "后排吸顶屏版本",
                description: "连接后排娱乐屏热点，自动识别后排空间（100 / 10 / 0）安装或更新吸顶屏版本",
                targetUser: resolvedRearUserId,
                showReadRearButton: true
            )

            // Card C: 动态壁纸组件
            officialStepCard(
                kind: .lightboxWallpaper,
                eyebrow: nil,
                headline: "车机动态壁纸组件",
                description: "配合中控车机端使用的动态视频壁纸服务组件",
                targetUser: 12,
                showReadRearButton: false
            )

            if let downloading = store.downloadingKind {
                VStack(alignment: .leading, spacing: 8) {
                    AuroraProgressBar(value: store.downloadProgress, showPercentage: true)
                    HStack {
                        Text(store.downloadStatus ?? "正在下载 \(downloading.title)…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("取消", role: .destructive) { store.cancelDownload() }
                            .font(.caption.weight(.semibold))
                    }
                }
                .padding(14)
                .auroraCard(cornerRadius: AuroraMetrics.radiusMD)
            } else if let status = store.downloadStatus {
                statusNotice(status, isError: store.downloadFailed)
            }

            if let otaError = store.otaError {
                statusNotice(otaError, isError: true)
            }
        }
    }

    private func officialStepCard(
        kind: OfficialCarPackageKind,
        eyebrow: String?,
        headline: String,
        description: String,
        targetUser: Int,
        showReadRearButton: Bool
    ) -> some View {
        let cached = store.cachedOfficialAPKs[kind]
        let meta = store.otaMetadata[kind]
        let hasNewerOnline: Bool = {
            guard let meta, let cached else { return false }
            return meta.versionCode > cached.versionCode && meta.versionCode > 0
        }()

        return VStack(alignment: .leading, spacing: 14) {
            if let eyebrow {
                Text(eyebrow)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AuroraColor.success)
            }

            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(headline)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.primary)
                    Text(description)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                if hasNewerOnline {
                    AuroraStatusPill(text: "有新版", tint: AuroraColor.warning, showDot: false)
                } else if let cached {
                    AuroraStatusPill(text: "已缓存 v\(cached.versionName)", tint: AuroraColor.success, showDot: false)
                }
            }

            VStack(spacing: 7) {
                HStack {
                    Text("在线最新版本")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if let meta {
                        Text("v\(meta.versionName) (build \(meta.versionCode)) · \(ByteCountFormatter.string(fromByteCount: meta.size, countStyle: .file))")
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(.primary)
                    } else if store.isCheckingOTA {
                        Text("正在查询…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("点右上角「查新版」获取")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if let cached {
                    HStack {
                        Text("本地缓存包")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("v\(cached.versionName) · \(ByteCountFormatter.string(fromByteCount: cached.size, countStyle: .file)) · SHA \(cached.sha256.prefix(10))…")
                            .font(.caption2.monospaced())
                            .foregroundStyle(AuroraColor.success)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(AuroraSurface.warmTint(scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            if showReadRearButton || cached != nil {
                HStack(spacing: 8) {
                    if showReadRearButton {
                        Button {
                            AuroraHaptics.tap()
                            store.selectedUserId = resolvedRearUserId
                            store.refreshOfficialCatalog()
                            if isConnected {
                                store.refreshCarAppsAndHealth()
                            }
                        } label: {
                            Text("读取后屏版本")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 12)
                                .frame(height: 44)
                                .background(AuroraColor.softSecondaryPill, in: Capsule())
                        }
                        .buttonStyle(AuroraPressStyle(scale: 0.96))
                    }

                    Spacer(minLength: 0)

                    if cached != nil {
                        Button {
                            AuroraHaptics.tap()
                            store.downloadOfficialPackage(kind)
                        } label: {
                            Label(hasNewerOnline ? "更新到新版" : "重新下载", aurora: .download)
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact, fullWidth: false))
                        .disabled(store.downloadingKind != nil || store.isInstalling)

                        Button(role: .destructive) {
                            AuroraHaptics.warning()
                            store.deleteCachedOfficialPackage(kind)
                        } label: {
                            Label("删除缓存", aurora: .deleteCache)
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(AuroraButtonStyle(kind: .dangerSoft, size: .compact, fullWidth: false))
                        .disabled(store.downloadingKind == kind || store.isInstalling)
                        .accessibilityLabel("删除缓存")
                    }
                }
            }

            Button {
                AuroraHaptics.firm()
                if cached != nil && isConnected && !hasNewerOnline {
                    store.selectedUserId = targetUser
                    store.installOfficialPackage(kind)
                } else {
                    store.downloadOfficialPackage(kind)
                }
            } label: {
                Text(
                    cached != nil && isConnected && !hasNewerOnline
                        ? "推送安装\(headline)（\(CarVersionComparator.displayTag(cached?.versionName) ?? "")）"
                        : (hasNewerOnline
                            ? "下载新版 \(CarVersionComparator.displayTag(meta?.versionName) ?? "")"
                            : (cached != nil ? "已缓存 · 连接车机后一键安装" : "下载并校验\(headline)"))
                )
            }
            .buttonStyle(AuroraButtonStyle(kind: .primary))
            .disabled(store.downloadingKind != nil || store.isInstalling)

            fourStepIndicator(kind: kind)
        }
        .padding(18)
        .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
    }

    private func fourStepIndicator(kind: OfficialCarPackageKind) -> some View {
        let hasCached = store.cachedOfficialAPKs[kind] != nil
        let isDownloading = store.downloadingKind == kind
        let step1Done = isConnected
        let step2Done = hasCached
        let step3Done = hasCached
        let step4Active = store.isInstalling

        return HStack(spacing: 6) {
            fourStepDot(num: "1", title: "连接车机", done: step1Done, active: !step1Done)
            fourStepDot(num: "2", title: "下载文件", done: step2Done, active: isDownloading)
            fourStepDot(num: "3", title: "校验文件", done: step3Done, active: false)
            fourStepDot(num: "4", title: "车机安装", done: false, active: step4Active)
        }
        .padding(.top, 2)
    }

    private func fourStepDot(num: String, title: String, done: Bool, active: Bool) -> some View {
        VStack(spacing: 5) {
            ZStack {
                Circle()
                    .fill(done ? AuroraColor.successTint : (active ? AuroraColor.brandTint : AuroraSurface.warmTint(scheme)))
                    .frame(width: 24, height: 24)
                if done {
                    Image(systemName: "checkmark")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(AuroraColor.success)
                } else {
                    Text(num)
                        .font(.caption2.monospacedDigit().weight(.semibold))
                        .foregroundStyle(active ? AuroraColor.brand : Color.secondary)
                }
            }
            Text(title)
                .font(.caption2)
                .foregroundStyle(done || active ? Color.primary : Color.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - 3. Unified Third-Party APK & App Manager Section

    private var otherAppsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            AuroraSectionHeader(
                title: "安装其他软件",
                subtitle: "支持中控屏、副驾屏和后排娱乐屏"
            )
            .padding(.horizontal, 2)

            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("目标安装屏幕")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Picker("目标空间", selection: $store.selectedUserId) {
                        Text("默认空间").tag(AppSessionStore.defaultUserSentinel)
                        Text("中控屏（user 12）").tag(12)
                        Text("副驾屏（user 13）").tag(13)
                        Text("后排吸顶屏（user 100）").tag(100)
                        Text("后排屏（user 10）").tag(10)
                        if let info = store.connectedDeviceInfo {
                            ForEach(info.users.filter { ![10, 12, 13, 100].contains($0.id) }) { user in
                                Text(user.displayLabel).tag(user.id)
                            }
                        }
                    }
                    .pickerStyle(.menu)
                }

                Toggle("安装后自动补开悬浮窗权限", isOn: $store.enableLightboxPostSetup)
                    .font(.subheadline)

                AuroraRowDivider()

                HStack(spacing: 12) {
                    Button {
                        AuroraHaptics.tap()
                        pickingAPK = true
                    } label: {
                        VStack(alignment: .leading, spacing: 12) {
                            AuroraGlyphTile(.installer, size: .s38, tint: AuroraColor.brand)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("选择安装包")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(.primary)
                                Text("安装或覆盖更新")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(AuroraSurface.warmTint(scheme), in: RoundedRectangle(cornerRadius: AuroraMetrics.radiusMD, style: .continuous))
                    }
                    .buttonStyle(AuroraPressStyle(scale: 0.97))

                    NavigationLink {
                        CarAppsView(store: store)
                    } label: {
                        VStack(alignment: .leading, spacing: 12) {
                            AuroraGlyphTile(.apps, size: .s38, tint: AuroraColor.brand)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("应用管理")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(.primary)
                                Text("查看已安装软件")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(AuroraSurface.warmTint(scheme), in: RoundedRectangle(cornerRadius: AuroraMetrics.radiusMD, style: .continuous))
                    }
                    .buttonStyle(AuroraPressStyle(scale: 0.97))
                }

                if store.isImportingAPK {
                    HStack(spacing: 8) {
                        AuroraInlineSpinner()
                        Text("正在导入并计算 APK SHA-256…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if let fp = store.apkFingerprint {
                    AuroraRowDivider()
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("已选安装包")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button(role: .destructive) {
                                store.clearSelectedCustomAPK()
                            } label: {
                                Text("移除已选")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(AuroraColor.danger)
                            }
                            .disabled(store.isInstalling)
                        }
                        AuroraInfoRow(label: "文件名", value: fp.name)
                        AuroraInfoRow(label: "文件大小", value: ByteCountFormatter.string(fromByteCount: fp.size, countStyle: .file))
                        Button {
                            store.installSelectedAPK()
                        } label: {
                            Text(isConnected ? "推送安装已选 APK" : "请先连接上方车机无线调试")
                        }
                        .buttonStyle(AuroraButtonStyle(kind: .primary))
                        .disabled(!isConnected || store.isInstalling || store.isImportingAPK)
                    }
                }

                if !documentsFiles.isEmpty {
                    AuroraRowDivider()
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("应用文档目录 APK（\(documentsFiles.count)）")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("刷新") {
                                documentsFiles = LocalInspection.listDocumentsFiles()
                            }
                            .font(.caption.weight(.semibold))
                        }
                        ForEach(documentsFiles, id: \.path) { fileURL in
                            HStack(spacing: 8) {
                                Button {
                                    store.importCustomAPK(from: fileURL)
                                } label: {
                                    HStack {
                                        Text(fileURL.lastPathComponent)
                                            .font(.caption)
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                        Spacer()
                                        Text("选用")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(AuroraColor.brand)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(AuroraSurface.warmTint(scheme), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                }
                                .buttonStyle(.plain)

                                Button(role: .destructive) {
                                    AuroraHaptics.tap()
                                    store.deleteDocumentsAPK(at: fileURL)
                                    documentsFiles = LocalInspection.listDocumentsFiles()
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(AuroraColor.danger)
                                        .frame(width: 34, height: 34)
                                        .background(AuroraColor.dangerTint, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                        .frame(minWidth: 44, minHeight: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .disabled(store.isInstalling)
                                .accessibilityLabel("删除本地 APK")
                            }
                        }
                    }
                }

                if let apkError = store.customAPKError {
                    statusNotice(apkError, isError: true)
                }
            }
            .padding(18)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        }
    }

    @ViewBuilder
    private var installProgressFeedback: some View {
        if store.isInstalling {
            VStack(alignment: .leading, spacing: 8) {
                AuroraProgressBar(value: store.installProgress, showPercentage: true)
                Text(store.installStatus ?? "正在向车机推送并安装…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(14)
            .auroraCard(cornerRadius: AuroraMetrics.radiusMD)
        } else if let installStatus = store.installStatus {
            statusNotice(installStatus, isError: store.installFailed)
        }

        if let output = store.installOutput, !output.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text("车机返回回执")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(output)
                    .font(.caption2.monospaced())
                    .textSelection(.enabled)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .auroraCard(cornerRadius: AuroraMetrics.radiusMD)
        }
    }

    // MARK: - 4. Pre-Flight Safety Card

    private var preFlightSafetyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            AuroraSectionHeader(
                title: "使用前确认",
                subtitle: "车辆停稳并挂 P 挡，保持中控屏幕唤醒"
            )
            .padding(.horizontal, 2)

            VStack(alignment: .leading, spacing: 8) {
                Text("操作中控或副驾时连接车机热点；操作后排娱乐屏时连接后排娱乐屏热点。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("安装期间请勿切换网络。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        }
    }

    private func statusNotice(_ message: String, isError: Bool) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(isError ? AuroraColor.danger : AuroraColor.success)
            Text(message)
                .font(.caption)
                .foregroundStyle(isError ? AuroraColor.danger : Color.secondary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(11)
        .background(
            (isError ? AuroraColor.dangerTint : AuroraColor.successTint),
            in: RoundedRectangle(cornerRadius: 11, style: .continuous)
        )
    }
}
