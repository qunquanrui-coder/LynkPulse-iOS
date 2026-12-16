import AVFoundation
import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

private enum LightStudioWorkspaceMode: Int, CaseIterable, Identifiable {
    case localPack = 0
    case quickDirect = 1

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .localPack: return "本地精编打包"
        case .quickDirect: return "快捷直传车机"
        }
    }
}

struct LightStudioView: View {
    @ObservedObject var store: AppSessionStore
    @ObservedObject var studio: LightStudioDraftStore
    @Environment(\.colorScheme) private var scheme

    init(store: AppSessionStore) {
        self.store = store
        self.studio = store.lightStudio
    }

    @State private var workspaceMode: LightStudioWorkspaceMode = .localPack

    // Local pack state
    @State private var frontPhotoItem: PhotosPickerItem?
    @State private var rearPhotoItem: PhotosPickerItem?
    @State private var frontVideoItem: PhotosPickerItem?
    @State private var rearVideoItem: PhotosPickerItem?
    @State private var isLoadingVideo = false
    @State private var videoPreviewTask: Task<Void, Never>?

    @State private var isPlayingPreview = false
    @State private var previewProgress: Double = 0.0
    @State private var previewTickCount: Int = 0
    @State private var showLEDMatrixGrid = true

    @State private var pickingCustomFont = false
    @State private var importedFonts: [LightStudioImportedFont] = LightStudioCustomFontManager.listImportedFonts()

    @State private var isExporting = false
    @State private var exportProgress: Double = 0.0

    @State private var activeSheet: LightStudioActiveSheet?
    @State private var isTransferring = false

    // Fuel price template editor sheet
    @FocusState private var fuelFieldFocused: Bool
    @State private var fuelRegion = "今日油价"
    @State private var fuel92Price = "7.45"
    @State private var fuel95Price = "8.08"
    @State private var fuel98Price = ""

    private enum LightStudioActiveSheet: Identifiable {
        case qrScanner
        case fuelPrice

        var id: String {
            switch self {
            case .qrScanner: return "qrScanner"
            case .fuelPrice: return "fuelPrice"
            }
        }
    }

    // Quick direct upload state (v2.3)
    @State private var quickPickedItem: PhotosPickerItem?
    @State private var quickPickingFile = false
    @State private var quickIsLoadingMedia = false
    @State private var quickMediaData: Data?
    @State private var quickMediaFilename: String = ""
    @State private var quickMediaMimeType: String = "image/jpeg"
    @State private var quickMediaIsVideo: Bool = false
    @State private var quickPreviewImage: UIImage?
    @State private var quickVideoDuration: Double = 0
    @State private var quickWorkName: String = "光影领克"
    @State private var quickKind: LightStudioQuickKind = .auto
    @State private var quickTarget: LightStudioQuickTarget = .both
    @State private var quickFit: LightStudioFitMode = .fit
    @State private var quickRearLayout: LightStudioQuickRearLayout = .copy
    @State private var quickSeconds: Double = 5.0
    @State private var quickBrightness: Double = LightStudioQuickLimits.defaultBrightness
    @State private var quickStartSeconds: Double = 0.0
    @State private var quickTail: LightStudioQuickTail = .loop
    @State private var quickBlackThreshold: Int = LightStudioQuickLimits.defaultBlackThreshold
    @State private var quickIsSending = false
    @State private var quickStatusMessage: String?
    @State private var quickStatusIsError = false

    private static var fontImportTypes: [UTType] {
        var types: [UTType] = [.font, .data]
        if let ttf = UTType(filenameExtension: "ttf") { types.append(ttf) }
        if let otf = UTType(filenameExtension: "otf") { types.append(otf) }
        return types
    }

    private static var quickMediaFileTypes: [UTType] {
        var types: [UTType] = [.jpeg, .png, .mpeg4Movie, .quickTimeMovie, .image, .movie]
        if let webp = UTType(filenameExtension: "webp") {
            types.append(webp)
        }
        return types
    }

