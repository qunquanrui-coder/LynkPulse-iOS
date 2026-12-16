import AVFoundation
import AVKit
import PhotosUI
import SafariServices
import SwiftUI
import UIKit
import UniformTypeIdentifiers

private enum WallpaperStudioTab: Int, CaseIterable, Identifiable {
    case centerScreen = 0
    case rearClock = 1

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .centerScreen: return "中控动态壁纸"
        case .rearClock: return "后排时钟屏保"
        }
    }
}

/// 动态壁纸与后排屏保工作室：
/// - 中控动态壁纸：云端状态查询 + 上传前 16:9 循环预览 + 局域网扫码上传
/// - 后排时钟屏保（v2.3）：2:1（1280×640）叠时钟取景裁切 + 照片/GIF/动态 WebP/静音 MP4（≤24MB、≤60s）原生扫码直传
struct WallpaperView: View {
    @ObservedObject var store: AppSessionStore
    @ObservedObject var control: VehicleControlClient
    var onNavigate: ((AppDestination) -> Void)? = nil

    @Environment(\.colorScheme) private var scheme
    @Environment(\.openURL) private var openURL

    @State private var activeTab: WallpaperStudioTab = .centerScreen

    // Center-screen wallpaper state
    @State private var activeSheet: WallpaperActiveSheet?
    @State private var pendingSafariURL: URL?
    @State private var scanError: String?
    @State private var pickedVideoItem: PhotosPickerItem?
    @State private var pickingVideoFile = false
    @State private var previewPlayer: AVPlayer?
    @State private var previewTempURL: URL?
    @State private var previewFileName: String?
    @State private var previewFileSizeText: String?
    @State private var isLoadingPreview = false
    @State private var loopObserver: NSObjectProtocol?

    // Rear-clock screensaver studio state
    @State private var rearPickedPhotoItem: PhotosPickerItem?
    @State private var rearPickingFile = false
    @State private var rearMediaData: Data?
    @State private var rearMediaFilename: String = "photo.jpg"
    @State private var rearMediaKind: RearClockMediaKind = .staticPhoto
    @State private var rearPreviewImage: UIImage?
    @State private var rearVideoPlayer: AVPlayer?
    @State private var rearTempVideoURL: URL?
    @State private var rearVideoLoopObserver: NSObjectProtocol?
    @State private var rearMediaNaturalSize: CGSize = CGSize(width: 1280, height: 640)
    @State private var rearVideoDuration: Double?
    @State private var rearZoom: Double = 1.0
    @State private var rearPanOffset: CGSize = .zero
    @State private var rearDragStartOffset: CGSize = .zero
    @State private var rearStageWidth: CGFloat = 340
    @State private var rearShowClockOverlay: Bool = true
    @State private var rearIsLoadingMedia = false
    @State private var rearIsUploading = false
    @State private var rearStatusMessage: String?
    @State private var rearStatusIsError = false
    @State private var rearLastEndpoint: RearClockUploadEndpoint?

    private enum WallpaperActiveSheet: Identifiable {
        case centerScanner
        case rearScanner
        case safari(URL)

        var id: String {
            switch self {
            case .centerScanner: return "centerScanner"
            case .rearScanner: return "rearScanner"
            case .safari(let url): return "safari:\(url.absoluteString)"
            }
        }
    }

    private static var rearClockAllowedTypes: [UTType] {
        var list: [UTType] = [.image, .jpeg, .png, .gif, .mpeg4Movie]
        if let webp = UTType(filenameExtension: "webp") {
            list.append(webp)
        }
        return list
    }

