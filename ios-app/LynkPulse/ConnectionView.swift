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

    private enum Field { case host, port }

    private var isConnected: Bool {
        store.connectedDeviceInfo != nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    official4StepCardsSection
                    otherAppsQuickSection
                    preFlightSafetyCard
                    step1DiscoverySection
                    if let info = store.connectedDeviceInfo {
                        deviceInfoSection(info)
                    }
                    step2OfficialOTASection
                    step3LocalAPKSection
                }
                .padding(.horizontal, AuroraMetrics.pagePadding)
                .padding(.top, 8)
                .padding(.bottom, 28)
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
                    Button("彻底卸载 \(kind.expectedPackageName)", role: .destructive) {
                        pendingUninstallKind = nil
                        store.uninstallOfficialPackage(kind)
                    }
                }
                Button("取消", role: .cancel) { pendingUninstallKind = nil }
            } message: {
                Text("将从所有车机用户空间（user 0 / 12 / 13 / 100）及全局包记录中卸载该应用，解决签名不一致（INSTALL_FAILED_UPDATE_INCOMPATIBLE）问题。")
            }
        }
    }

    // MARK: - 4-Step Official Install Cards (MAX / 吸顶屏 / 第三方应用 / 使用前确认)

    private var official4StepCardsSection: some View {
        VStack(spacing: 16) {
            // Card 1: LIGHTBOX MAX
            let maxCached = store.cachedOfficialAPKs[.lightboxMax]
            let maxMeta = store.otaMetadata[.lightboxMax]
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("LIGHTBOX MAX")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.primary)
                        Text("自动获取适配当前车机的正式版本，并保留原有设置")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    if let meta = maxMeta {
                        Text("v\(meta.versionName) (\(meta.versionCode))")
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(AuroraColor.brand)
                    }
                }

                Button {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    if maxCached != nil && isConnected {
                        store.selectedUserId = 12
                        store.installOfficialPackage(.lightboxMax)
                    } else {
                        store.downloadOfficialPackage(.lightboxMax)
                    }
                } label: {
                    Text(maxCached != nil && isConnected ? "安装或更新 LIGHTBOX MAX" : (maxCached != nil ? "已缓存 · 连接车机后安装" : "下载并校验 LIGHTBOX MAX"))
                }
                .buttonStyle(AuroraButtonStyle(kind: .primary))
                .disabled(store.downloadingKind != nil || store.isInstalling)

                fourStepIndicator(kind: .lightboxMax)
            }
            .padding(18)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)

            // Card 2: 后排娱乐屏（LIGHTBOX 吸顶屏版本）
            let rearCached = store.cachedOfficialAPKs[.lightboxRear]
            let rearMeta = store.otaMetadata[.lightboxRear]
            VStack(alignment: .leading, spacing: 14) {
                Text("后排娱乐屏")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AuroraColor.success)

                VStack(alignment: .leading, spacing: 4) {
                    Text("LIGHTBOX 吸顶屏版本")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.primary)
                    Text("连接后排娱乐屏热点，安装或更新吸顶屏版本")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                HStack {
                    Text("最新版本")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(rearMeta != nil ? "\(rearMeta!.versionName) (\(rearMeta!.versionCode))" : (rearCached != nil ? "已缓存 v\(rearCached!.versionName)" : "点击检查版本"))
                        .font(.subheadline.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.primary)
                }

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

                Button {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    if rearCached != nil && isConnected {
                        store.selectedUserId = 100
                        store.installOfficialPackage(.lightboxRear)
                    } else {
                        store.downloadOfficialPackage(.lightboxRear)
                    }
                } label: {
                    Text(rearCached != nil && isConnected ? "安装或更新 LIGHTBOX 吸顶屏版本" : (rearCached != nil ? "已缓存 · 连接后屏后安装" : "下载并校验 LIGHTBOX 吸顶屏版本"))
                }
                .buttonStyle(AuroraButtonStyle(kind: .primary))
                .disabled(store.downloadingKind != nil || store.isInstalling)

                fourStepIndicator(kind: .lightboxRear)
            }
            .padding(18)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        }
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

    private var otherAppsQuickSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            AuroraSectionHeader(
                title: "安装其他软件",
                subtitle: "支持中控、副驾和后排娱乐屏"
            )
            .padding(.horizontal, 2)

            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("第三方应用")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.primary)
                    Text("从手机选择安装包，安装到指定的车机屏幕")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 12) {
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        pickingAPK = true
                    } label: {
                        VStack(alignment: .leading, spacing: 14) {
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
                        .auroraCard(cornerRadius: AuroraMetrics.radiusMD)
                    }
                    .buttonStyle(AuroraPressStyle(scale: 0.97))

                    NavigationLink {
                        CarAppsView(store: store)
                    } label: {
                        VStack(alignment: .leading, spacing: 14) {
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
                        .auroraCard(cornerRadius: AuroraMetrics.radiusMD)
                    }
                    .buttonStyle(AuroraPressStyle(scale: 0.97))
                }
            }
            .padding(16)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        }
    }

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
                Text("安装期间不要切换网络。当前本机局域网 IP：\(store.localWiFiIP ?? "未检测到")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        }
    }

    // MARK: - Bright Connection Hero

    private var connectionHeroCard: some View {
        let hasReadyPackage = !store.cachedOfficialAPKs.isEmpty || store.apkFingerprint != nil

        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 12) {
                AuroraIconBadge(
                    systemImage: isConnected ? "checkmark.shield.fill" : "arrow.down.app.fill",
                    colors: isConnected ? AuroraFeature.vehicle.badge : AuroraFeature.install.badge,
                    size: 50
                )

                VStack(alignment: .leading, spacing: 4) {
                    Text(isConnected ? "车机 ADB 已就绪" : "三步无线安装车机套件")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Text("本机 Wi-Fi：\(store.localWiFiIP ?? "未检测到局域网 IP")")
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                AuroraStatusPill(
                    text: isConnected ? "已认证" : "待连接",
                    tint: isConnected ? AuroraColor.success : AuroraColor.warning,
                    pulsing: isConnected
                )
            }

            HStack(spacing: 8) {
                stepBadge(
                    num: "1",
                    title: "连热点发现",
                    tint: AuroraFeature.install.color,
                    active: !isConnected,
                    done: isConnected
                )
                stepBadge(
                    num: "2",
                    title: "下包或选包",
                    tint: AuroraFeature.apps.color,
                    active: isConnected && !hasReadyPackage,
                    done: hasReadyPackage
                )
                stepBadge(
                    num: "3",
                    title: "多屏推送",
                    tint: AuroraFeature.remote.color,
                    active: isConnected && hasReadyPackage,
                    done: false
                )
            }

            if isConnected {
                NavigationLink {
                    CarAppsView(store: store)
                } label: {
                    HStack(spacing: 10) {
                        AuroraIconBadge(
                            systemImage: "square.grid.2x2.fill",
                            colors: AuroraFeature.apps.badge,
                            size: 30
                        )
                        Text("进入车机多屏应用管理与权限体检")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Spacer(minLength: 6)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Color(.tertiaryLabel))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(AuroraPressStyle(scale: 0.98))
            }
        }
        .padding(18)
        .auroraHeroCard(tint: isConnected ? AuroraFeature.vehicle.color : AuroraFeature.install.color)
    }

    private func stepBadge(num: String, title: String, tint: Color, active: Bool, done: Bool) -> some View {
        HStack(spacing: 5) {
            Image(systemName: done ? "checkmark.circle.fill" : "\(num).circle.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(done ? AuroraColor.success : (active ? tint : Color(.tertiaryLabel)))
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(done || active ? Color.primary : Color.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
        .background(
            (done ? AuroraColor.success.opacity(0.10) : (active ? tint.opacity(0.11) : Color(.tertiarySystemFill))),
            in: RoundedRectangle(cornerRadius: 11, style: .continuous)
        )
    }

    // MARK: - Step 1: Discovery & ADB Connection

    private var step1DiscoverySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            AuroraSectionHeader(
                title: "步骤一 · 连接车机热点",
                subtitle: "自动探测网关或手动输入 TCP 端口握手"
            )
            .padding(.horizontal, 4)

            VStack(alignment: .leading, spacing: 14) {
                if store.isScanning {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("正在扫描车机 ADB 设备…")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("停止") { store.stopDiscovery() }
                            .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact, fullWidth: false))
                    }
                } else {
                    HStack(spacing: 10) {
                        Button {
                            editing = nil
                            store.startDiscovery(fullSubnet: false)
                        } label: {
                            Label("快速探测热点网关", systemImage: "wifi")
                        }
                        .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact))

                        Button {
                            editing = nil
                            store.startDiscovery(fullSubnet: true)
                        } label: {
                            Label("全网段 /24", systemImage: "dot.radiowaves.left.and.right")
                        }
                        .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact, fullWidth: false))
                    }
                }

                if !store.discoveredTargets.isEmpty {
                    VStack(spacing: 8) {
                        ForEach(store.discoveredTargets) { target in
                            let selected = store.host == target.host && store.port == String(target.port)
                            Button {
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                store.selectTarget(target)
                            } label: {
                                HStack(spacing: 10) {
                                    AuroraIconBadge(
                                        systemImage: "personalhotspot",
                                        colors: selected ? AuroraFeature.vehicle.badge : AuroraFeature.install.badge,
                                        size: 32
                                    )
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(target.host):\(String(target.port))")
                                            .font(.subheadline.monospaced().weight(.semibold))
                                            .foregroundStyle(.primary)
                                        Text("\(target.name) · \(target.source.rawValue)")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                        .font(.body)
                                        .foregroundStyle(selected ? AuroraColor.success : Color(.tertiaryLabel))
                                }
                                .padding(10)
                                .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if !store.bonjourServices.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(store.bonjourServices, id: \.self) { service in
                            Label(service, systemImage: "bonjour")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                AuroraRowDivider()

                HStack(spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: "network")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AuroraFeature.install.color)
                        TextField("车机 IPv4（如 192.168.43.1）", text: $store.host)
                            .keyboardType(.numbersAndPunctuation)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .focused($editing, equals: .host)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 11)
                    .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 11, style: .continuous))

                    TextField("端口", text: $store.port)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.center)
                        .focused($editing, equals: .port)
                        .frame(width: 84)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 11)
                        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                }

                HStack(spacing: 10) {
                    switch store.connectionState {
                    case .connecting:
                        Button {
                            store.disconnect()
                        } label: {
                            Label("取消连接", systemImage: "xmark.circle")
                        }
                        .buttonStyle(AuroraButtonStyle(kind: .danger))
                    case .connected:
                        Button {
                            store.disconnect()
                        } label: {
                            Label("断开 ADB 连接", systemImage: "eject")
                        }
                        .buttonStyle(AuroraButtonStyle(kind: .danger))
                    case .disconnected, .failed:
                        Button {
                            editing = nil
                            store.connectAuthenticated()
                        } label: {
                            Label("连接并认证车机", systemImage: "cable.connector.horizontal")
                        }
                        .buttonStyle(AuroraButtonStyle(kind: .primary))
                        .disabled(store.endpoint == nil)
                    }

                    Button {
                        editing = nil
                        store.runReadOnlyProbe()
                    } label: {
                        if store.isProbing {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Label("只读探测", systemImage: "stethoscope")
                        }
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .secondary, fullWidth: false))
                    .disabled(store.endpoint == nil || store.isProbing)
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

                if let probeResult = store.probeResult {
                    statusNotice(probeResult, isError: store.probeFailed)
                }
            }
            .padding(16)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)

            sectionFooter("仅支持经典 ADB TCP 通道（通常 5555 端口）；首次连接若车机弹出“允许调试”，请核对「工具与日志」页的 RSA 指纹后允许。")
        }
        .auroraAccent(AuroraFeature.install.color)
    }

    // MARK: - Connected Device Info

    private func deviceInfoSection(_ info: ADBDeviceInfo) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            AuroraSectionHeader(
                title: "已连接车机信息",
                subtitle: "\(info.manufacturer) \(info.model)"
            )
            .padding(.horizontal, 4)

            VStack(alignment: .leading, spacing: 6) {
                AuroraInfoRow(label: "厂商 / 型号", value: "\(info.manufacturer) \(info.model)", icon: "car.fill")
                AuroraRowDivider()
                AuroraInfoRow(label: "Android / 系统", value: "Android \(info.androidVersion) · \(info.buildDisplay)", icon: "cpu")
                AuroraRowDivider()
                AuroraInfoRow(label: "屏幕分辨率", value: info.screenSize, icon: "display")
                AuroraRowDivider()
                AuroraInfoRow(label: "ADB 协议", value: String(format: "0x%08x（帧上限 %d KB）", info.protocolVersion, info.peerMaxData / 1024), icon: "terminal")

                if !info.users.isEmpty {
                    AuroraRowDivider()
                    VStack(alignment: .leading, spacing: 4) {
                        Text("检测到的用户空间")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Text(info.users.map(\.displayLabel).joined(separator: "  ·  "))
                            .font(.caption.monospaced())
                            .foregroundStyle(.primary)
                            .textSelection(.enabled)
                    }
                    .padding(.vertical, 6)
                }

                if !info.lightboxPackages.isEmpty {
                    AuroraRowDivider()
                    VStack(alignment: .leading, spacing: 4) {
                        Text("已安装相关套件")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Text(info.lightboxPackages.joined(separator: "\n"))
                            .font(.caption.monospaced())
                            .foregroundStyle(.primary)
                            .textSelection(.enabled)
                    }
                    .padding(.vertical, 6)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        }
        .auroraAccent(AuroraFeature.vehicle.color)
    }

    // MARK: - Step 2: Official OTA Packages

    private var step2OfficialOTASection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                AuroraSectionHeader(
                    title: "步骤二 · 官方车机套件",
                    subtitle: "学玩 OTA 直链校验与缓存"
                )
                Spacer(minLength: 8)
                if store.isCheckingOTA {
                    ProgressView().controlSize(.small)
                } else {
                    Button {
                        store.refreshOfficialCatalog()
                    } label: {
                        Label("查新版", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact, fullWidth: false))
                    .disabled(store.downloadingKind != nil)
                }
            }
            .padding(.horizontal, 4)

            // Options grouped card
            AuroraGroupedCard {
                HStack(spacing: 12) {
                    AuroraIconBadge(
                        systemImage: "rectangle.3.group.fill",
                        colors: AuroraFeature.apps.badge,
                        size: 32
                    )
                    Text("目标安装空间")
                        .font(.subheadline)
                    Spacer(minLength: 8)
                    targetUserPicker
                        .pickerStyle(.menu)
                        .labelsHidden()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

                AuroraInsetDivider(leading: 58)

                Toggle(isOn: $store.enableLightboxPostSetup) {
                    HStack(spacing: 12) {
                        AuroraIconBadge(
                            systemImage: "wand.and.stars",
                            colors: AuroraFeature.lights.badge,
                            size: 32
                        )
                        VStack(alignment: .leading, spacing: 2) {
                            Text("自动补开权限并拉起服务")
                                .font(.subheadline)
                            Text("安装完成后自动授予悬浮窗权限")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }

            // Official package list
            AuroraGroupedCard {
                ForEach(Array(OfficialCarPackageKind.allCases.enumerated()), id: \.element.id) { pair in
                    if pair.offset > 0 {
                        AuroraInsetDivider(leading: 66)
                    }
                    officialPackageRow(pair.element)
                }
            }

            if let downloading = store.downloadingKind {
                VStack(alignment: .leading, spacing: 8) {
                    ProgressView(value: store.downloadProgress)
                        .tint(AuroraFeature.apps.color)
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
                    Label("多空间彻底卸载官方套件（解决签名冲突）", systemImage: "trash.slash")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(AuroraColor.danger)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(AuroraColor.dangerTint, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .disabled(store.isInstalling)
            }

            sectionFooter("建议在家庭 Wi-Fi / 5G 下提前“下载并校验”缓存，上车连热点后离线一键安装。后排吸顶屏为独立设备，安装「后排吸顶屏」需连接后排屏热点。")
        }
        .auroraAccent(AuroraFeature.apps.color)
    }

    private var targetUserPicker: some View {
        Picker("目标空间", selection: $store.selectedUserId) {
            Text("默认空间（不加 --user）").tag(AppSessionStore.defaultUserSentinel)
            Text("中控屏（user 12）").tag(12)
            Text("副驾屏（user 13）").tag(13)
            Text("后排娱乐屏（user 100）").tag(100)
            if let info = store.connectedDeviceInfo {
                ForEach(info.users.filter { ![12, 13, 100].contains($0.id) }) { user in
                    Text(user.displayLabel).tag(user.id)
                }
            }
        }
    }

    private func packageBadge(_ kind: OfficialCarPackageKind) -> (icon: String, colors: [Color]) {
        switch kind {
        case .lightboxMax:
            return ("lightbulb.fill", AuroraFeature.lights.badge)
        case .lightboxRear:
            return ("rectangle.topthird.inset.filled", AuroraFeature.remote.badge)
        case .lightboxWallpaper:
            return ("photo.fill", AuroraFeature.market.badge)
        }
    }

    private func officialPackageRow(_ kind: OfficialCarPackageKind) -> some View {
        let meta = store.otaMetadata[kind]
        let cached = store.cachedOfficialAPKs[kind]
        let isDownloadingThis = store.downloadingKind == kind
        let badge = packageBadge(kind)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                AuroraIconBadge(systemImage: badge.icon, colors: badge.colors, size: 40)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(kind.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        if let cached {
                            AuroraStatusPill(text: "已缓存 v\(cached.versionName)", tint: AuroraColor.success, showDot: false)
                        } else if let meta {
                            Text("v\(meta.versionName)")
                                .font(.caption2.monospaced())
                                .foregroundStyle(.secondary)
                        }
                    }

                    Text(kind.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    if let meta {
                        Text("官方最新：v\(meta.versionName) (build \(meta.versionCode)) · \(ByteCountFormatter.string(fromByteCount: meta.size, countStyle: .file))")
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                    } else if let cached {
                        Text("本地缓存：\(ByteCountFormatter.string(fromByteCount: cached.size, countStyle: .file)) · SHA \(cached.sha256.prefix(12))…")
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                    }
                }
            }

            HStack(spacing: 8) {
                Spacer(minLength: 0)

                Button {
                    store.downloadOfficialPackage(kind)
                } label: {
                    Label(cached == nil ? "下载并校验" : "更新缓存", systemImage: "icloud.and.arrow.down")
                }
                .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact, fullWidth: false))
                .disabled(store.downloadingKind != nil || store.isInstalling)

                if cached != nil {
                    Button {
                        if kind == .lightboxRear && store.selectedUserId == 12 {
                            store.selectedUserId = 100
                        }
                        store.installOfficialPackage(kind)
                    } label: {
                        Label(isConnected ? "推送安装" : "待连车机", systemImage: "arrow.up.doc.fill")
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .primary, size: .compact, fullWidth: false))
                    .disabled(!isConnected || store.isInstalling || isDownloadingThis)

                    Button {
                        store.deleteCachedOfficialPackage(kind)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .danger, size: .compact, fullWidth: false))
                    .disabled(store.isInstalling || isDownloadingThis)
                    .accessibilityLabel("删除缓存")
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    @ViewBuilder
    private var installProgressFeedback: some View {
        if store.isInstalling {
            VStack(alignment: .leading, spacing: 8) {
                ProgressView(value: store.installProgress)
                Text(store.installStatus ?? "正在推送并安装…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(14)
            .auroraCard(cornerRadius: AuroraMetrics.radiusMD)
        } else if let status = store.installStatus {
            statusNotice(status, isError: store.installFailed)
        }

        if let output = store.installOutput {
            VStack(alignment: .leading, spacing: 4) {
                Text("车机安装回执")
                    .font(.caption2)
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

    // MARK: - Step 3: Local Custom APK

    private var step3LocalAPKSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            AuroraSectionHeader(
                title: "步骤三 · 本地自选 APK",
                subtitle: "从文件、应用文档目录或隔空共享导入安装"
            )
            .padding(.horizontal, 4)

            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    Button {
                        pickingAPK = true
                    } label: {
                        Label(store.apkFingerprint == nil ? "从「文件」选 APK" : "更换 APK", systemImage: "doc.badge.plus")
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact))
                    .disabled(store.isInstalling || store.isImportingAPK)

                    Button {
                        documentsFiles = LocalInspection.listDocumentsFiles()
                    } label: {
                        Label("刷新目录（\(documentsFiles.count)）", systemImage: "folder")
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact, fullWidth: false))
                    .disabled(store.isInstalling || store.isImportingAPK)
                }

                if !documentsFiles.isEmpty {
                    VStack(spacing: 6) {
                        ForEach(documentsFiles, id: \.path) { fileURL in
                            Button {
                                store.importCustomAPK(from: fileURL)
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: "doc.zipper")
                                        .font(.subheadline)
                                        .foregroundStyle(AuroraFeature.remote.color)
                                    Text(fileURL.lastPathComponent)
                                        .font(.caption)
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Spacer()
                                    Text("选用")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(AuroraFeature.remote.color)
                                }
                                .padding(10)
                                .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .disabled(store.isInstalling || store.isImportingAPK)
                        }
                    }
                }

                if store.isImportingAPK {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text("正在导入、校验 APK 与计算 SHA-256…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if let fp = store.apkFingerprint {
                    VStack(alignment: .leading, spacing: 8) {
                        AuroraInfoRow(label: "已选文件", value: fp.name, icon: "doc.fill")
                        AuroraRowDivider()
                        AuroraInfoRow(label: "文件大小", value: ByteCountFormatter.string(fromByteCount: fp.size, countStyle: .file), icon: "internaldrive")
                        Text("SHA-256：\(fp.sha256)")
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)

                        Button {
                            store.installSelectedAPK()
                        } label: {
                            Label(isConnected ? "推送并安装到目标空间" : "请先完成上方车机 ADB 连接", systemImage: "arrow.up.doc.fill")
                        }
                        .buttonStyle(AuroraButtonStyle(kind: .primary))
                        .disabled(!isConnected || store.isInstalling || store.isImportingAPK)
                        .padding(.top, 4)
                    }
                    .padding(12)
                    .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                if let apkError = store.customAPKError {
                    statusNotice(apkError, isError: true)
                }
            }
            .padding(16)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)

            sectionFooter("三种导入方式：1）直接点上方从「文件」选取；2）在系统「文件」把 APK 放入「我的 iPhone → 领驭 900」后点刷新；3）在微信 / QQ / 文件中点 APK「共享 → 领驭 900」。")
        }
        .auroraAccent(AuroraFeature.remote.color)
    }

    // MARK: - Helpers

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

    private func sectionFooter(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
            .fixedSize(horizontal: false, vertical: true)
    }
}
