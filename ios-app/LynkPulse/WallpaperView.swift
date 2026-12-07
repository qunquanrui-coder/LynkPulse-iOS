import AVKit
import PhotosUI
import SafariServices
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// 动态壁纸页面：云端壁纸状态查询 + 上传前本地 MP4 循环预览（`AVPlayer`）+ 局域网扫码直传 + 壁纸组件安装
struct WallpaperView: View {
    @ObservedObject var store: AppSessionStore
    @ObservedObject var control: VehicleControlClient
    var onNavigate: ((AppDestination) -> Void)? = nil

    @Environment(\.colorScheme) private var scheme
    @Environment(\.openURL) private var openURL

    @State private var showScanner = false
    @State private var activeUploadURL: IdentifiableUploadURL?
    @State private var scanError: String?

    // Local MP4 preview before upload
    @State private var pickedVideoItem: PhotosPickerItem?
    @State private var pickingVideoFile = false
    @State private var previewPlayer: AVPlayer?
    @State private var previewFileName: String?
    @State private var previewFileSizeText: String?
    @State private var isLoadingPreview = false
    @State private var loopObserver: NSObjectProtocol?

    private struct IdentifiableUploadURL: Identifiable {
        let id = UUID()
        let url: URL
    }

    private var isMatchedReady: Bool {
        guard let vehicle = store.boundVehicle else { return false }
        return control.phase.isReady && control.connectedBindingId == vehicle.bindingId
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                wallpaperStatusCard
                localPreviewCard
                mp4UploadCard
                wallpaperPackageCard
            }
            .auroraPageContainer(topPadding: 10, bottomPadding: 28)
        }
        .background(AuroraBackdrop())
        .auroraAccent(AuroraColor.brand)
        .navigationTitle("动态壁纸")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if let pending = store.pendingWallpaperUploadURL {
                store.pendingWallpaperUploadURL = nil
                activeUploadURL = IdentifiableUploadURL(url: pending)
            }
            if let vehicle = store.boundVehicle {
                control.loadCachedTelemetry(for: vehicle.bindingId)
                if isMatchedReady && !control.wallpaperStatus.hasData && control.canQueryWallpaperStatus {
                    control.refreshWallpaperStatus()
                }
            }
        }
        .onDisappear {
            tearDownPreviewPlayer()
        }
        .onChange(of: store.pendingWallpaperUploadURL) { newURL in
            if let url = newURL {
                store.pendingWallpaperUploadURL = nil
                activeUploadURL = IdentifiableUploadURL(url: url)
            }
        }
        .onChange(of: pickedVideoItem) { newItem in
            guard let newItem else { return }
            loadPhotosVideoForPreview(newItem)
        }
        .fileImporter(
            isPresented: $pickingVideoFile,
            allowedContentTypes: [.mpeg4Movie, .movie]
        ) { result in
            if case .success(let url) = result {
                loadFileVideoForPreview(url)
            }
        }
        .sheet(isPresented: $showScanner) {
            QRScannerSheet { code in
                handleWallpaperQR(code)
            }
        }
        .sheet(item: $activeUploadURL) { item in
            InAppSafariView(url: item.url)
                .ignoresSafeArea()
        }
    }

    // MARK: - 1. Cloud Wallpaper Status

    private var wallpaperStatusCard: some View {
        let wp = control.wallpaperStatus
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                WarmIconTile(systemImage: "photo.on.rectangle.angled", tint: AuroraColor.brand, size: 44)
                VStack(alignment: .leading, spacing: 3) {
                    Text("车机壁纸状态")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.primary)
                    Text(!control.wallpaperStatusSupported ? "当前车机版本暂未开放远程状态查询" : wp.summaryText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 8)
                if control.wallpaperStatusSupported {
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        if isMatchedReady {
                            control.refreshWallpaperStatus()
                        } else if store.boundVehicle != nil {
                            store.connectVehicleControl()
                        }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 36, height: 36)
                            .background(AuroraSurface.warmTint(scheme), in: Circle())
                    }
                    .buttonStyle(AuroraPressStyle(scale: 0.94))
                    .disabled(store.boundVehicle == nil || control.pendingCommandLabel != nil)
                }
            }

            if wp.hasData {
                AuroraRowDivider()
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
            } else if store.boundVehicle == nil {
                Text("绑定车辆后，可远程查询车机当前启用的动态壁纸状态。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("车机端仅开放状态只读查询；更换壁纸请在上传完成后于车机屏幕点选设为壁纸。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(18)
        .auroraHeroCard(cornerRadius: AuroraMetrics.radiusXL)
    }

    // MARK: - 2. Local MP4 Looping Preview (`AVPlayer`)

    private var localPreviewCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            AuroraSectionHeader(
                title: "上传前本地预览",
                subtitle: "车机中控宽屏比例预览 MP4 循环播放效果"
            )

            if let player = previewPlayer {
                VideoPlayer(player: player)
                    .aspectRatio(16.0 / 9.0, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(AuroraColor.cardStroke, lineWidth: AuroraStroke.hairline)
                    )

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(previewFileName ?? "已选视频")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        if let sizeText = previewFileSizeText {
                            Text(sizeText)
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Button("关闭预览", role: .destructive) {
                        tearDownPreviewPlayer()
                    }
                    .font(.caption.weight(.semibold))
                }
            } else if isLoadingPreview {
                HStack {
                    Spacer()
                    ProgressView("正在载入本地视频预览…")
                        .font(.caption)
                        .padding(.vertical, 24)
                    Spacer()
                }
                .background(AuroraSurface.warmTint(scheme), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }

            HStack(spacing: 10) {
                PhotosPicker(
                    selection: $pickedVideoItem,
                    matching: .videos
                ) {
                    Label("从相册选视频预览", systemImage: "photo.on.rectangle")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(AuroraSurface.warmTint(scheme), in: Capsule())
                }
                .buttonStyle(AuroraPressStyle(scale: 0.97))

                Button {
                    pickingVideoFile = true
                } label: {
                    Label("从文件选取", systemImage: "folder")
                }
                .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact, fullWidth: false))
            }
        }
        .padding(18)
        .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
    }

    // MARK: - 3. LAN QR Upload Custom MP4

    private var mp4UploadCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            AuroraSectionHeader(
                title: "扫码上传 MP4 到车机",
                subtitle: "局域网直传 · 不经过云端服务器"
            )

            VStack(alignment: .leading, spacing: 10) {
                stepLine(number: "1", text: "手机与车机连接同一车机热点或局域网 Wi-Fi")
                stepLine(number: "2", text: "在车机端打开「动态壁纸 → 扫码上传视频」二维码")
                stepLine(number: "3", text: "点击下方扫码直连上传页，选 MP4 直传车机，完成后在车机「我的」中设为壁纸")
            }

            if let scanError {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(AuroraColor.danger)
                        .padding(.top, 1)
                    Text(scanError)
                        .font(.caption)
                        .foregroundStyle(AuroraColor.danger)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .background(AuroraColor.dangerTint, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            Button {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                scanError = nil
                showScanner = true
            } label: {
                Label("扫码上传 MP4", systemImage: "qrcode.viewfinder")
            }
            .buttonStyle(AuroraButtonStyle(kind: .primary))

            if let lastURL = store.lastWallpaperUploadURL {
                AuroraRowDivider()
                VStack(alignment: .leading, spacing: 8) {
                    Text("最近识别的上传地址")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(lastURL.absoluteString)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                    HStack(spacing: 10) {
                        Button {
                            activeUploadURL = IdentifiableUploadURL(url: lastURL)
                        } label: {
                            Text("在 App 内打开")
                        }
                        .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact))

                        Button {
                            openURL(lastURL)
                        } label: {
                            Text("系统 Safari 打开")
                        }
                        .buttonStyle(AuroraButtonStyle(kind: .ghost, size: .compact))
                    }
                }
            }
        }
        .padding(18)
        .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
    }

    private func stepLine(number: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number)
                .font(.caption2.monospacedDigit().weight(.bold))
                .foregroundStyle(AuroraColor.brand)
                .frame(width: 20, height: 20)
                .background(AuroraColor.softIconTile, in: Circle())
            Text(text)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - 4. Wallpaper Component Installer Entry

    private var wallpaperPackageCard: some View {
        AuroraGroupedCard {
            AuroraNavRow(
                systemImage: "arrow.down.square",
                colors: AuroraFeature.install.badge,
                title: "安装或更新动态壁纸组件",
                subtitle: "前往车机安装页无线推送车机端壁纸服务"
            ) {
                onNavigate?(.installer)
            }
        }
    }

    // MARK: - Preview & QR Helpers

    private func loadPhotosVideoForPreview(_ item: PhotosPickerItem) {
        isLoadingPreview = true
        Task {
            defer { Task { @MainActor in isLoadingPreview = false } }
            guard let data = try? await item.loadTransferable(type: Data.self), !data.isEmpty else { return }
            let tempURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("wallpaper-preview-\(Int(Date().timeIntervalSince1970)).mp4")
            try? data.write(to: tempURL, options: .atomic)
            let sizeStr = ByteCountFormatter.string(fromByteCount: Int64(data.count), countStyle: .file)
            await MainActor.run {
                startLoopingPreview(url: tempURL, fileName: "相册已选视频.mp4", sizeText: sizeStr)
            }
        }
    }

    private func loadFileVideoForPreview(_ url: URL) {
        isLoadingPreview = true
        Task {
            defer { Task { @MainActor in isLoadingPreview = false } }
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url), !data.isEmpty else { return }
            let tempURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("wallpaper-preview-\(Int(Date().timeIntervalSince1970)).mp4")
            try? data.write(to: tempURL, options: .atomic)
            let sizeStr = ByteCountFormatter.string(fromByteCount: Int64(data.count), countStyle: .file)
            let name = url.lastPathComponent
            await MainActor.run {
                startLoopingPreview(url: tempURL, fileName: name, sizeText: sizeStr)
            }
        }
    }

    private func startLoopingPreview(url: URL, fileName: String, sizeText: String) {
        tearDownPreviewPlayer()
        let item = AVPlayerItem(url: url)
        let player = AVPlayer(playerItem: item)
        player.isMuted = true
        loopObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak player] _ in
            player?.seek(to: .zero)
            player?.play()
        }
        previewFileName = fileName
        previewFileSizeText = sizeText
        previewPlayer = player
        player.play()
    }

    private func tearDownPreviewPlayer() {
        previewPlayer?.pause()
        previewPlayer = nil
        previewFileName = nil
        previewFileSizeText = nil
        if let obs = loopObserver {
            NotificationCenter.default.removeObserver(obs)
            loopObserver = nil
        }
    }

    private func handleWallpaperQR(_ rawCode: String) {
        guard let url = AppSessionStore.parsePrivateLANHTTPURL(from: rawCode) else {
            scanError = "未识别到有效的车机局域网上传地址（需为私有网段 http:// 地址）。请确认扫描的是车机「扫码上传视频」页面中的二维码。"
            store.appendLog("动态壁纸扫码失败：非局域网上传二维码。", isError: true)
            return
        }
        scanError = nil
        store.lastWallpaperUploadURL = url
        store.appendLog("识别到车机壁纸上传地址：\(url.host ?? ""):\(url.port ?? 80)")
        activeUploadURL = IdentifiableUploadURL(url: url)
    }
}

// MARK: - In-App Safari Sheet (`SFSafariViewController`)

struct InAppSafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let vc = SFSafariViewController(url: url)
        vc.dismissButtonStyle = .done
        return vc
    }

    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}
