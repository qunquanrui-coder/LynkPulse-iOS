import Foundation
import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct ToolsView: View {
    @ObservedObject var store: AppSessionStore
    var onNavigate: ((AppDestination) -> Void)? = nil
    var onDismiss: (() -> Void)? = nil
    @AppStorage("app_appearance_mode") private var appearanceMode: Int = 0
    @State private var pickingAPK = false
    @State private var inspectingAPK = false
    @State private var apkError: String?
    @State private var showingCameraScanner = false
    @State private var qrPhoto: PhotosPickerItem?
    @State private var qrError: String?
    @State private var confirmResetKey = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    summaryHero
                    appearanceSection
                    diagnosticsSection
                    qrSection
                    apkFingerprintSection
                    rsaKeySection
                }
                .padding(.horizontal, AuroraMetrics.pagePadding)
                .padding(.top, 10)
                .padding(.bottom, 28)
            }
            .background(AuroraBackdrop())
            .auroraAccent(AuroraColor.brand)
            .navigationTitle("车机工具箱")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if let onDismiss {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("关闭") { onDismiss() }
                    }
                }
            }
            .fileImporter(isPresented: $pickingAPK, allowedContentTypes: [.item, .data, .content], onCompletion: inspectAPK)
            .task { store.ensureIdentityLoaded() }
            .task(id: qrPhoto) { await readQR(qrPhoto) }
            .sheet(isPresented: $showingCameraScanner) {
                QRScannerSheet { scannedText in
                    applyQRText(scannedText, source: "相机扫码")
                }
            }
            .confirmationDialog("重新生成 ADB RSA 密钥？", isPresented: $confirmResetKey, titleVisibility: .visible) {
                Button("重新生成", role: .destructive) { store.resetIdentity() }
                Button("取消", role: .cancel) {}
            } message: {
                Text("重置后，之前已授权的车机或测试设备需要重新确认调试弹窗。")
            }
        }
    }

    // MARK: - Layout helpers

    private func sectionFooter(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func toolSection<Content: View>(
        title: String,
        footer: String? = nil,
        feature: AuroraFeature,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            AuroraSectionHeader(title: title)
                .padding(.horizontal, 4)
            content()
            if let footer {
                sectionFooter(footer)
            }
        }
        .auroraAccent(feature.color)
    }

    // MARK: - Summary

    private var summaryHero: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                AuroraIconBadge(
                    systemImage: "wrench.and.screwdriver.fill",
                    colors: AuroraFeature.tools.badge,
                    size: 48
                )
                VStack(alignment: .leading, spacing: 3) {
                    Text("车机工具箱")
                        .font(.title3.weight(.semibold))
                    Text("二维码识别 · APK 校验 · ADB 密钥")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 10) {
                AuroraMetricChip(
                    icon: "list.bullet.rectangle",
                    label: "运行日志",
                    value: "\(store.logs.count) 条",
                    tint: AuroraFeature.tools.color
                )
                AuroraMetricChip(
                    icon: "key.fill",
                    label: "调试密钥",
                    value: store.keyPersisted ? "已持久化" : "临时",
                    tint: store.keyPersisted ? AuroraColor.success : AuroraColor.warning
                )
                AuroraMetricChip(
                    icon: "doc.badge.plus",
                    label: "APK 指纹",
                    value: store.apkFingerprint == nil ? "未校验" : "已校验",
                    tint: AuroraFeature.install.color
                )
            }
        }
        .padding(18)
        .auroraHeroCard()
    }

    // MARK: - Appearance

    private var appearanceSection: some View {
        toolSection(
            title: "外观主题",
            footer: "默认跟随系统外观自动切换深浅模式，也可手动固定为浅色或深色模式；切换后立即全局生效。",
            feature: .apps
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    AuroraIconBadge(
                        systemImage: "circle.lefthalf.filled",
                        colors: AuroraFeature.apps.badge,
                        size: 34
                    )
                    Text("主题模式")
                        .font(.body)
                    Spacer(minLength: 0)
                }

                Picker("主题模式", selection: $appearanceMode) {
                    Text("跟随系统").tag(0)
                    Text("深色模式").tag(1)
                    Text("浅色模式").tag(2)
                }
                .pickerStyle(.segmented)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        }
    }

    // MARK: - Diagnostics

    private var diagnosticsSection: some View {
        toolSection(title: "实时诊断日志", feature: .tools) {
            AuroraGroupedCard {
                NavigationLink {
                    DiagnosticsView(store: store)
                } label: {
                    HStack(spacing: 12) {
                        AuroraIconBadge(
                            systemImage: "list.bullet.rectangle",
                            colors: AuroraFeature.tools.badge,
                            size: 34
                        )
                        Text("查看状态与运行日志")
                            .font(.body)
                            .foregroundStyle(.primary)
                        Spacer(minLength: 8)
                        Text("\(store.logs.count) 条")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Color(.tertiaryLabel))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .contentShape(Rectangle())
                }
                .buttonStyle(AuroraRowPressStyle())
            }
        }
    }

    // MARK: - QR

    private var qrSection: some View {
        toolSection(
            title: "车机二维码识别",
            footer: "支持识别车机绑定二维码、行车记录仪/热点 Wi-Fi 二维码与 ADB 无线配对二维码。所有识别均在本机完成。",
            feature: .vehicle
        ) {
            VStack(spacing: 12) {
                AuroraGroupedCard {
                    AuroraNavRow(
                        systemImage: "camera.viewfinder",
                        colors: AuroraFeature.vehicle.badge,
                        title: "使用相机实时扫描二维码"
                    ) {
                        showingCameraScanner = true
                    }

                    AuroraInsetDivider()

                    PhotosPicker(selection: $qrPhoto, matching: .images) {
                        HStack(spacing: 12) {
                            AuroraIconBadge(
                                systemImage: "photo.on.rectangle",
                                colors: AuroraFeature.market.badge,
                                size: 34
                            )
                            Text("从照片读取二维码")
                                .font(.body)
                                .foregroundStyle(.primary)
                            Spacer(minLength: 8)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Color(.tertiaryLabel))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(AuroraRowPressStyle())
                }

                if let payload = store.lastQRPayload {
                    VStack(alignment: .leading, spacing: 8) {
                        AuroraInfoRow(label: "识别类型", value: payload.kindTitle, icon: "qrcode")
                        AuroraRowDivider()
                        qrDetailView(payload)

                        HStack(spacing: 10) {
                            Button {
                                UIPasteboard.general.string = payload.rawText
                            } label: {
                                Label("复制原始内容", systemImage: "doc.on.doc")
                            }
                            .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact))

                            Button(role: .destructive) {
                                qrPhoto = nil
                                store.lastQRPayload = nil
                                qrError = nil
                            } label: {
                                Text("清除")
                            }
                            .buttonStyle(AuroraButtonStyle(kind: .danger, size: .compact, fullWidth: false))
                        }
                        .padding(.top, 2)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
                }

                if let qrError {
                    errorBanner(qrError)
                }
            }
        }
    }

    @ViewBuilder
    private func qrDetailView(_ payload: QRPayload) -> some View {
        switch payload {
        case .adbPairing(let serviceName, let password):
            AuroraInfoRow(label: "服务名", value: serviceName)
            AuroraRowDivider()
            AuroraInfoRow(label: "配对码", value: password)
        case .wifiHotspot(let ssid, let password, let security):
            AuroraInfoRow(label: "热点名称", value: ssid)
            AuroraRowDivider()
            AuroraInfoRow(label: "加密方式", value: security)
            if !password.isEmpty {
                AuroraRowDivider()
                AuroraInfoRow(label: "密码", value: password)
                Button {
                    UIPasteboard.general.string = password
                } label: {
                    Label("复制热点密码", systemImage: "key.fill")
                }
                .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact, fullWidth: false))
            }
        case .url(let url):
            Link(destination: url) {
                Label(url.absoluteString, systemImage: "safari")
                    .font(.footnote)
            }
        case .json(let pairs, _):
            ForEach(pairs.indices, id: \.self) { idx in
                AuroraInfoRow(label: pairs[idx].key, value: pairs[idx].value)
                if idx != pairs.indices.last {
                    AuroraRowDivider()
                }
            }
        case .text(let value):
            Text(value)
                .font(.system(.footnote, design: .monospaced))
                .textSelection(.enabled)
        }
    }

    // MARK: - APK fingerprint

    private var apkFingerprintSection: some View {
        toolSection(title: "APK 指纹校验", feature: .install) {
            VStack(spacing: 12) {
                AuroraGroupedCard {
                    AuroraNavRow(
                        systemImage: "doc.badge.plus",
                        colors: AuroraFeature.install.badge,
                        title: "选择 APK 校验指纹"
                    ) {
                        pickingAPK = true
                    }
                    .disabled(inspectingAPK)
                }

                if inspectingAPK {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("计算 SHA-256")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                    }
                    .padding(14)
                    .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
                }

                if let fingerprint = store.apkFingerprint {
                    VStack(alignment: .leading, spacing: 8) {
                        AuroraInfoRow(label: "文件", value: fingerprint.name, icon: "doc.fill")
                        AuroraRowDivider()
                        AuroraInfoRow(label: "大小", value: "\(fingerprint.size.formatted()) 字节", icon: "externaldrive.fill")
                        AuroraRowDivider()
                        VStack(alignment: .leading, spacing: 5) {
                            Text("SHA-256")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                            Text(fingerprint.sha256)
                                .font(.system(.footnote, design: .monospaced))
                                .textSelection(.enabled)
                        }
                        .padding(.vertical, 4)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
                }

                if let apkError {
                    errorBanner(apkError)
                }
            }
        }
    }

    // MARK: - RSA key

    private var rsaKeySection: some View {
        toolSection(
            title: "本机 ADB 调试密钥",
            footer: "车机弹出“允许调试”对话框时，可核对此指纹确认来自本机 iPhone。",
            feature: .remote
        ) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    AuroraIconBadge(
                        systemImage: "key.fill",
                        colors: AuroraFeature.remote.badge,
                        size: 34
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        Text("存储方式")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Text(store.keyPersisted ? "iOS Keychain 持久化" : "本次会话临时密钥")
                            .font(.body.weight(.medium))
                    }
                    Spacer(minLength: 0)
                }

                AuroraRowDivider()

                VStack(alignment: .leading, spacing: 5) {
                    Text("RSA-2048 SHA-256 指纹")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text(store.keyFingerprint)
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                }
                .padding(.vertical, 4)

                HStack(spacing: 10) {
                    Button {
                        UIPasteboard.general.string = store.keyFingerprint
                    } label: {
                        Label("复制指纹", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact))

                    Button(role: .destructive) {
                        confirmResetKey = true
                    } label: {
                        Label("重新生成密钥", systemImage: "arrow.triangle.2.circlepath")
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .danger, size: .compact))
                }
                .padding(.top, 4)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        }
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundStyle(AuroraColor.danger)
            Text(message)
                .font(.footnote)
                .foregroundStyle(AuroraColor.danger)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(AuroraColor.dangerTint, in: RoundedRectangle(cornerRadius: AuroraMetrics.radiusMD, style: .continuous))
    }

    private func inspectAPK(_ result: Result<URL, Error>) {
        apkError = nil
        switch result {
        case .failure(let error):
            if (error as NSError).code != NSUserCancelledError { apkError = error.localizedDescription }
        case .success(let url):
            inspectingAPK = true
            Task { @MainActor in
                defer { inspectingAPK = false }
                do {
                    let fp = try await store.importCustomAPKAsync(from: url)
                    store.appendLog("已校验并导入 APK：\(fp.name)（SHA-256 前 12 位 \(fp.sha256.prefix(12))）")
                } catch {
                    apkError = error.localizedDescription
                }
            }
        }
    }

    @MainActor
    private func readQR(_ item: PhotosPickerItem?) async {
        guard !Task.isCancelled else { return }
        qrError = nil
        guard let item else { return }
        do {
            let data = try await item.loadTransferable(type: Data.self)
            let text = try await Task.detached(priority: .userInitiated) {
                try LocalInspection.qrText(in: data)
            }.value
            try Task.checkCancellation()
            applyQRText(text, source: "照片识别")
        } catch {
            if !Task.isCancelled { qrError = error.localizedDescription }
        }
    }

    private func applyQRText(_ text: String, source: String) {
        qrError = nil
        store.handleUniversalQRCode(text) { destination in
            if destination != .tools {
                onNavigate?(destination)
            }
        }
    }
}