    private let previewTimer = Timer.publish(every: 0.08, on: .main, in: .common).autoconnect()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AuroraMetrics.pageSpacing) {
                AuroraSegmented(
                    selection: $workspaceMode,
                    options: LightStudioWorkspaceMode.allCases.map { ($0, $0.title) }
                )

                if workspaceMode == .localPack {
                    previewHeroSection
                    templatesAndFavoritesSection
                    metadataSection
                    sideEditorSection
                    exportAndSendSection
                } else {
                    quickDirectHeroCard
                    quickDirectMediaAndOptionsCard
                    quickDirectSendCard
                }
            }
            .auroraPageContainer(topPadding: 10, bottomPadding: 32)
        }
        .background(AuroraBackdrop())
        .auroraAccent(AuroraFeature.lights.color)
        .onReceive(previewTimer) { _ in
            guard workspaceMode == .localPack, isPlayingPreview else { return }
            let targetDuration = max(1.0, studio.workKind == .staticImage ? 2.5 : studio.duration)
            let step = 0.08 / targetDuration
            previewProgress = (previewProgress + step).truncatingRemainder(dividingBy: 1.0)
            previewTickCount += 1
            if studio.workKind == .dynamicVideo && previewTickCount % 3 == 0 {
                let elapsed = previewProgress * targetDuration
                if studio.frontConfig.mode == .video {
                    refreshVideoPreviewFrameAtTimeline(isRear: false, elapsed: elapsed)
                }
                if studio.rearConfig.mode == .video {
                    refreshVideoPreviewFrameAtTimeline(isRear: true, elapsed: elapsed)
                }
            }
        }
        .onAppear {
            consumePendingCarEndpointIfNeeded()
        }
        .onChange(of: store.pendingLightStudioEndpoint) { _ in
            consumePendingCarEndpointIfNeeded()
        }
        .onChange(of: frontPhotoItem) { newItem in
            loadPhoto(newItem, isRear: false)
        }
        .onChange(of: rearPhotoItem) { newItem in
            loadPhoto(newItem, isRear: true)
        }
        .onChange(of: frontVideoItem) { newItem in
            loadVideo(newItem, isRear: false)
        }
        .onChange(of: rearVideoItem) { newItem in
            loadVideo(newItem, isRear: true)
        }
        .onChange(of: quickPickedItem) { newItem in
            loadQuickPickedPhotoOrVideo(newItem)
        }
        .onChange(of: studio.frontConfig.videoStartTime) { newStart in
            refreshVideoPreviewFrame(isRear: false, seconds: newStart)
        }
        .onChange(of: studio.rearConfig.videoStartTime) { newStart in
            refreshVideoPreviewFrame(isRear: true, seconds: newStart)
        }
        .onChange(of: studio.workKind) { newKind in
            if newKind == .staticImage {
                isPlayingPreview = false
                studio.frontConfig.videoPreviewBlackout = false
                studio.rearConfig.videoPreviewBlackout = false
            }
        }
        .onChange(of: studio.currentDraftSignature) { newSig in
            if let existing = studio.readyPackage, existing.draftSignature != newSig {
                studio.readyPackage = nil
                if !isExporting && !isTransferring {
                    studio.exportIsError = false
                    studio.exportStatus = "灯语内容或参数已变更，请重新生成灯语包后再发送。"
                }
            }
        }
        .onDisappear {
            isPlayingPreview = false
        }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .qrScanner:
                QRScannerSheet { code in
                    if workspaceMode == .quickDirect {
                        handleQuickDirectQR(code)
                    } else {
                        handleCarReceiveQR(code)
                    }
                }
            case .fuelPrice:
                fuelPriceEditorSheet
            }
        }
    }

    // MARK: - 1. Hero & Live Pixel Matrix Preview (Local Pack)

    private var previewHeroSection: some View {
        let p = studio.workKind == .staticImage ? 0.0 : previewProgress
        let frontImg = LightStudioRenderer.renderFrame(
            config: studio.frontConfig,
            width: LightStudioCanvasSpec.frontWidth,
            height: LightStudioCanvasSpec.frontHeight,
            progress: p,
            isRearDualStrip: false
        )
        let rearImg = LightStudioRenderer.renderFrame(
            config: studio.rearConfig,
            width: LightStudioCanvasSpec.rearWidth,
            height: LightStudioCanvasSpec.rearHeight,
            progress: p,
            isRearDualStrip: true
        )

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                AuroraGlyphTile(
                    .lightStudio,
                    size: .s44,
                    tint: AuroraFeature.lights.color
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text("交互灯珠仿真画布")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.primary)
                    Text("领克 900 前后 1:1 物理像素实时预览")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 4)

                HStack(spacing: 6) {
                    Button {
                        AuroraHaptics.tap()
                        showLEDMatrixGrid.toggle()
                    } label: {
                        Label("点阵", systemImage: showLEDMatrixGrid ? "circle.grid.3x3.fill" : "circle.grid.3x3")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(showLEDMatrixGrid ? AuroraFeature.lights.color : Color.secondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                (showLEDMatrixGrid ? AuroraColor.brandTint : AuroraSurface.warmTint(scheme)),
                                in: Capsule()
                            )
                    }
                    .buttonStyle(AuroraPressStyle(scale: 0.95))

                    if studio.workKind == .dynamicVideo {
                        Button {
                            AuroraHaptics.tap()
                            isPlayingPreview.toggle()
                        } label: {
                            Label(isPlayingPreview ? "暂停" : "预览", systemImage: isPlayingPreview ? "pause.fill" : "play.fill")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(scheme == .dark ? AuroraPalette.onGoldDarkText : Color.white)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(AuroraFeature.lights.color, in: Capsule())
                        }
                        .buttonStyle(AuroraPressStyle(scale: 0.95))
                    }
                }
            }

            ledStripPreviewBox(
                frontImage: frontImg,
                rearImage: rearImg,
                rearLayoutLabel: studio.rearConfig.rearLayout.title
            )
        }
        .padding(18)
        .auroraHeroCard()
    }

    private func ledStripPreviewBox(frontImage: UIImage, rearImage: UIImage, rearLayoutLabel: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Label("前灯贯穿灯幕", systemImage: "car.front.waves.up")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(LightStudioCanvasSpec.frontWidth) × \(LightStudioCanvasSpec.frontHeight) px")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                Image(uiImage: frontImage)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .overlay {
                        if showLEDMatrixGrid {
                            LEDMatrixMaskOverlay(pitch: 4.5)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .padding(10)
                    .background(Color.black, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Color.white.opacity(0.12), lineWidth: 0.5)
                    )
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Label("后灯双段灯带（左右各 123×8）", systemImage: "car.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(rearLayoutLabel)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(AuroraFeature.lights.color)
                }

                ZStack {
                    Image(uiImage: rearImage)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .overlay {
                            if showLEDMatrixGrid {
                                LEDMatrixMaskOverlay(pitch: 4.0)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .padding(10)
                        .background(Color.black, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Color.white.opacity(0.12), lineWidth: 0.5)
                        )

                    VStack(spacing: 1) {
                        Rectangle()
                            .fill(Color.white.opacity(0.32))
                            .frame(width: 1, height: 10)
                        Text("车标")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white.opacity(0.82))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.black.opacity(0.88), in: Capsule())
                        Rectangle()
                            .fill(Color.white.opacity(0.32))
                            .frame(width: 1, height: 10)
                    }
                }
            }
        }
    }

    // MARK: - 2. Templates, Fuel Price Quick Card & Saved Works

    private var templatesAndFavoritesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            AuroraSectionHeader(
                title: "灵感模板与收藏夹",
                subtitle: "一键套用常用车语、油价牌或保存自定义方案"
            )
            .padding(.horizontal, 4)

            VStack(alignment: .leading, spacing: 14) {
                // Fuel price quick banner
                Button {
                    AuroraHaptics.tap()
                    activeSheet = .fuelPrice
                } label: {
                    HStack(spacing: 12) {
                        AuroraGlyphTile(.fuelPrice, size: .s38, tint: AuroraFeature.lights.color)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("今日油价灯语生成器")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.primary)
                            Text("自定义 92# / 95# / 98# 油价一键写入前后灯幕")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 6)
                        Text("定制")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AuroraColor.brand)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(AuroraColor.brandTint, in: Capsule())
                    }
                    .padding(12)
                    .background(AuroraSurface.warmTint(scheme), in: RoundedRectangle(cornerRadius: AuroraMetrics.radiusMD, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: AuroraMetrics.radiusMD, style: .continuous)
                            .stroke(AuroraColor.goldStroke.opacity(0.45), lineWidth: AuroraStroke.hairline)
                    )
                }
                .buttonStyle(AuroraPressStyle(scale: 0.98))

                VStack(alignment: .leading, spacing: 8) {
                    Text("一键场景模板")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(Array(LightStudioTemplate.presets.enumerated()), id: \.element.id) { pair in
                                let tpl = pair.element
                                let tint = templateColor(at: pair.offset)
                                Button {
                                    AuroraHaptics.tap()
                                    studio.applyTemplate(tpl)
                                } label: {
                                    Label(tpl.title, systemImage: tpl.id == "fuel_price" ? "fuelpump.fill" : "sparkles")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(tint)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(tint.opacity(0.12), in: Capsule())
                                }
                                .buttonStyle(AuroraPressStyle(scale: 0.96))
                            }
                        }
                        .padding(.trailing, 16)
                    }
                }

                AuroraRowDivider()

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Button {
                            AuroraHaptics.tap()
                            studio.saveCurrentWorkToLibrary()
                        } label: {
                            Label("收藏当前方案", systemImage: "bookmark.fill")
                        }
                        .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact, fullWidth: false))

                        Spacer(minLength: 8)

                        Text(studio.savedWorks.isEmpty ? "暂无收藏" : "已存 \(studio.savedWorks.count) 个方案")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    if !studio.savedWorks.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(studio.savedWorks) { saved in
                                    HStack(spacing: 6) {
                                        Button {
                                            AuroraHaptics.tap()
                                            studio.loadSavedWork(saved)
                                        } label: {
                                            HStack(spacing: 5) {
                                                Image(systemName: "star.fill")
                                                    .font(.caption2)
                                                    .foregroundStyle(AuroraColor.warning)
                                                Text(saved.workName)
                                                    .font(.caption.weight(.medium))
                                                    .foregroundStyle(.primary)
                                            }
                                        }
                                        .buttonStyle(.plain)

                                        Button {
                                            studio.deleteSavedWork(id: saved.id)
                                        } label: {
                                            Image(systemName: "xmark.circle.fill")
                                                .font(.caption)
                                                .foregroundStyle(Color(.tertiaryLabel))
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 7)
                                    .background(AuroraSurface.warmTint(scheme), in: Capsule())
                                }
                            }
                        }
                    }
                }
            }
            .padding(16)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        }
    }

    private var fuelPriceEditorSheet: some View {
        AuroraSheetContainer(title: "今日油价灯语", onDismiss: { activeSheet = nil }) {
            ScrollView {
                VStack(alignment: .leading, spacing: AuroraMetrics.pageSpacing) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("填写油价信息")
                            .font(AuroraType.sectionTitle)
                            .foregroundStyle(.primary)

                        HStack(spacing: 10) {
                            Text("标题/地区")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .frame(width: 64, alignment: .leading)
                            TextField("例如：上海油价 或 今日油价", text: $fuelRegion)
                                .focused($fuelFieldFocused)
                                .autocorrectionDisabled()
                                .auroraField()
                        }

                        HStack(spacing: 10) {
                            Text("92# 汽油")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .frame(width: 64, alignment: .leading)
                            TextField("7.45", text: $fuel92Price)
                                .keyboardType(.decimalPad)
                                .focused($fuelFieldFocused)
                                .auroraField()
                        }

                        HStack(spacing: 10) {
                            Text("95# 汽油")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .frame(width: 64, alignment: .leading)
                            TextField("8.08", text: $fuel95Price)
                                .keyboardType(.decimalPad)
                                .focused($fuelFieldFocused)
                                .auroraField()
                        }

                        HStack(spacing: 10) {
                            Text("98# (选填)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .frame(width: 64, alignment: .leading)
                            TextField("留空不显示", text: $fuel98Price)
                                .keyboardType(.decimalPad)
                                .focused($fuelFieldFocused)
                                .auroraField()
                        }

                        Text("前灯将完整展示各标号油价，后灯自动精简为 92#/95# 并匹配琥珀金高对比灯珠。")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .padding(AuroraMetrics.cardPadding)
                    .auroraCard(cornerRadius: AuroraMetrics.radiusLG)

                    Button {
                        fuelFieldFocused = false
                        AuroraHaptics.success()
                        applyCustomFuelPriceTemplate()
                        activeSheet = nil
                    } label: {
                        Text("写入前后灯语画布")
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .primary))
                }
                .auroraPageContainer(topPadding: 14, bottomPadding: 28)
            }
            .background(AuroraBackdrop())
            .auroraAccent(AuroraFeature.lights.color)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("完成") { fuelFieldFocused = false }
                }
            }
        }
    }

    private func applyCustomFuelPriceTemplate() {
        let title = fuelRegion.trimmingCharacters(in: .whitespacesAndNewlines)
        let p92 = fuel92Price.trimmingCharacters(in: .whitespacesAndNewlines)
        let p95 = fuel95Price.trimmingCharacters(in: .whitespacesAndNewlines)
        let p98 = fuel98Price.trimmingCharacters(in: .whitespacesAndNewlines)

        var frontParts: [String] = []
        if !p92.isEmpty { frontParts.append("92# \(p92)") }
        if !p95.isEmpty { frontParts.append("95# \(p95)") }
        if !p98.isEmpty { frontParts.append("98# \(p98)") }
        let frontText = frontParts.isEmpty ? "92# 7.45  95# 8.08" : frontParts.joined(separator: "  ")
        let rearText = !p92.isEmpty ? "92# \(p92)" : (!p95.isEmpty ? "95# \(p95)" : "油价灯语")

        studio.workName = String((title.isEmpty ? "今日油价" : title).prefix(20))
        studio.workKind = frontParts.count >= 3 ? .dynamicVideo : .staticImage
        studio.frontConfig.mode = .text
        studio.frontConfig.text = frontText
        studio.frontConfig.colorPresetId = "amber"
        studio.frontConfig.motion = frontParts.count >= 3 ? .scrollLeft : .still
        studio.frontConfig.brightness = LightStudioQuickLimits.defaultBrightness
        studio.frontConfig.blackThreshold = LightStudioQuickLimits.defaultBlackThreshold
        studio.rearConfig.mode = .text
        studio.rearConfig.text = rearText
        studio.rearConfig.colorPresetId = "amber"
        studio.rearConfig.rearLayout = .sameBothSides
        studio.rearConfig.motion = .still
        studio.rearConfig.brightness = LightStudioQuickLimits.defaultBrightness
        studio.rearConfig.blackThreshold = LightStudioQuickLimits.defaultBlackThreshold
        studio.readyPackage = nil
        studio.exportIsError = false
        studio.exportStatus = "已套用油价灯语，可直接生成灯语包或微调颜色与亮度。"
    }

    private func templateColor(at index: Int) -> Color {
        let colors: [Color] = [
            AuroraFeature.lights.color,
            AuroraFeature.remote.color,
            AuroraFeature.market.color,
            AuroraFeature.apps.color,
            AuroraFeature.vehicle.color
        ]
        return colors[index % colors.count]
    }

    // MARK: - 3. Work Metadata (Local Pack)

    private var metadataSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            AuroraSectionHeader(title: "作品属性")
                .padding(.horizontal, 4)

            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    Image(systemName: "character.cursor.ibeam")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AuroraFeature.lights.color)
                    TextField("作品名称（1~20 字）", text: $studio.workName)
                        .autocorrectionDisabled()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 11)
                .background(AuroraSurface.warmTint(scheme), in: RoundedRectangle(cornerRadius: AuroraMetrics.radiusSM, style: .continuous))

                VStack(alignment: .leading, spacing: 6) {
                    Text("作品类型")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    AuroraSegmented(
                        selection: $studio.workKind,
                        options: LightStudioWorkKind.allCases.map { ($0, $0.title) }
                    )
                }

                if studio.workKind == .dynamicVideo {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("动态时长")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        AuroraSegmented(
                            selection: $studio.duration,
                            options: LightStudioCanvasSpec.supportedDurations.map { sec in
                                (sec, "\(sec == 2.5 ? "2.5" : String(Int(sec))) 秒")
                            }
                        )
                    }
                }
            }
            .padding(16)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        }
    }

    // MARK: - 4. Front / Rear Side Editor (Local Pack)

    private var sideEditorSection: some View {
        let isRear = (studio.editingSide == 1)
        let sideBinding = isRear ? $studio.rearConfig : $studio.frontConfig

        return VStack(alignment: .leading, spacing: 10) {
            AuroraSectionHeader(
                title: "编辑前灯 / 后灯内容",
                subtitle: isRear ? "正在编辑：后灯双段灯带" : "正在编辑：前灯贯穿灯幕"
            )
            .padding(.horizontal, 4)

            VStack(alignment: .leading, spacing: 16) {
                AuroraSegmented(
                    selection: $studio.editingSide,
                    options: [
                        (0, "前灯（\(LightStudioCanvasSpec.frontWidth)×\(LightStudioCanvasSpec.frontHeight)）"),
                        (1, "后灯（\(LightStudioCanvasSpec.rearWidth)×\(LightStudioCanvasSpec.rearHeight)）")
                    ]
                )

                if isRear {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("后灯双段排布")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        AuroraSegmented(
                            selection: $studio.rearConfig.rearLayout,
                            options: LightStudioRearLayout.allCases.map { ($0, $0.title) }
                        )
                        if studio.rearConfig.rearLayout == .innerEmblem {
                            Text("靠车标模式：仅点亮贴近尾部车标的内侧 87×8 灯珠区，外侧自动保持熄灭。")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("内容来源")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    AuroraSegmented(
                        selection: sideBinding.mode,
                        options: LightStudioSideMode.allCases.map { ($0, $0.title) }
                    )
                }

                AuroraRowDivider()

                if sideBinding.wrappedValue.mode == .text {
                    textEditorControls(sideBinding)
                } else if sideBinding.wrappedValue.mode == .image {
                    imageEditorControls(sideBinding, isRear: isRear)
                } else if sideBinding.wrappedValue.mode == .video {
                    videoEditorControls(sideBinding, isRear: isRear)
                } else {
                    Text("当前侧已关闭（将导出为单侧作品，需车机支持单侧关闭模式）。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 4)
                }

                if sideBinding.wrappedValue.mode != .off {
                    AuroraRowDivider()
                    pixelToneSliders(
                        brightness: sideBinding.brightness,
                        blackThreshold: sideBinding.blackThreshold
                    )
                }

                if studio.workKind == .dynamicVideo && sideBinding.wrappedValue.mode != .off && sideBinding.wrappedValue.mode != .video {
                    AuroraRowDivider()

                    HStack {
                        Text("动态效果")
                            .font(.subheadline)
                        Spacer()
                        Picker("动态效果", selection: sideBinding.motion) {
                            ForEach(LightStudioMotion.allCases) { m in
                                Text(m.title).tag(m)
                            }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                    }

                    if sideBinding.wrappedValue.motion != .still {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("动效速度")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(String(format: "%.1fx", sideBinding.wrappedValue.motionSpeed))
                                    .font(.caption.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(AuroraFeature.lights.color)
                            }
                            Slider(value: sideBinding.motionSpeed, in: 0.5...2.5, step: 0.1)
                        }
                    }
                }
            }
            .padding(16)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        }
        .fileImporter(
            isPresented: $pickingCustomFont,
            allowedContentTypes: Self.fontImportTypes,
            allowsMultipleSelection: false
        ) { result in
            handleCustomFontImport(result)
        }
    }

    @ViewBuilder
    private func pixelToneSliders(brightness: Binding<Double>, blackThreshold: Binding<Int>) -> some View {
        let blackDoubleBinding = Binding<Double>(
            get: { Double(blackThreshold.wrappedValue) },
            set: { blackThreshold.wrappedValue = Int($0.rounded()) }
        )

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("灯珠光效调校")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if abs(brightness.wrappedValue - LightStudioQuickLimits.defaultBrightness) > 0.01
                    || blackThreshold.wrappedValue != LightStudioQuickLimits.defaultBlackThreshold {
                    Button("恢复推荐值") {
                        AuroraHaptics.soft()
                        brightness.wrappedValue = LightStudioQuickLimits.defaultBrightness
                        blackThreshold.wrappedValue = LightStudioQuickLimits.defaultBlackThreshold
                    }
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AuroraColor.brand)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("灯珠亮度")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(Int((brightness.wrappedValue * 100).rounded()))%")
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(AuroraFeature.lights.color)
                }
                Slider(
                    value: brightness,
                    in: LightStudioQuickLimits.minBrightness...LightStudioQuickLimits.maxBrightness,
                    step: 0.05
                )
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("黑底净化（过滤暗噪杂点）")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(blackThreshold.wrappedValue)")
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(AuroraFeature.lights.color)
                }
                Slider(
                    value: blackDoubleBinding,
                    in: Double(LightStudioQuickLimits.minBlackThreshold)...Double(LightStudioQuickLimits.maxBlackThreshold),
                    step: 2
                )
            }
        }
    }

    @ViewBuilder
    private func textEditorControls(_ sideBinding: Binding<LightStudioSideConfig>) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "text.bubble.fill")
                .font(.subheadline)
                .foregroundStyle(AuroraFeature.lights.color)
            TextField("输入灯语文字", text: sideBinding.text)
                .autocorrectionDisabled()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background(AuroraSurface.warmTint(scheme), in: RoundedRectangle(cornerRadius: AuroraMetrics.radiusSM, style: .continuous))

        VStack(alignment: .leading, spacing: 8) {
            Text("灯珠颜色")
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(LightStudioColorPreset.all) { preset in
                        let selected = sideBinding.wrappedValue.colorPresetId == preset.id
                        Button {
                            AuroraHaptics.tap()
                            sideBinding.colorPresetId.wrappedValue = preset.id
                        } label: {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(Color(preset.uiColor))
                                    .frame(width: 14, height: 14)
                                    .overlay(Circle().stroke(Color.black.opacity(0.12), lineWidth: 0.5))
                                Text(preset.name)
                                    .font(.caption.weight(selected ? .semibold : .regular))
                                    .foregroundStyle(.primary)
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 7)
                            .background(
                                (selected ? AuroraColor.brandTint : AuroraSurface.warmTint(scheme)),
                                in: Capsule()
                            )
                            .overlay(
                                Capsule().stroke(selected ? AuroraFeature.lights.color : Color.clear, lineWidth: 1.5)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }

        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("自定义字体（.ttf / .otf ≤ 10 MB）", systemImage: "textformat")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(sideBinding.wrappedValue.customFontName ?? "系统默认粗体")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AuroraFeature.lights.color)
                    .lineLimit(1)
            }

            HStack(spacing: 8) {
                Button {
                    pickingCustomFont = true
                } label: {
                    Label("从「文件」导入字体", systemImage: "folder.badge.plus")
                }
                .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact, fullWidth: false))

                if sideBinding.wrappedValue.customFontPath != nil {
                    Button("恢复默认") {
                        sideBinding.customFontPath.wrappedValue = nil
                        sideBinding.customFontName.wrappedValue = nil
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .ghost, size: .compact, fullWidth: false))
                }
            }

            if !importedFonts.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(importedFonts) { font in
                            let active = sideBinding.wrappedValue.customFontPath == font.path
                            Button {
                                sideBinding.customFontPath.wrappedValue = font.path
                                sideBinding.customFontName.wrappedValue = font.displayName
                            } label: {
                                Text(font.displayName)
                                    .font(.caption2.weight(active ? .semibold : .regular))
                                    .foregroundStyle(active ? AuroraFeature.lights.color : Color.primary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(
                                        (active ? AuroraColor.brandTint : AuroraSurface.warmTint(scheme)),
                                        in: Capsule()
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }

        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("字号比例")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(Int((sideBinding.wrappedValue.fontScale * 100).rounded()))%")
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(AuroraFeature.lights.color)
            }
            Slider(value: sideBinding.fontScale, in: 0.6...1.3, step: 0.05)
        }
    }

    @ViewBuilder
    private func imageEditorControls(_ sideBinding: Binding<LightStudioSideConfig>, isRear: Bool) -> some View {
        if isRear {
            PhotosPicker(selection: $rearPhotoItem, matching: .images) {
                pickerButtonLabel(
                    studio.rearConfig.image == nil ? "从相册选择后灯图片 / GIF 动图" : "更换后灯图片 / GIF 动图",
                    icon: "photo.on.rectangle"
                )
            }
            .buttonStyle(AuroraPressStyle(scale: 0.98))
        } else {
            PhotosPicker(selection: $frontPhotoItem, matching: .images) {
                pickerButtonLabel(
                    studio.frontConfig.image == nil ? "从相册选择前灯图片 / GIF 动图" : "更换前灯图片 / GIF 动图",
                    icon: "photo.on.rectangle"
                )
            }
            .buttonStyle(AuroraPressStyle(scale: 0.98))
        }

        if sideBinding.wrappedValue.isAnimatedGIF {
            Label(
                "已载入 GIF 动图（\(sideBinding.wrappedValue.gifFrames.count) 帧，约 \(String(format: "%.1f", sideBinding.wrappedValue.gifTotalDuration))s），将逐帧编码为动态灯语",
                systemImage: "sparkles.tv"
            )
            .font(.caption)
            .foregroundStyle(AuroraFeature.lights.color)
        }

        fitModePicker(sideBinding.fitMode)
        mediaFramingSliders(sideBinding)
    }

    @ViewBuilder
    private func videoEditorControls(_ sideBinding: Binding<LightStudioSideConfig>, isRear: Bool) -> some View {
        if isRear {
            PhotosPicker(selection: $rearVideoItem, matching: .videos) {
                pickerButtonLabel(
                    studio.rearConfig.videoURL == nil ? "从相册选择后灯视频" : "更换后灯视频",
                    icon: "film"
                )
            }
            .buttonStyle(AuroraPressStyle(scale: 0.98))
        } else {
            PhotosPicker(selection: $frontVideoItem, matching: .videos) {
                pickerButtonLabel(
                    studio.frontConfig.videoURL == nil ? "从相册选择前灯视频" : "更换前灯视频",
                    icon: "film"
                )
            }
            .buttonStyle(AuroraPressStyle(scale: 0.98))
        }

        if isLoadingVideo {
            HStack(spacing: 8) {
                AuroraInlineSpinner()
                Text("正在导入并解析相册视频…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }

        let vidDur = sideBinding.wrappedValue.videoDuration
        if vidDur > 0.2 {
            let maxStart = max(0.0, vidDur - 0.5)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("截取起始时间")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(String(format: "%.1fs / %.1fs", sideBinding.wrappedValue.videoStartTime, vidDur))
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(AuroraFeature.lights.color)
                }
                if maxStart > 0.1 {
                    Slider(value: sideBinding.videoStartTime, in: 0...maxStart)
                }
            }
        }

        if studio.workKind == .dynamicVideo {
            VStack(alignment: .leading, spacing: 6) {
                Text("片尾不足时长处理")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                AuroraSegmented(
                    selection: sideBinding.videoEndBehavior,
                    options: LightStudioVideoEndBehavior.allCases.map { ($0, $0.title) }
                )
            }

            if vidDur > 0.2 && sideBinding.wrappedValue.videoStartTime + studio.duration > vidDur {
                let remain = max(0, vidDur - sideBinding.wrappedValue.videoStartTime)
                Text(String(format: "所选片段剩余 %.1fs < 目标时长 %.1fs，末尾将按「%@」处理（预览与导出一致）。", remain, studio.duration, sideBinding.wrappedValue.videoEndBehavior.title))
                    .font(.caption2)
                    .foregroundStyle(AuroraColor.warning)
            }
        }

        fitModePicker(sideBinding.fitMode)
        mediaFramingSliders(sideBinding)

        Text(studio.workKind == .dynamicVideo
             ? "导出时将自动按 30fps 截取所选片段并封装为车机兼容 H.264 MP4。"
             : "当前为静态灯语模式，将截取视频起始帧生成静态 PNG；如需动态播放请切换到「动态灯语」。")
            .font(.caption2)
            .foregroundStyle(.secondary)
    }

    private func fitModePicker(_ binding: Binding<LightStudioFitMode>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("画面适配")
                .font(.caption)
                .foregroundStyle(.secondary)
            AuroraSegmented(
                selection: binding,
                options: LightStudioFitMode.allCases.map { ($0, $0.title) }
            )
        }
    }

    private func pickerButtonLabel(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(AuroraFeature.lights.color)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .background(AuroraFeature.lights.color.opacity(0.13), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    @ViewBuilder
    private func mediaFramingSliders(_ sideBinding: Binding<LightStudioSideConfig>) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                Text("画面缩放")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 56, alignment: .leading)
                Slider(value: sideBinding.imageScale, in: 0.6...2.2)
            }
            HStack(spacing: 12) {
                Text("左右取景")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 56, alignment: .leading)
                Slider(value: sideBinding.panX, in: -1.0...1.0)
            }
            HStack(spacing: 12) {
                Text("上下取景")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 56, alignment: .leading)
                Slider(value: sideBinding.panY, in: -1.0...1.0)
            }
        }
    }

    // MARK: - 5. Export & Send to Car (Local Pack)

    private var exportAndSendSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            AuroraSectionHeader(
                title: "导出与发送到车机",
                subtitle: "打包 ZIP 后扫码直传或分享给车友"
            )
            .padding(.horizontal, 4)

            VStack(alignment: .leading, spacing: 12) {
                if isExporting {
                    VStack(alignment: .leading, spacing: 8) {
                        AuroraProgressBar(value: exportProgress, showPercentage: true)
                        Text(studio.exportStatus ?? "正在导出…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                } else {
                    Button {
                        generateWorkPackage()
                    } label: {
                        Label("1. 生成前后整套灯语包（edited-light.zip）", systemImage: "wand.and.stars")
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .primary))
                    .disabled(isTransferring)
                }

                if let pkg = studio.activeReadyPackage {
                    Button {
                        activeSheet = .qrScanner
                    } label: {
                        HStack(spacing: 8) {
                            if isTransferring {
                                AuroraInlineSpinner(onPrimary: true)
                            } else {
                                Image(systemName: "qrcode.viewfinder")
                            }
                            Text(isTransferring ? "正在发送到车机…" : "2. 扫码发送「\(pkg.workName)」· \(pkg.kind.title)（\(ByteCountFormatter.string(fromByteCount: Int64(pkg.zipData.count), countStyle: .file))）")
                        }
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .primary))
                    .auroraAccent(AuroraFeature.apps.color)
                    .disabled(isTransferring || isExporting)

                    if let shareURL = pkg.localShareURL {
                        ShareLink(item: shareURL, preview: SharePreview("\(pkg.workName)-edited-light.zip")) {
                            Label("保存到「文件」或分享给车友（ZIP）", systemImage: "square.and.arrow.up")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AuroraFeature.lights.color)
                                .frame(maxWidth: .infinity)
                                .frame(height: 44)
                                .background(AuroraFeature.lights.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(AuroraPressStyle(scale: 0.98))
                    }
                }

                if let status = studio.exportStatus, !isExporting {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: studio.exportIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                            .foregroundStyle(studio.exportIsError ? AuroraColor.danger : AuroraColor.success)
                            .padding(.top, 1)
                        Text(status)
                            .font(.caption)
                            .foregroundStyle(studio.exportIsError ? AuroraColor.danger : Color.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(11)
                    .background(
                        (studio.exportIsError ? AuroraColor.dangerTint : AuroraColor.successTint),
                        in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                    )
                }
            }
            .padding(16)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)

            Text("请连接车机热点后，在车机端「灯语创作」中打开「接收手机剪辑」二维码，再点击上方扫码发送；动态/静态使用权限仍由车机端校验。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
        }
    }

    // MARK: - Quick Direct Upload Mode (v2.3)

    private var quickDirectRearLayoutMapped: LightStudioRearLayout {
        switch quickRearLayout {
        case .copy: return .sameBothSides
        case .inner: return .innerEmblem
        case .mirror: return .mirrored
        case .full: return .fullStrip
        }
    }

    private var quickDirectHeroCard: some View {
        var frontCfg = LightStudioSideConfig(
            mode: quickTarget == .rear ? .off : (quickPreviewImage != nil ? .image : .text),
            text: quickWorkName.isEmpty ? "快捷直传预览" : quickWorkName,
            colorPresetId: "amber",
            motion: .still,
            rearLayout: .fullStrip,
            fitMode: quickFit,
            brightness: quickBrightness,
            blackThreshold: quickBlackThreshold
        )
        frontCfg.image = quickPreviewImage

        var rearCfg = LightStudioSideConfig(
            mode: quickTarget == .front ? .off : (quickPreviewImage != nil ? .image : .text),
            text: quickWorkName.isEmpty ? "900" : String(quickWorkName.prefix(8)),
            colorPresetId: "amber",
            motion: .still,
            rearLayout: quickDirectRearLayoutMapped,
            fitMode: quickFit,
            brightness: quickBrightness,
            blackThreshold: quickBlackThreshold
        )
        rearCfg.image = quickPreviewImage

        let frontImg = LightStudioRenderer.renderFrame(
            config: frontCfg,
            width: LightStudioCanvasSpec.frontWidth,
            height: LightStudioCanvasSpec.frontHeight,
            progress: 0,
            isRearDualStrip: false
        )
        let rearImg = LightStudioRenderer.renderFrame(
            config: rearCfg,
            width: LightStudioCanvasSpec.rearWidth,
            height: LightStudioCanvasSpec.rearHeight,
            progress: 0,
            isRearDualStrip: true
        )

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                AuroraGlyphTile(
                    .quickLight,
                    size: .s44,
                    tint: AuroraFeature.lights.color,
                    selected: quickMediaData != nil
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text("快捷直传车机转码")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.primary)
                    Text("直接上传原始图/视频与参数，由车机自动转码生成灯语草稿")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
            }

            ledStripPreviewBox(
                frontImage: frontImg,
                rearImage: rearImg,
                rearLayoutLabel: quickRearLayout.title
            )
        }
        .padding(18)
        .auroraHeroCard()
    }

    private var quickDirectMediaAndOptionsCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Group {
                AuroraSectionHeader(
                    title: "素材与直传参数",
                    subtitle: "图片 JPG/PNG/WebP ≤ 20 MB · 视频 MP4/MOV ≤ 100 MB"
                )

                // Selected media summary
                if let data = quickMediaData {
                    HStack(spacing: 10) {
                        Image(systemName: quickMediaIsVideo ? "film.fill" : "photo.fill")
                            .font(.subheadline)
                            .foregroundStyle(AuroraColor.brand)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(quickMediaFilename)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            let sizeStr = ByteCountFormatter.string(fromByteCount: Int64(data.count), countStyle: .file)
                            Text(quickMediaIsVideo
                                 ? "视频 · \(sizeStr) · \(String(format: "%.1fs", quickVideoDuration))"
                                 : "图片 · \(sizeStr)")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("清除") {
                            AuroraHaptics.soft()
                            quickMediaData = nil
                            quickPreviewImage = nil
                            quickMediaFilename = ""
                            quickVideoDuration = 0
                            quickStartSeconds = 0
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AuroraColor.danger)
                    }
                    .padding(11)
                    .background(AuroraSurface.warmTint(scheme), in: RoundedRectangle(cornerRadius: AuroraMetrics.radiusSM, style: .continuous))
                }

                if quickIsLoadingMedia {
                    HStack(spacing: 8) {
                        AuroraInlineSpinner()
                        Text("正在读取并校验素材…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                HStack(spacing: 10) {
                    PhotosPicker(selection: $quickPickedItem, matching: .any(of: [.images, .videos])) {
                        Label(quickMediaData == nil ? "相册选图 / 视频" : "更换相册素材", systemImage: "photo.on.rectangle")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(AuroraSurface.warmTint(scheme), in: Capsule())
                            .overlay(Capsule().stroke(AuroraColor.goldStroke.opacity(0.42), lineWidth: AuroraStroke.hairline))
                    }
                    .buttonStyle(AuroraPressStyle(scale: 0.97))
                    .disabled(quickIsSending)

                    Button {
                        quickPickingFile = true
                    } label: {
                        Label("文件选取", aurora: .folder)
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact, fullWidth: false))
                    .disabled(quickIsSending)
                }
            }

            AuroraRowDivider()

            Group {
                // Work Name
                HStack(spacing: 10) {
                    Image(systemName: "character.cursor.ibeam")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AuroraFeature.lights.color)
                    TextField("作品名称（1~20 字）", text: $quickWorkName)
                        .autocorrectionDisabled()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 11)
                .background(AuroraSurface.warmTint(scheme), in: RoundedRectangle(cornerRadius: AuroraMetrics.radiusSM, style: .continuous))

                VStack(alignment: .leading, spacing: 6) {
                    Text("生成类型")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    AuroraSegmented(
                        selection: $quickKind,
                        options: LightStudioQuickKind.allCases.map { ($0, $0.title) }
                    )
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("显示位置")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    AuroraSegmented(
                        selection: $quickTarget,
                        options: LightStudioQuickTarget.allCases.map { ($0, $0.title) }
                    )
                }

                fitModePicker($quickFit)

                if quickTarget != .front {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("后灯布局")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        AuroraSegmented(
                            selection: $quickRearLayout,
                            options: LightStudioQuickRearLayout.allCases.map { ($0, $0.title) }
                        )
                    }
                }

                if quickKind != .staticImage {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("动态时长")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        AuroraSegmented(
                            selection: $quickSeconds,
                            options: LightStudioCanvasSpec.supportedDurations.map { sec in
                                (sec, "\(sec == 2.5 ? "2.5" : String(Int(sec))) 秒")
                            }
                        )
                    }
                }

                if quickMediaIsVideo {
                    let maxStart = min(LightStudioQuickLimits.maxVideoStartSeconds, max(0, quickVideoDuration - 0.5))
                    if maxStart >= 0.5 {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("视频截取起点")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(String(format: "%.1fs / %.1fs", quickStartSeconds, quickVideoDuration))
                                    .font(.caption.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(AuroraFeature.lights.color)
                            }
                            Slider(value: $quickStartSeconds, in: 0...maxStart, step: 0.5)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("视频不足时长处理")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        AuroraSegmented(
                            selection: $quickTail,
                            options: LightStudioQuickTail.allCases.map { ($0, $0.title) }
                        )
                    }
                }
            }

            AuroraRowDivider()

            pixelToneSliders(
                brightness: $quickBrightness,
                blackThreshold: $quickBlackThreshold
            )
        }
        .padding(16)
        .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        .fileImporter(
            isPresented: $quickPickingFile,
            allowedContentTypes: Self.quickMediaFileTypes,
            allowsMultipleSelection: false
        ) { result in
            handleQuickFileImport(result)
        }
    }

    private var quickDirectSendCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            AuroraSectionHeader(
                title: "扫码直传到车机",
                subtitle: "在车机端打开「手机传灯语 / 快捷上传」二维码后扫码发送"
            )

            if let msg = quickStatusMessage {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: quickStatusIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                        .foregroundStyle(quickStatusIsError ? AuroraColor.danger : AuroraColor.success)
                        .padding(.top, 1)
                    Text(msg)
                        .font(.caption)
                        .foregroundStyle(quickStatusIsError ? AuroraColor.danger : Color.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(11)
                .background(
                    (quickStatusIsError ? AuroraColor.dangerTint : AuroraColor.successTint),
                    in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                )
            }

            Button {
                AuroraHaptics.firm()
                quickStatusMessage = nil
                activeSheet = .qrScanner
            } label: {
                HStack(spacing: 8) {
                    if quickIsSending {
                        AuroraInlineSpinner(onPrimary: true)
                        Text("正在直传并等待车机转码…")
                    } else {
                        Image(aurora: .scan)
                        Text("扫码直传素材与参数到车机")
                    }
                }
            }
            .buttonStyle(AuroraButtonStyle(kind: .primary))
            .disabled(quickMediaData == nil || quickIsSending || quickIsLoadingMedia)
        }
        .padding(16)
        .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
    }

    // MARK: - Actions (Local Pack)

    private func consumePendingCarEndpointIfNeeded() {
        guard let ep = store.pendingLightStudioEndpoint else { return }
        store.pendingLightStudioEndpoint = nil
        workspaceMode = .localPack
        if let pkg = studio.activeReadyPackage {
            sendPackage(pkg, to: ep)
        } else {
            studio.exportIsError = false
            studio.exportStatus = "已识别车机接收端 \(ep.host):\(ep.port)，请先点「1. 生成前后整套灯语包」后再扫码发送。"
        }
    }

    private func loadPhoto(_ item: PhotosPickerItem?, isRear: Bool) {
        guard let item else { return }
        Task {
            guard let data = try? await item.loadTransferable(type: Data.self) else { return }
            let decodedGIF = await Task.detached(priority: .userInitiated) {
                LightStudioGIFDecoder.decode(data: data)
            }.value
            let staticImg = decodedGIF?.frames.first ?? UIImage(data: data)
            guard let img = staticImg else { return }
            await MainActor.run {
                if isRear {
                    studio.rearConfig.image = img
                    studio.rearConfig.gifFrames = decodedGIF?.frames ?? []
                    studio.rearConfig.gifTotalDuration = decodedGIF?.totalDuration ?? 0
                    studio.rearConfig.imageRevision += 1
                } else {
                    studio.frontConfig.image = img
                    studio.frontConfig.gifFrames = decodedGIF?.frames ?? []
                    studio.frontConfig.gifTotalDuration = decodedGIF?.totalDuration ?? 0
                    studio.frontConfig.imageRevision += 1
                }
                if let gif = decodedGIF {
                    studio.workKind = .dynamicVideo
                    isPlayingPreview = true
                    studio.exportIsError = false
                    studio.exportStatus = "已导入 GIF 动图（\(gif.frames.count) 帧），已自动切换为动态灯语模式。"
                    store.appendLog("灯语创作导入\(isRear ? "后灯" : "前灯") GIF 动图（\(gif.frames.count) 帧）。")
                }
            }
        }
    }

    private func loadVideo(_ item: PhotosPickerItem?, isRear: Bool) {
        guard let item else { return }
        isLoadingVideo = true
        Task {
            defer { Task { @MainActor in self.isLoadingVideo = false } }
            do {
                guard let picked = try await item.loadTransferable(type: LightStudioPickedMovie.self) else {
                    return
                }
                let info = await LightStudioRenderer.inspectVideo(url: picked.url)
                await MainActor.run {
                    if isRear {
                        if let old = studio.rearConfig.videoURL, old != picked.url {
                            try? FileManager.default.removeItem(at: old)
                        }
                        studio.rearConfig.videoURL = picked.url
                        studio.rearConfig.videoDuration = info.duration
                        studio.rearConfig.videoStartTime = 0
                        studio.rearConfig.videoPreviewBlackout = false
                        studio.rearConfig.videoPreviewFrame = info.previewFrame
                        studio.rearConfig.videoRevision += 1
                    } else {
                        if let old = studio.frontConfig.videoURL, old != picked.url {
                            try? FileManager.default.removeItem(at: old)
                        }
                        studio.frontConfig.videoURL = picked.url
                        studio.frontConfig.videoDuration = info.duration
                        studio.frontConfig.videoStartTime = 0
                        studio.frontConfig.videoPreviewBlackout = false
                        studio.frontConfig.videoPreviewFrame = info.previewFrame
                        studio.frontConfig.videoRevision += 1
                    }
                    if studio.workKind == .staticImage {
                        studio.workKind = .dynamicVideo
                    }
                    studio.exportIsError = false
                    studio.exportStatus = String(format: "已导入相册视频（%.1f 秒），可拖动截取起点后生成动态灯语包。", info.duration)
                    store.appendLog("灯语创作导入\(isRear ? "后灯" : "前灯")视频成功（\(String(format: "%.1f", info.duration))s）。")
                }
            } catch {
                await MainActor.run {
                    studio.exportIsError = true
                    studio.exportStatus = "导入相册视频失败：\(error.localizedDescription)"
                    store.appendLog("灯语创作导入视频失败：\(error.localizedDescription)", isError: true)
                }
            }
        }
    }

    private func refreshVideoPreviewFrame(isRear: Bool, seconds: Double) {
        let url = isRear ? studio.rearConfig.videoURL : studio.frontConfig.videoURL
        guard let url else { return }
        videoPreviewTask?.cancel()
        videoPreviewTask = Task {
            try? await Task.sleep(nanoseconds: 80_000_000)
            guard !Task.isCancelled else { return }
            let frame = await Task.detached(priority: .userInitiated) {
                LightStudioRenderer.extractVideoFrame(url: url, at: seconds)
            }.value
            guard !Task.isCancelled else { return }
            await MainActor.run {
                if isRear {
                    if studio.rearConfig.videoURL == url {
                        studio.rearConfig.videoPreviewBlackout = false
                        studio.rearConfig.videoPreviewFrame = frame
                    }
                } else {
                    if studio.frontConfig.videoURL == url {
                        studio.frontConfig.videoPreviewBlackout = false
                        studio.frontConfig.videoPreviewFrame = frame
                    }
                }
            }
        }
    }

    private func refreshVideoPreviewFrameAtTimeline(isRear: Bool, elapsed: Double) {
        let cfg = isRear ? studio.rearConfig : studio.frontConfig
        guard let url = cfg.videoURL else { return }
        guard let sampleSec = LightStudioVideoTimeline.sampleTime(
            start: cfg.videoStartTime,
            elapsed: elapsed,
            sourceDuration: cfg.videoDuration,
            endBehavior: cfg.videoEndBehavior
        ) else {
            if isRear {
                studio.rearConfig.videoPreviewBlackout = true
            } else {
                studio.frontConfig.videoPreviewBlackout = true
            }
            return
        }
        Task.detached(priority: .utility) {
            let frame = LightStudioRenderer.extractVideoFrame(url: url, at: sampleSec)
            await MainActor.run {
                if isRear {
                    if studio.rearConfig.videoURL == url {
                        studio.rearConfig.videoPreviewBlackout = false
                        if let frame { studio.rearConfig.videoPreviewFrame = frame }
                    }
                } else {
                    if studio.frontConfig.videoURL == url {
                        studio.frontConfig.videoPreviewBlackout = false
                        if let frame { studio.frontConfig.videoPreviewFrame = frame }
                    }
                }
            }
        }
    }

    private func generateWorkPackage() {
        guard !isExporting else { return }
        isExporting = true
        exportProgress = 0
        studio.exportIsError = false
        studio.exportStatus = "正在生成前后整套作品…"
        studio.readyPackage = nil

        let name = studio.workName.trimmingCharacters(in: .whitespacesAndNewlines)
        let kind = studio.workKind
        let dur = studio.duration
        let f = studio.frontConfig
        let r = studio.rearConfig
        let signature = studio.currentDraftSignature

        Task {
            defer { isExporting = false }
            do {
                let result = try await LightStudioRenderer.exportPackage(
                    name: name,
                    kind: kind,
                    duration: dur,
                    front: f,
                    rear: r
                ) { progress, msg in
                    Task { @MainActor in
                        self.exportProgress = progress
                        self.studio.exportStatus = msg
                    }
                }
                if studio.currentDraftSignature == signature {
                    let shareDir = FileManager.default.temporaryDirectory.appendingPathComponent("LightStudioExports", isDirectory: true)
                    try? FileManager.default.createDirectory(at: shareDir, withIntermediateDirectories: true)
                    let safeName = name.replacingOccurrences(of: "/", with: "_")
                    let shareURL = shareDir.appendingPathComponent("\(safeName)-edited-light.zip")
                    try? result.zipData.write(to: shareURL, options: .atomic)

                    studio.readyPackage = ReadyLightStudioPackage(
                        zipData: result.zipData,
                        kind: kind,
                        singleSide: result.singleSide,
                        workName: name,
                        duration: dur,
                        draftSignature: signature,
                        localShareURL: FileManager.default.fileExists(atPath: shareURL.path) ? shareURL : nil
                    )
                    studio.exportIsError = false
                    studio.exportStatus = "整套作品包（\(kind.title)）已生成，连接车机热点后点击「扫码发送到车机」或保存到文件。"
                } else {
                    studio.readyPackage = nil
                    studio.exportIsError = false
                    studio.exportStatus = "导出期间编辑内容已变更，请重新生成最新灯语包。"
                }
                store.appendLog("灯语创作打包完成：「\(name)」（\(kind.title)，\(result.zipData.count) 字节）")
            } catch {
                studio.exportIsError = true
                studio.exportStatus = error.localizedDescription
                store.appendLog("灯语创作导出失败：\(error.localizedDescription)", isError: true)
            }
        }
    }

    private func handleCarReceiveQR(_ rawCode: String) {
        guard let pkg = studio.activeReadyPackage else {
            studio.exportIsError = true
            studio.exportStatus = "灯语内容已修改，请先重新生成最新灯语包后再扫码发送。"
            return
        }
        guard let endpoint = LightStudioReceiveEndpoint.parse(qrString: rawCode) else {
            studio.exportIsError = true
            studio.exportStatus = LightStudioExportError.invalidQR.localizedDescription
            store.appendLog("灯语发送扫码失败：不是有效的车机「接收手机剪辑」二维码。", isError: true)
            return
        }
        sendPackage(pkg, to: endpoint)
    }

    private func handleCustomFontImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            if (error as NSError).code != NSUserCancelledError {
                studio.exportIsError = true
                studio.exportStatus = "选择字体失败：\(error.localizedDescription)"
            }
        case .success(let urls):
            guard let url = urls.first else { return }
            let isRear = (studio.editingSide == 1)
            Task {
                do {
                    let imported = try await Task.detached(priority: .userInitiated) {
                        try LightStudioCustomFontManager.importFont(from: url)
                    }.value
                    let refreshedList = await Task.detached(priority: .utility) {
                        LightStudioCustomFontManager.listImportedFonts()
                    }.value
                    await MainActor.run {
                        importedFonts = refreshedList
                        if isRear {
                            studio.rearConfig.customFontPath = imported.path
                            studio.rearConfig.customFontName = imported.displayName
                        } else {
                            studio.frontConfig.customFontPath = imported.path
                            studio.frontConfig.customFontName = imported.displayName
                        }
                        studio.exportIsError = false
                        studio.exportStatus = "已为\(isRear ? "后灯" : "前灯")应用自定义字体「\(imported.displayName)」。"
                        store.appendLog("灯语创作导入自定义字体：\(imported.displayName)（\(isRear ? "后灯" : "前灯")）")
                    }
                } catch {
                    await MainActor.run {
                        studio.exportIsError = true
                        studio.exportStatus = error.localizedDescription
                        store.appendLog("灯语创作导入字体失败：\(error.localizedDescription)", isError: true)
                    }
                }
            }
        }
    }

    private func sendPackage(_ pkg: ReadyLightStudioPackage, to endpoint: LightStudioReceiveEndpoint) {
        isTransferring = true
        studio.exportIsError = false
        studio.exportStatus = "已识别车机接收端 \(endpoint.host):\(endpoint.port)，正在校验…"

        Task {
            defer { isTransferring = false }
            do {
                let msg = try await LightStudioTransferClient.shared.sendToCar(
                    endpoint: endpoint,
                    zipData: pkg.zipData,
                    kind: pkg.kind,
                    singleSide: pkg.singleSide
                ) { stepText in
                    Task { @MainActor in
                        self.studio.exportStatus = stepText
                    }
                }
                studio.exportIsError = false
                studio.exportStatus = msg
                store.appendLog("灯语创作发送成功：「\(pkg.workName)」（\(pkg.kind.title)）")
            } catch {
                studio.exportIsError = true
                studio.exportStatus = error.localizedDescription
                store.appendLog("灯语创作发送失败：\(error.localizedDescription)", isError: true)
            }
        }
    }

    // MARK: - Actions (Quick Direct Upload)

    private func loadQuickPickedPhotoOrVideo(_ item: PhotosPickerItem?) {
        guard let item else { return }
        quickIsLoadingMedia = true
        quickStatusMessage = nil
        Task {
            defer { Task { @MainActor in self.quickIsLoadingMedia = false } }
            if let movie = try? await item.loadTransferable(type: LightStudioPickedMovie.self) {
                defer { try? FileManager.default.removeItem(at: movie.url) }
                if let data = try? Data(contentsOf: movie.url), !data.isEmpty {
                    let info = await LightStudioRenderer.inspectVideo(url: movie.url)
                    let ext = movie.url.pathExtension.lowercased()
                    let fname = ext == "mov" ? "quick-clip.mov" : "quick-clip.mp4"
                    let mime = ext == "mov" ? "video/quicktime" : "video/mp4"
                    await MainActor.run {
                        applyQuickLoadedMedia(
                            data: data,
                            filename: fname,
                            mimeType: mime,
                            isVideo: true,
                            preview: info.previewFrame,
                            duration: info.duration
                        )
                    }
                    return
                }
            }
            if let rawData = try? await item.loadTransferable(type: Data.self), !rawData.isEmpty {
                let normalized = normalizeQuickImageData(rawData, preferredFilename: "quick-photo.jpg")
                await MainActor.run {
                    applyQuickLoadedMedia(
                        data: normalized.data,
                        filename: normalized.filename,
                        mimeType: normalized.mimeType,
                        isVideo: false,
                        preview: normalized.preview,
                        duration: 0
                    )
                }
                return
            }
            await MainActor.run {
                quickStatusIsError = true
                quickStatusMessage = "无法读取所选相册素材，请重试或改用「文件选取」。"
            }
        }
    }

    private func normalizeQuickImageData(_ rawData: Data, preferredFilename: String) -> (data: Data, filename: String, mimeType: String, preview: UIImage?) {
        let bytes = [UInt8](rawData.prefix(12))
        let isJpeg = bytes.count >= 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF
        let isPng = bytes.count >= 4 && bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47
        let isWebp = bytes.count >= 12
            && bytes[0] == 0x52 && bytes[1] == 0x49 && bytes[2] == 0x46 && bytes[3] == 0x46
            && bytes[8] == 0x57 && bytes[9] == 0x45 && bytes[10] == 0x42 && bytes[11] == 0x50
        let preview = UIImage(data: rawData)
        if isJpeg {
            let name = preferredFilename.lowercased().hasSuffix(".jpg") || preferredFilename.lowercased().hasSuffix(".jpeg")
                ? preferredFilename : "quick-photo.jpg"
            return (rawData, name, "image/jpeg", preview)
        }
        if isPng {
            let name = preferredFilename.lowercased().hasSuffix(".png") ? preferredFilename : "quick-photo.png"
            return (rawData, name, "image/png", preview)
        }
        if isWebp {
            let name = preferredFilename.lowercased().hasSuffix(".webp") ? preferredFilename : "quick-photo.webp"
            return (rawData, name, "image/webp", preview)
        }
        // Transcode iPhone HEIC / HEIF / other still images to standard JPEG for head-unit compatibility.
        if let ui = preview, let jpeg = ui.jpegData(compressionQuality: 0.92) {
            return (jpeg, "quick-photo.jpg", "image/jpeg", ui)
        }
        return (rawData, "quick-photo.jpg", "image/jpeg", preview)
    }

    private func handleQuickFileImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            if (error as NSError).code != NSUserCancelledError {
                quickStatusIsError = true
                quickStatusMessage = "读取文件失败：\(error.localizedDescription)"
            }
        case .success(let urls):
            guard let url = urls.first else { return }
            quickIsLoadingMedia = true
            quickStatusMessage = nil
            Task {
                defer { Task { @MainActor in self.quickIsLoadingMedia = false } }
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                guard let data = try? Data(contentsOf: url), !data.isEmpty else {
                    await MainActor.run {
                        quickStatusIsError = true
                        quickStatusMessage = "无法读取所选文件，请确认文件完整。"
                    }
                    return
                }
                let ext = url.pathExtension.lowercased()
                let isVideo = ext == "mp4" || ext == "mov"
                if isVideo {
                    let mime = ext == "mov" ? "video/quicktime" : "video/mp4"
                    let tmp = FileManager.default.temporaryDirectory
                        .appendingPathComponent("quick-vid-\(UUID().uuidString).\(ext)")
                    defer { try? FileManager.default.removeItem(at: tmp) }
                    try? data.write(to: tmp, options: .atomic)
                    let info = await LightStudioRenderer.inspectVideo(url: tmp)
                    await MainActor.run {
                        applyQuickLoadedMedia(
                            data: data,
                            filename: url.lastPathComponent,
                            mimeType: mime,
                            isVideo: true,
                            preview: info.previewFrame,
                            duration: info.duration
                        )
                    }
                } else {
                    let normalized = normalizeQuickImageData(data, preferredFilename: url.lastPathComponent)
                    await MainActor.run {
                        applyQuickLoadedMedia(
                            data: normalized.data,
                            filename: normalized.filename,
                            mimeType: normalized.mimeType,
                            isVideo: false,
                            preview: normalized.preview,
                            duration: 0
                        )
                    }
                }
            }
        }
    }

    @MainActor
    private func applyQuickLoadedMedia(
        data: Data,
        filename: String,
        mimeType: String,
        isVideo: Bool,
        preview: UIImage?,
        duration: Double
    ) {
        let limit = isVideo ? LightStudioQuickLimits.maxVideoBytes : LightStudioQuickLimits.maxImageBytes
        if data.count > limit {
            quickStatusIsError = true
            quickStatusMessage = isVideo
                ? "视频文件超过 100 MB 上限，请先裁剪或压缩后再传。"
                : "图片文件超过 20 MB 上限，请换用更小的 JPG/PNG/WebP 图片。"
            return
        }
        quickMediaData = data
        quickMediaFilename = filename
        quickMediaMimeType = mimeType
        quickMediaIsVideo = isVideo
        quickPreviewImage = preview
        quickVideoDuration = duration
        quickStartSeconds = 0
        if isVideo && quickKind == .staticImage {
            quickKind = .dynamicVideo
        }
        quickStatusIsError = false
        let sizeStr = ByteCountFormatter.string(fromByteCount: Int64(data.count), countStyle: .file)
        quickStatusMessage = "已就绪：\(filename)（\(sizeStr)），确认下方参数后扫码直传车机。"
    }

    private func handleQuickDirectQR(_ rawCode: String) {
        guard let data = quickMediaData else {
            quickStatusIsError = true
            quickStatusMessage = "请先选择图片或视频素材。"
            return
        }
        guard let endpoint = LightStudioQuickEndpoint.parse(qrString: rawCode) else {
            quickStatusIsError = true
            quickStatusMessage = "未识别到有效的车机快捷传灯语二维码（需包含私有局域网地址与 token）。"
            return
        }
        let options = LightStudioQuickOptions(
            version: 1,
            name: quickWorkName,
            kind: quickKind,
            target: quickTarget,
            fit: quickFit,
            rear: quickRearLayout,
            seconds: quickSeconds,
            brightness: quickBrightness,
            start: quickMediaIsVideo ? quickStartSeconds : 0.0,
            tail: quickTail,
            black: quickBlackThreshold
        )
        if let err = options.validate(isVideo: quickMediaIsVideo, byteCount: data.count) {
            quickStatusIsError = true
            quickStatusMessage = err
            return
        }

        quickIsSending = true
        quickStatusIsError = false
        quickStatusMessage = "正在直传到 \(endpoint.host):\(endpoint.port)…"

        let fname = quickMediaFilename.isEmpty ? (quickMediaIsVideo ? "clip.mp4" : "photo.jpg") : quickMediaFilename
        let mime = quickMediaMimeType
        Task {
            defer { Task { @MainActor in self.quickIsSending = false } }
            do {
                let msg = try await LightStudioTransferClient.shared.sendQuickDirectToCar(
                    endpoint: endpoint,
                    mediaData: data,
                    filename: fname,
                    mimeType: mime,
                    options: options
                ) { step in
                    Task { @MainActor in
                        self.quickStatusMessage = step
                    }
                }
                await MainActor.run {
                    self.quickStatusIsError = false
                    self.quickStatusMessage = msg
                    AuroraHaptics.success()
                    store.appendLog("灯语快捷直传成功：「\(options.name)」→ \(endpoint.host):\(endpoint.port)")
                }
            } catch {
                await MainActor.run {
                    self.quickStatusIsError = true
                    self.quickStatusMessage = error.localizedDescription
                    AuroraHaptics.error()
                    store.appendLog("灯语快捷直传失败：\(error.localizedDescription)", isError: true)
                }
            }
        }
    }
}

/// Renders a dark physical LED diode matrix grille mask over the pixel preview so individual LED beads stand out realistically.
private struct LEDMatrixMaskOverlay: View {
    let pitch: CGFloat

    var body: some View {
        Canvas { context, size in
            let step = max(3.0, pitch)
            var path = Path()
            var x: CGFloat = 0
            while x <= size.width {
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: size.height))
                x += step
            }
            var y: CGFloat = 0
            while y <= size.height {
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: size.width, y: y))
                y += step
            }
            context.stroke(path, with: .color(.black.opacity(0.55)), lineWidth: 1.0)
        }
        .allowsHitTesting(false)
    }
}
