import Foundation
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct ConnectionView: View {
    @ObservedObject var store: AppSessionStore
    var onDismiss: (() -> Void)? = nil

    @Environment(\.colorScheme) private var scheme
    @FocusState private var editing: Field?
    @State private var pickingAPK = false
    @State private var documentsFiles: [URL] = []
    @State private var pendingUninstallKind: OfficialCarPackageKind?
    @State private var showADBAdvanced = false

    private enum Field { case host, port }

    private var isConnected: Bool {
        store.connectedDeviceInfo != nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    adbConnectionCard
                    if let info = store.connectedDeviceInfo {
                        deviceInfoSection(info)
                    }
                    official4StepCardsSection
                    otherAppsSection
                    preFlightSafetyCard
                }
                .auroraPageContainer(topPadding: 10, bottomPadding: 28)
            }
            .background(AuroraBackdrop())
            .auroraAccent(AuroraColor.brand)
            .navigationTitle("车机安装")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if let onDismiss {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("关闭") { onDismiss() }
                    }
                }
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
                Text("将从车机全部用户空间（user 0 / 12 / 13 / 100）卸载该组件，用于解决覆盖安装签名冲突问题。")
            }
        }
    }

    // MARK: - 1. Wireless ADB Connection Card

    private var adbConnectionCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                WarmIconTile(
                    systemImage: isConnected ? "checkmark.shield.fill" : "wifi",
                    tint: isConnected ? AuroraColor.success : AuroraColor.brand,
                    size: 44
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
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    store.startDiscovery(fullSubnet: false)
                } label: {
                    HStack(spacing: 6) {
                        if store.isScanning {
                            ProgressView().tint(.white).controlSize(.small)
                        } else {
                            Image(systemName: "dot.radiowaves.left.and.right")
                        }
                        Text(store.isScanning ? "正在扫描热点网关…" : "自动发现车机")
                    }
                }
                .buttonStyle(AuroraButtonStyle(kind: .primary, size: .compact))
                .disabled(store.isScanning)

                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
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

                        if isConnected {
                            Button(role: .destructive) {
                                store.disconnect()
                            } label: {
                                Text("断开")
                            }
                            .buttonStyle(AuroraButtonStyle(kind: .danger, size: .compact, fullWidth: false))
                        }
                    }
                }
            }

            if case .connecting(let detail) = store.connectionState {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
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

    private func deviceInfoSection(_ info: ADBDeviceInfo) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            AuroraInfoRow(label: "已连车机", value: "\(info.manufacturer) \(info.model)")
            AuroraRowDivider()
            AuroraInfoRow(label: "系统与分辨率", value: "Android \(info.androidVersion) · \(info.screenSize)")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
    }

    // MARK: - 2. Official 4-Step Install Cards (Single Unified Section, No Duplicates)

    private var official4StepCardsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                AuroraSectionHeader(
                    title: "车机互联组件",
                    subtitle: "建议提前在 5G / 家庭 Wi-Fi 下缓存，上车连热点后一键安装"
                )
                Spacer(minLength: 6)
                if store.isCheckingOTA {
                    ProgressView().controlSize(.small)
                } else {
                    Button {
                        store.refreshOfficialCatalog()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AuroraColor.brand)
                            .frame(width: 34, height: 34)
                            .background(AuroraSurface.card(scheme), in: Circle())
                            .overlay(Circle().stroke(AuroraColor.cardStroke, lineWidth: 0.6))
                    }
                    .buttonStyle(AuroraPressStyle(scale: 0.94))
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
                eyebrow: "后排娱乐屏",
                headline: "后排吸顶屏版本",
                description: "连接后排娱乐屏热点，安装或更新吸顶屏版本",
                targetUser: 100,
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
                    ProgressView(value: store.downloadProgress)
                        .tint(AuroraColor.brand)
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

            installProgressFeedback

            if isConnected {
                Menu {
                    ForEach(OfficialCarPackageKind.allCases) { kind in
                        Button(role: .destructive) {
                            pendingUninstallKind = kind
                        } label: {
                            Label("彻底卸载 \(kind.title)", systemImage: "trash.slash")
                        }
                    }
                } label: {
                    Label("多空间彻底卸载组件（解决签名冲突）", systemImage: "trash.slash")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AuroraColor.danger)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(AuroraColor.dangerTint, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .disabled(store.isInstalling)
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

        return VStack(alignment: .leading, spacing: 14) {
            if let eyebrow {
                Text(eyebrow)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AuroraColor.success)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(headline)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.primary)
                Text(description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Text(cached != nil ? "本地缓存" : "最新版本")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                if let meta {
                    Text("\(meta.versionName) (\(meta.versionCode))")
                        .font(.subheadline.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.primary)
                } else if let cached {
                    Text("已缓存 v\(cached.versionName)")
                        .font(.subheadline.monospacedDigit().weight(.semibold))
                        .foregroundStyle(AuroraColor.success)
                } else {
                    Text("待查询")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            if showReadRearButton {
                HStack(spacing: 10) {
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        store.selectedUserId = 100
                        store.refreshOfficialCatalog()
                        if isConnected {
                            store.refreshCarAppsAndHealth()
                        }
                    } label: {
                        Text("读取后屏版本")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(AuroraColor.softSecondaryPill, in: Capsule())
                    }
                    .buttonStyle(AuroraPressStyle(scale: 0.96))

                    if cached != nil {
                        Button {
                            store.downloadOfficialPackage(kind)
                        } label: {
                            Text("重新下载")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AuroraColor.brand)
                        }
                        .disabled(store.downloadingKind != nil || store.isInstalling)
                    }
                }
            } else if cached != nil {
                HStack {
                    Text("安装包已校验就绪")
                        .font(.caption)
                        .foregroundStyle(AuroraColor.success)
                    Spacer()
                    Button {
                        store.downloadOfficialPackage(kind)
                    } label: {
                        Text("更新缓存")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AuroraColor.brand)
                    }
                    .disabled(store.downloadingKind != nil || store.isInstalling)
                }
            }

            Button {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                if cached != nil && isConnected {
                    store.selectedUserId = targetUser
                    store.installOfficialPackage(kind)
                } else {
                    store.downloadOfficialPackage(kind)
                }
            } label: {
                Text(cached != nil && isConnected ? "安装或更新\(headline)" : (cached != nil ? "已缓存 · 连接车机后安装" : "下载并校验\(headline)"))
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
                        Text("后排娱乐屏（user 100）").tag(100)
                        if let info = store.connectedDeviceInfo {
                            ForEach(info.users.filter { ![12, 13, 100].contains($0.id) }) { user in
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
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        pickingAPK = true
                    } label: {
                        VStack(alignment: .leading, spacing: 12) {
                            WarmIconTile(systemImage: "plus", tint: AuroraColor.brand, size: 38)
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
                            WarmIconTile(systemImage: "square.grid.3x3", tint: AuroraColor.brand, size: 38)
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
                        ProgressView().controlSize(.small)
                        Text("正在导入并计算 APK SHA-256…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if let fp = store.apkFingerprint {
                    AuroraRowDivider()
                    VStack(alignment: .leading, spacing: 8) {
                        AuroraInfoRow(label: "已选安装包", value: fp.name)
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
                ProgressView(value: store.installProgress)
                    .tint(AuroraColor.brand)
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