    private var isMatchedReady: Bool {
        guard let vehicle = store.boundVehicle else { return false }
        return control.phase.isReady && control.connectedBindingId == vehicle.bindingId
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AuroraMetrics.pageSpacing) {
                AuroraSegmented(
                    selection: $activeTab,
                    options: WallpaperStudioTab.allCases.map { ($0, $0.title) }
                )

                if activeTab == .centerScreen {
                    wallpaperStatusCard
                    localPreviewCard
                    mp4UploadCard
                    wallpaperPackageCard
                } else {
                    rearClockHeroCard
                    rearClockStageCard
                    rearClockUploadCard
                }
            }
            .auroraPageContainer(topPadding: 10, bottomPadding: 28)
        }
        .background(AuroraBackdrop())
        .auroraAccent(AuroraColor.brand)
        .onAppear {
            if let pending = store.pendingWallpaperUploadURL {
                store.pendingWallpaperUploadURL = nil
                activeSheet = .safari(pending)
            }
            if let vehicle = store.boundVehicle {
                control.loadCachedTelemetry(for: vehicle.bindingId)
                if isMatchedReady && !control.wallpaperStatus.hasData && control.canQueryWallpaperStatus {
                    control.refreshWallpaperStatus()
                }
            }
            if activeTab == .centerScreen {
                previewPlayer?.play()
            } else {
                rearVideoPlayer?.play()
            }
        }
        .onDisappear {
            tearDownPreviewPlayer()
            tearDownRearVideoPlayer()
        }
        .onChange(of: activeTab) { newTab in
            if newTab == .centerScreen {
                rearVideoPlayer?.pause()
                previewPlayer?.play()
            } else {
                previewPlayer?.pause()
                rearVideoPlayer?.play()
            }
        }
        .onChange(of: rearZoom) { _ in
            clampRearPanToCurrentZoom()
        }
        .onChange(of: store.pendingWallpaperUploadURL) { newURL in
            if let url = newURL {
                store.pendingWallpaperUploadURL = nil
                activeSheet = .safari(url)
            }
        }
        .onChange(of: pickedVideoItem) { newItem in
            guard let newItem else { return }
            loadPhotosVideoForPreview(newItem)
        }
        .onChange(of: rearPickedPhotoItem) { newItem in
            guard let newItem else { return }
            loadRearPickedItem(newItem)
        }
        .sheet(item: $activeSheet, onDismiss: {
            if let queued = pendingSafariURL {
                pendingSafariURL = nil
                activeSheet = .safari(queued)
            }
        }) { sheet in
            switch sheet {
            case .centerScanner:
                QRScannerSheet { code in
                    handleWallpaperQR(code)
                }
            case .rearScanner:
                QRScannerSheet { code in
                    handleRearClockQR(code)
                }
            case .safari(let url):
                InAppSafariView(url: url)
                    .ignoresSafeArea()
            }
        }
    }

    // MARK: - Center Screen: 1. Cloud Wallpaper Status

    private var wallpaperStatusCard: some View {
        let wp = control.wallpaperStatus
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                AuroraGlyphTile(.wallpaper, size: .s44, tint: AuroraColor.brand)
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
                        AuroraHaptics.tap()
                        if isMatchedReady {
                            control.refreshWallpaperStatus()
                        } else if store.boundVehicle != nil {
                            store.connectVehicleControl()
                        }
                    } label: {
                        Image(aurora: .refresh)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 36, height: 36)
                            .background(AuroraSurface.warmTint(scheme), in: Circle())
                    }
                    .buttonStyle(AuroraPressStyle(scale: 0.94))
                    .disabled(store.boundVehicle == nil || control.pendingCommandLabel != nil)
                    .accessibilityLabel("刷新壁纸状态")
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
        .padding(AuroraMetrics.cardPaddingHero)
        .auroraHeroCard(cornerRadius: AuroraMetrics.radiusXL)
    }

    // MARK: - Center Screen: 2. Local MP4 Looping Preview (`AVPlayer`)

    private var localPreviewCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            AuroraSectionHeader(
                title: "上传前本地预览",
                subtitle: "车机中控宽屏比例预览 MP4 循环播放效果"
            )

            if let player = previewPlayer {
                VideoPlayer(player: player)
                    .aspectRatio(16.0 / 9.0, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: AuroraMetrics.radiusSM, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: AuroraMetrics.radiusSM, style: .continuous)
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
                HStack(spacing: 8) {
                    Spacer()
                    AuroraInlineSpinner()
                    Text("正在载入本地视频预览…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 24)
                    Spacer()
                }
                .background(AuroraSurface.warmTint(scheme), in: RoundedRectangle(cornerRadius: AuroraMetrics.radiusSM, style: .continuous))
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
                        .frame(height: 44)
                        .background(AuroraSurface.warmTint(scheme), in: Capsule())
                        .overlay(Capsule().stroke(AuroraColor.goldStroke.opacity(0.42), lineWidth: AuroraStroke.hairline))
                }
                .buttonStyle(AuroraPressStyle(scale: 0.97))

                Button {
                    pickingVideoFile = true
                } label: {
                    Label("从文件选取", aurora: .folder)
                }
                .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact, fullWidth: false))
            }
        }
        .padding(AuroraMetrics.cardPaddingHero)
        .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        .fileImporter(
            isPresented: $pickingVideoFile,
            allowedContentTypes: [.mpeg4Movie, .movie]
        ) { result in
            if case .success(let url) = result {
                loadFileVideoForPreview(url)
            }
        }
    }

    // MARK: - Center Screen: 3. LAN QR Upload Custom MP4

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
                    Image(aurora: .warning, selected: true)
                        .font(.caption)
                        .foregroundStyle(AuroraColor.danger)
                        .padding(.top, 1)
                    Text(scanError)
                        .font(.caption)
                        .foregroundStyle(AuroraColor.danger)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .background(AuroraColor.dangerTint, in: RoundedRectangle(cornerRadius: AuroraMetrics.radiusSM, style: .continuous))
            }

            Button {
                AuroraHaptics.firm()
                scanError = nil
                activeSheet = .centerScanner
            } label: {
                Label("扫码上传 MP4", aurora: .scan)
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
                            activeSheet = .safari(lastURL)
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
        .padding(AuroraMetrics.cardPaddingHero)
        .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
    }

    // MARK: - Center Screen: 4. Wallpaper Component Installer Entry

    private var wallpaperPackageCard: some View {
        AuroraGroupedCard {
            AuroraNavRow(
                symbol: .installer,
                tint: AuroraFeature.install.color,
                title: "安装或更新动态壁纸组件",
                subtitle: "前往车机安装页无线推送车机端壁纸服务"
            ) {
                onNavigate?(.installer)
            }
        }
    }

    // MARK: - Rear Clock Studio: 1. Hero Card

    private var rearClockHeroCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                AuroraGlyphTile(.rearClock, size: .s44, tint: AuroraColor.brand)
                VStack(alignment: .leading, spacing: 3) {
                    Text("后排吸顶屏 · 时钟屏保")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.primary)
                    Text("支持照片、GIF、动态 WebP 与静音 MP4（≤24 MB · 1080p · ≤60s）")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            HStack(spacing: 8) {
                formatPill("照片", active: rearMediaData != nil && rearMediaKind == .staticPhoto)
                formatPill("GIF", active: rearMediaData != nil && rearMediaKind == .animatedGIF)
                formatPill("WebP", active: rearMediaData != nil && rearMediaKind == .animatedWebP)
                formatPill("MP4", active: rearMediaData != nil && rearMediaKind == .videoMP4)
            }
        }
        .padding(AuroraMetrics.cardPaddingHero)
        .auroraHeroCard(cornerRadius: AuroraMetrics.radiusXL)
    }

    private func formatPill(_ title: String, active: Bool) -> some View {
        Text(title)
            .font(AuroraType.badge)
            .foregroundStyle(active ? AuroraColor.brand : Color.secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(
                active ? AuroraColor.selectionFill : AuroraSurface.warmTint(scheme),
                in: Capsule()
            )
            .overlay(
                Capsule().stroke(
                    active ? AuroraColor.goldStroke : AuroraColor.cardStroke.opacity(0.6),
                    lineWidth: AuroraStroke.hairline
                )
            )
    }

    // MARK: - Rear Clock Studio: 2. Interactive 2:1 (1280×640) Framing Stage

    private var rearClockStageCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                AuroraSectionHeader(
                    title: "2:1 屏保取景与裁切",
                    subtitle: rearMediaData == nil ? "示例底图 · 选取本地素材后可拖拽取景" : "\(rearMediaKind.title) · \(rearMediaFilename)"
                )
                Spacer(minLength: 8)
                Button {
                    AuroraHaptics.select()
                    rearShowClockOverlay.toggle()
                } label: {
                    Text(rearShowClockOverlay ? "隐藏时钟" : "时钟示意")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(AuroraColor.brand)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(AuroraColor.brandTint, in: Capsule())
                        .frame(minHeight: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(AuroraPressStyle(scale: 0.95))
            }

            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                let nat = rearMediaNaturalSize
                let baseScale = max(w / max(CGFloat(1), nat.width), h / max(CGFloat(1), nat.height))
                let zoomCG = CGFloat(rearZoom)
                let drawW = nat.width * baseScale * zoomCG
                let drawH = nat.height * baseScale * zoomCG
                let maxOffX = max(CGFloat(0), (drawW - w) / 2.0)
                let maxOffY = max(CGFloat(0), (drawH - h) / 2.0)
                let clampedX = min(maxOffX, max(-maxOffX, rearPanOffset.width))
                let clampedY = min(maxOffY, max(-maxOffY, rearPanOffset.height))
                let canPan = rearMediaData != nil && !rearIsUploading && (maxOffX > 0.5 || maxOffY > 0.5)

                ZStack {
                    Color.black

                    if let player = rearVideoPlayer {
                        VideoPlayer(player: player)
                            .disabled(true)
                            .frame(width: drawW, height: drawH)
                            .offset(x: clampedX, y: clampedY)
                    } else if let img = rearPreviewImage {
                        Image(uiImage: img)
                            .resizable()
                            .interpolation(.high)
                            .frame(width: drawW, height: drawH)
                            .offset(x: clampedX, y: clampedY)
                    } else {
                        Image("RearClockPreviewArt")
                            .resizable()
                            .interpolation(.high)
                            .scaledToFill()
                            .frame(width: w, height: h)
                    }

                    if rearShowClockOverlay {
                        VStack(alignment: .leading, spacing: 2) {
                            Spacer()
                            Text("08:26")
                                .font(.system(size: min(44, h * 0.30), weight: .semibold, design: .rounded).monospacedDigit())
                                .foregroundStyle(.white)
                                .shadow(color: .black.opacity(0.45), radius: 6, x: 0, y: 2)
                            Text("时钟位置仅作构图示意")
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.75))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, 18)
                        .padding(.bottom, 14)
                        .allowsHitTesting(false)
                    }

                    // Corner framing reticles
                    RearClockCropReticles()
                        .stroke(Color.white.opacity(0.65), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                        .padding(8)
                        .allowsHitTesting(false)
                }
                .frame(width: w, height: h)
                .clipShape(RoundedRectangle(cornerRadius: AuroraMetrics.radiusMD, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: AuroraMetrics.radiusMD, style: .continuous)
                        .stroke(AuroraColor.goldStroke.opacity(0.55), lineWidth: AuroraStroke.hairline)
                )
                .contentShape(Rectangle())
                .onAppear {
                    if w > 0 { rearStageWidth = w }
                }
                .onChange(of: w) { newWidth in
                    if newWidth > 0 { rearStageWidth = newWidth }
                }
                .gesture(
                    DragGesture()
                        .onChanged { value in
                            guard canPan else { return }
                            let nx = rearDragStartOffset.width + value.translation.width
                            let ny = rearDragStartOffset.height + value.translation.height
                            rearPanOffset = CGSize(
                                width: min(maxOffX, max(-maxOffX, nx)),
                                height: min(maxOffY, max(-maxOffY, ny))
                            )
                        }
                        .onEnded { _ in
                            rearDragStartOffset = rearPanOffset
                        },
                    including: canPan ? .all : .subviews
                )
            }
            .aspectRatio(2.0, contentMode: .fit)

            // Zoom slider (100% - 300%)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("画面缩放")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(Int((rearZoom * 100).rounded()))%")
                        .font(AuroraType.badge)
                        .foregroundStyle(AuroraColor.brand)
                    if rearZoom > 1.01 || rearPanOffset != .zero {
                        Button("复位") {
                            AuroraHaptics.soft()
                            withAnimation(AuroraMotion.snappy) {
                                rearZoom = 1.0
                                rearPanOffset = .zero
                                rearDragStartOffset = .zero
                            }
                        }
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.leading, 6)
                    }
                }
                Slider(value: $rearZoom, in: RearClockMediaSpec.minZoom...RearClockMediaSpec.maxZoom, step: 0.05)
                    .tint(AuroraColor.brand)
                    .disabled(rearMediaData == nil || rearIsUploading)
            }

            if rearIsLoadingMedia {
                HStack(spacing: 8) {
                    AuroraInlineSpinner()
                    Text("正在解析素材与校验动态规格…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 10) {
                PhotosPicker(
                    selection: $rearPickedPhotoItem,
                    matching: .any(of: [.images, .videos])
                ) {
                    Label(rearMediaData == nil ? "相册选图 / 视频" : "更换相册素材", systemImage: "photo.on.rectangle")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(AuroraSurface.warmTint(scheme), in: Capsule())
                        .overlay(Capsule().stroke(AuroraColor.goldStroke.opacity(0.42), lineWidth: AuroraStroke.hairline))
                }
                .buttonStyle(AuroraPressStyle(scale: 0.97))
                .disabled(rearIsUploading)

                Button {
                    rearPickingFile = true
                } label: {
                    Label("文件选取", aurora: .folder)
                }
                .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact, fullWidth: false))
                .disabled(rearIsUploading)
            }
        }
        .padding(AuroraMetrics.cardPaddingHero)
        .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        .fileImporter(
            isPresented: $rearPickingFile,
            allowedContentTypes: Self.rearClockAllowedTypes
        ) { result in
            if case .success(let url) = result {
                loadRearFileURL(url)
            }
        }
    }

    // MARK: - Rear Clock Studio: 3. Direct LAN Upload Card

    private var rearClockUploadCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            AuroraSectionHeader(
                title: "扫码直传后排屏保",
                subtitle: "支持单张替换与多图轮播连续上传"
            )

            VStack(alignment: .leading, spacing: 8) {
                stepLine(number: "1", text: "手机连接后排吸顶屏热点，打开车机「后排屏保 → 手机传图」二维码")
                stepLine(number: "2", text: "在上方选好照片、GIF、动态 WebP 或静音 MP4 并微调 2:1 构图")
                stepLine(number: "3", text: "扫码直接上传到车机，完成后在车机点击「应用到后屏」生效")
            }

            if let msg = rearStatusMessage {
                HStack(alignment: .top, spacing: 8) {
                    Image(aurora: rearStatusIsError ? .warning : .success, selected: true)
                        .font(.caption)
                        .foregroundStyle(rearStatusIsError ? AuroraColor.danger : AuroraColor.success)
                        .padding(.top, 1)
                    Text(msg)
                        .font(.caption)
                        .foregroundStyle(rearStatusIsError ? AuroraColor.danger : Color.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(10)
                .background(
                    (rearStatusIsError ? AuroraColor.dangerTint : AuroraColor.successTint),
                    in: RoundedRectangle(cornerRadius: AuroraMetrics.radiusSM, style: .continuous)
                )
            }

            Button {
                AuroraHaptics.firm()
                rearStatusMessage = nil
                activeSheet = .rearScanner
            } label: {
                HStack(spacing: 8) {
                    if rearIsUploading {
                        AuroraInlineSpinner(onPrimary: true)
                        Text("正在上传到后排车机…")
                    } else {
                        Image(aurora: .scan)
                        Text(rearMediaData == nil ? "扫码打开后排传图页" : "扫码直传已选素材到后排")
                    }
                }
            }
            .buttonStyle(AuroraButtonStyle(kind: .primary))
            .disabled(rearIsUploading)

            if let ep = rearLastEndpoint {
                HStack(spacing: 10) {
                    if rearMediaData != nil {
                        Button {
                            uploadPreparedRearMedia(to: ep)
                        } label: {
                            Text("再次传到 \(ep.host)")
                        }
                        .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact))
                        .disabled(rearIsUploading)
                    }
                    if let webURL = URL(string: "\(ep.baseURL)/\(ep.queryString)") {
                        Button {
                            activeSheet = .safari(webURL)
                        } label: {
                            Text("打开车机网页")
                        }
                        .buttonStyle(AuroraButtonStyle(kind: .ghost, size: .compact, fullWidth: rearMediaData == nil))
                    }
                }
            }
        }
        .padding(AuroraMetrics.cardPaddingHero)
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

    // MARK: - Rear Clock Media Loaders & Upload

    private func loadRearPickedItem(_ item: PhotosPickerItem) {
        rearIsLoadingMedia = true
        rearStatusMessage = nil
        Task {
            defer { Task { @MainActor in self.rearIsLoadingMedia = false } }
            if let movie = try? await item.loadTransferable(type: LightStudioPickedMovie.self) {
                let data = (try? Data(contentsOf: movie.url)) ?? Data()
                await applyRearLoadedMedia(data: data, filename: movie.url.lastPathComponent, videoURL: movie.url)
                return
            }
            if let data = try? await item.loadTransferable(type: Data.self), !data.isEmpty {
                let ext = item.supportedContentTypes.first?.preferredFilenameExtension ?? "jpg"
                await applyRearLoadedMedia(data: data, filename: "rear-media.\(ext)", videoURL: nil)
                return
            }
            await MainActor.run {
                rearStatusIsError = true
                rearStatusMessage = "无法读取所选相册素材，请重新选择或改用「文件选取」。"
            }
        }
    }

    private func loadRearFileURL(_ url: URL) {
        rearIsLoadingMedia = true
        rearStatusMessage = nil
        Task {
            defer { Task { @MainActor in self.rearIsLoadingMedia = false } }
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url), !data.isEmpty else {
                await MainActor.run {
                    rearStatusIsError = true
                    rearStatusMessage = "无法读取所选文件，请确认文件完整后重试。"
                }
                return
            }
            let tempCopy: URL?
            if url.pathExtension.lowercased() == "mp4" {
                let dest = FileManager.default.temporaryDirectory
                    .appendingPathComponent("rear-clock-\(UUID().uuidString).mp4")
                try? data.write(to: dest, options: .atomic)
                tempCopy = dest
            } else {
                tempCopy = nil
            }
            await applyRearLoadedMedia(data: data, filename: url.lastPathComponent, videoURL: tempCopy)
        }
    }

    @MainActor
    private func applyRearLoadedMedia(data: Data, filename: String, videoURL: URL?) async {
        let kind = RearClockMediaSpec.detectMediaKind(headerBytes: data, filename: filename)
        var vidDuration: Double?
        var naturalSize = CGSize(width: 1280, height: 640)
        var previewImg: UIImage?
        var localVideoURL = videoURL

        if kind == .videoMP4 {
            if localVideoURL == nil {
                let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("rear-clock-\(UUID().uuidString).mp4")
                try? data.write(to: tmp, options: .atomic)
                localVideoURL = tmp
            }
            if let vurl = localVideoURL {
                let asset = AVURLAsset(url: vurl)
                if let cmDur = try? await asset.load(.duration) {
                    let secs = CMTimeGetSeconds(cmDur)
                    if secs.isFinite && secs > 0 { vidDuration = secs }
                }
                if let track = try? await asset.loadTracks(withMediaType: .video).first,
                   let sz = try? await track.load(.naturalSize),
                   let xf = try? await track.load(.preferredTransform) {
                    let applied = sz.applying(xf)
                    naturalSize = CGSize(width: max(1, abs(applied.width)), height: max(1, abs(applied.height)))
                }
            }
        } else if let ui = UIImage(data: data) {
            previewImg = ui
            naturalSize = ui.size
        }

        if kind == .videoMP4 && vidDuration == nil {
            if let tmp = localVideoURL {
                try? FileManager.default.removeItem(at: tmp)
            }
            rearStatusIsError = true
            rearStatusMessage = "无法读取 MP4 视频时长或视频已损坏，请换用标准 MP4 文件。"
            return
        }

        if let err = RearClockMediaSpec.validate(kind: kind, byteCount: data.count, videoDurationSeconds: vidDuration) {
            if let tmp = localVideoURL {
                try? FileManager.default.removeItem(at: tmp)
            }
            rearStatusIsError = true
            rearStatusMessage = err
            return
        }

        tearDownRearVideoPlayer()
        rearMediaData = data
        rearMediaFilename = filename
        rearMediaKind = kind
        rearPreviewImage = previewImg
        rearMediaNaturalSize = naturalSize
        rearVideoDuration = vidDuration
        rearZoom = 1.0
        rearPanOffset = .zero
        rearDragStartOffset = .zero
        rearStatusIsError = false

        let sizeStr = ByteCountFormatter.string(fromByteCount: Int64(data.count), countStyle: .file)
        if kind == .videoMP4, let vurl = localVideoURL {
            rearTempVideoURL = vurl
            startRearLoopingVideo(url: vurl)
            let durStr = vidDuration.map { String(format: " · %.1fs", $0) } ?? ""
            rearStatusMessage = "已载入静音 MP4（\(sizeStr)\(durStr)），拖拽与缩放调整构图后扫码上传。"
        } else {
            if let tmp = localVideoURL {
                try? FileManager.default.removeItem(at: tmp)
            }
            if kind.isDynamic {
                rearStatusMessage = "已载入\(kind.title)（\(sizeStr)），上传后可在后排车机预览动态循环效果。"
            } else {
                rearStatusMessage = "已载入照片（\(sizeStr)），拖拽与缩放至满意构图后扫码上传。"
            }
        }
    }

    private func clampRearPanToCurrentZoom() {
        let w = max(CGFloat(120), rearStageWidth)
        let h = w / 2.0
        let nat = rearMediaNaturalSize
        let baseScale = max(w / max(CGFloat(1), nat.width), h / max(CGFloat(1), nat.height))
        let zoomCG = CGFloat(rearZoom)
        let drawW = nat.width * baseScale * zoomCG
        let drawH = nat.height * baseScale * zoomCG
        let maxOffX = max(CGFloat(0), (drawW - w) / 2.0)
        let maxOffY = max(CGFloat(0), (drawH - h) / 2.0)
        let clamped = CGSize(
            width: min(maxOffX, max(-maxOffX, rearPanOffset.width)),
            height: min(maxOffY, max(-maxOffY, rearPanOffset.height))
        )
        rearPanOffset = clamped
        rearDragStartOffset = clamped
    }

    private func startRearLoopingVideo(url: URL) {
        let item = AVPlayerItem(url: url)
        let player = AVPlayer(playerItem: item)
        player.isMuted = true
        rearVideoLoopObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak player] _ in
            player?.seek(to: .zero)
            player?.play()
        }
        rearVideoPlayer = player
        player.play()
    }

    private func tearDownRearVideoPlayer() {
        rearVideoPlayer?.pause()
        rearVideoPlayer = nil
        if let obs = rearVideoLoopObserver {
            NotificationCenter.default.removeObserver(obs)
            rearVideoLoopObserver = nil
        }
        if let oldTemp = rearTempVideoURL {
            try? FileManager.default.removeItem(at: oldTemp)
            rearTempVideoURL = nil
        }
    }

    private func handleRearClockQR(_ rawCode: String) {
        guard let ep = RearClockUploadEndpoint.parse(qrString: rawCode) else {
            rearStatusIsError = true
            rearStatusMessage = "未识别到有效的车机局域网传图地址（需私有网段 http:// 地址与合法端口）。"
            return
        }
        rearLastEndpoint = ep
        if rearMediaData == nil {
            if let url = URL(string: "\(ep.baseURL)/\(ep.queryString)") {
                pendingSafariURL = url
            }
            return
        }
        uploadPreparedRearMedia(to: ep)
    }

    private func uploadPreparedRearMedia(to endpoint: RearClockUploadEndpoint) {
        guard let rawData = rearMediaData, !rearIsUploading else { return }
        clampRearPanToCurrentZoom()
        rearIsUploading = true
        rearStatusIsError = false
        rearStatusMessage = "正在准备上传素材到后排车机…"

        let kind = rearMediaKind
        let zoom = rearZoom
        let pan = rearPanOffset
        let stageW = max(CGFloat(120), rearStageWidth)
        let nat = rearMediaNaturalSize
        let staticImage = rearPreviewImage
        let originalFilename = rearMediaFilename

        Task {
            do {
                let uploadPayload: Data
                let cropOptions: String?
                let uploadFilename: String
                if kind.isDynamic {
                    uploadPayload = rawData
                    let natW = max(1.0, Double(nat.width))
                    let natH = max(1.0, Double(nat.height))
                    let baseK = max(RearClockMediaSpec.canvasWidth / natW, RearClockMediaSpec.canvasHeight / natH) * zoom
                    let scaledW = natW * baseK
                    let scaledH = natH * baseK
                    let previewScale = RearClockMediaSpec.canvasWidth / Double(stageW)
                    let offX = (RearClockMediaSpec.canvasWidth - scaledW) / 2.0 + Double(pan.width) * previewScale
                    let offY = (RearClockMediaSpec.canvasHeight - scaledH) / 2.0 + Double(pan.height) * previewScale
                    cropOptions = RearClockMediaSpec.cropOptionsString(
                        zoom: zoom,
                        offsetX: offX,
                        offsetY: offY,
                        scaledWidth: scaledW,
                        scaledHeight: scaledH
                    )
                    let fallbackExt: String
                    switch kind {
                    case .animatedGIF: fallbackExt = "clip.gif"
                    case .animatedWebP: fallbackExt = "clip.webp"
                    case .videoMP4: fallbackExt = "clip.mp4"
                    case .staticPhoto: fallbackExt = "photo.jpg"
                    }
                    uploadFilename = LightStudioQuickEndpoint.sanitizeFilename(originalFilename, fallback: fallbackExt)
                } else if let img = staticImage, let croppedJpeg = renderCroppedStaticRearJPEG(image: img, zoom: zoom, pan: pan, stageWidth: stageW) {
                    uploadPayload = croppedJpeg
                    cropOptions = nil
                    uploadFilename = "photo.jpg"
                } else {
                    uploadPayload = rawData
                    cropOptions = nil
                    uploadFilename = "photo.jpg"
                }

                let resultMsg = try await RearClockTransferClient.shared.upload(
                    endpoint: endpoint,
                    payload: uploadPayload,
                    filename: uploadFilename,
                    cropOptions: cropOptions
                ) { status in
                    Task { @MainActor in
                        self.rearStatusMessage = status
                    }
                }
                await MainActor.run {
                    self.rearIsUploading = false
                    self.rearStatusIsError = false
                    self.rearStatusMessage = resultMsg
                    AuroraHaptics.success()
                    store.appendLog("后排时钟屏保上传成功：\(endpoint.host):\(endpoint.port)")
                }
            } catch {
                await MainActor.run {
                    self.rearIsUploading = false
                    self.rearStatusIsError = true
                    self.rearStatusMessage = error.localizedDescription
                    AuroraHaptics.error()
                    store.appendLog("后排时钟屏保上传失败：\(error.localizedDescription)", isError: true)
                }
            }
        }
    }

    private func renderCroppedStaticRearJPEG(image: UIImage, zoom: Double, pan: CGSize, stageWidth: CGFloat) -> Data? {
        let canvas = CGSize(width: CGFloat(RearClockMediaSpec.canvasWidth), height: CGFloat(RearClockMediaSpec.canvasHeight))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let rendered = UIGraphicsImageRenderer(size: canvas, format: format).image { ctx in
            UIColor.black.setFill()
            ctx.fill(CGRect(origin: .zero, size: canvas))
            let iw = max(CGFloat(1), image.size.width)
            let ih = max(CGFloat(1), image.size.height)
            let k = max(canvas.width / iw, canvas.height / ih) * CGFloat(zoom)
            let dw = iw * k
            let dh = ih * k
            let previewScale = canvas.width / max(CGFloat(120), stageWidth)
            let rawX = (canvas.width - dw) / 2.0 + pan.width * previewScale
            let rawY = (canvas.height - dh) / 2.0 + pan.height * previewScale
            let clampedX = min(CGFloat(0), max(canvas.width - dw, rawX))
            let clampedY = min(CGFloat(0), max(canvas.height - dh, rawY))
            image.draw(in: CGRect(x: clampedX, y: clampedY, width: dw, height: dh))
        }
        return rendered.jpegData(compressionQuality: 0.92)
    }

    // MARK: - Center Screen Preview & QR Helpers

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
        previewTempURL = url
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
        if let oldTemp = previewTempURL {
            try? FileManager.default.removeItem(at: oldTemp)
            previewTempURL = nil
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
        pendingSafariURL = url
    }
}

// MARK: - Rear Clock Crop Reticles Shape

private struct RearClockCropReticles: Shape {
    func path(in rect: CGRect) -> Path {
        let len: CGFloat = 14
        var p = Path()
        // Top-left
        p.move(to: CGPoint(x: rect.minX, y: rect.minY + len))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.minX + len, y: rect.minY))
        // Top-right
        p.move(to: CGPoint(x: rect.maxX - len, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + len))
        // Bottom-left
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY - len))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX + len, y: rect.maxY))
        // Bottom-right
        p.move(to: CGPoint(x: rect.maxX - len, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - len))
        return p
    }
}

// MARK: - Rear Clock Direct LAN Transfer Client

private final class RearClockTransferClient {
    static let shared = RearClockTransferClient()

    private lazy var lanSession: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.allowsCellularAccess = false
        config.allowsConstrainedNetworkAccess = true
        config.allowsExpensiveNetworkAccess = true
        config.waitsForConnectivity = false
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 180
        return URLSession(configuration: config)
    }()

    func upload(
        endpoint: RearClockUploadEndpoint,
        payload: Data,
        filename: String = "photo.jpg",
        cropOptions: String?,
        onStatus: @escaping @Sendable (String) -> Void
    ) async throws -> String {
        guard let uploadURL = endpoint.uploadURL(dynamicCropOptions: cropOptions),
              let statusURL = endpoint.statusURL
        else {
            throw NSError(domain: "RearClockTransfer", code: 1, userInfo: [NSLocalizedDescriptionKey: "后排传图地址无效，请重新扫码。"])
        }

        let safeFilename = LightStudioQuickEndpoint.sanitizeFilename(filename, fallback: "photo.jpg")
        onStatus("正在通过热点上传到后排车机（\(ByteCountFormatter.string(fromByteCount: Int64(payload.count), countStyle: .file))）…")
        let boundary = "Boundary-\(UUID().uuidString)"
        var body = Data()
        body.append(Data("--\(boundary)\r\n".utf8))
        body.append(Data("Content-Disposition: form-data; name=\"file\"; filename=\"\(safeFilename)\"\r\n".utf8))
        body.append(Data("Content-Type: application/octet-stream\r\n\r\n".utf8))
        body.append(payload)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))

        var req = URLRequest(url: uploadURL)
        req.httpMethod = "POST"
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        req.httpBody = body

        let (upData, upResp) = try await lanSession.data(for: req)
        let code = (upResp as? HTTPURLResponse)?.statusCode ?? -1
        guard (200..<300).contains(code),
              let upJson = try? JSONSerialization.jsonObject(with: upData) as? [String: Any],
              (upJson["ok"] as? Bool) == true
        else {
            throw NSError(domain: "RearClockTransfer", code: code, userInfo: [NSLocalizedDescriptionKey: "上传未完成（HTTP \(code)），请确认手机已连接后排热点并重新扫码。"])
        }

        onStatus("上传完毕，等待后排车机确认保存…")
        for _ in 0..<25 {
            try Task.checkCancellation()
            try await Task.sleep(nanoseconds: 350_000_000)
            var sreq = URLRequest(url: statusURL)
            sreq.cachePolicy = .reloadIgnoringLocalCacheData
            if let (sdata, sresp) = try? await lanSession.data(for: sreq),
               let scode = (sresp as? HTTPURLResponse)?.statusCode,
               (200..<300).contains(scode),
               let sjson = try? JSONSerialization.jsonObject(with: sdata) as? [String: Any] {
                let state = (sjson["state"] as? String) ?? ""
                if state == "accepted" {
                    return "后排屏保已保存！请在后排车机预览并点击「应用到后屏」（轮播模式可继续选下一张上传）。"
                }
                if state == "rejected" {
                    let reason = (sjson["message"] as? String) ?? "车机拒绝了该文件"
                    throw NSError(domain: "RearClockTransfer", code: 2, userInfo: [NSLocalizedDescriptionKey: reason])
                }
            }
        }
        throw NSError(domain: "RearClockTransfer", code: 3, userInfo: [NSLocalizedDescriptionKey: "车机尚未返回确认，请在后排屏幕查看是否已收到。"])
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
