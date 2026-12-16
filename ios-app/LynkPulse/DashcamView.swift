import AVKit
import SwiftUI
import UIKit

struct DashcamView: View {
    @ObservedObject var store: AppSessionStore
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.colorScheme) private var scheme

    @State private var activeSheet: DashcamActiveSheet?
    @State private var manualAddress = ""
    @State private var selectedSourceFilter = "全部"
    @State private var searchText = ""
    @State private var timePreset: DashcamTimeFilterPreset = .all
    @State private var customStartDate: Date = Calendar.current.startOfDay(for: Date())
    @State private var customEndDate: Date = Date()
    @State private var isSelectionMode = false
    @State private var selectedVideoIds: Set<String> = []

    private enum DashcamActiveSheet: Identifiable {
        case scanner
        case manualAddress
        case player(DashcamVideoItem)

        var id: String {
            switch self {
            case .scanner: return "scanner"
            case .manualAddress: return "manualAddress"
            case .player(let video): return "player:\(video.id)"
            }
        }
    }

    private var hasActiveFilters: Bool {
        timePreset != .all || selectedSourceFilter != "全部" || !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var availableSources: [String] {
        var sources = ["全部"]
        for item in store.dashcamVideos {
            let label = item.localizedSource
            if !sources.contains(label) {
                sources.append(label)
            }
        }
        return sources
    }

    private var timeFilterResult: DashcamTimeFilter.Result {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let preFiltered = store.dashcamVideos.filter { item in
            let srcMatch = (selectedSourceFilter == "全部") || (item.localizedSource == selectedSourceFilter)
            let qMatch = q.isEmpty
                || item.name.localizedCaseInsensitiveContains(q)
                || item.localizedSource.localizedCaseInsensitiveContains(q)
                || item.cameraChannel.localizedCaseInsensitiveContains(q)
            return srcMatch && qMatch
        }
        let bounds = DashcamTimeFilter.dateBounds(
            for: timePreset,
            now: Date(),
            calendar: .current,
            customStart: customStartDate,
            customEnd: customEndDate
        )
        return DashcamTimeFilter.filter(preFiltered, startDate: bounds.start, endDate: bounds.end)
    }

    private var filteredVideos: [DashcamVideoItem] {
        timeFilterResult.items
    }

    private struct VideoDateGroup: Identifiable {
        let id: String
        let title: String
        let videos: [DashcamVideoItem]
    }

    private static let dayHeaderFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "yyyy年MM月dd日"
        return df
    }()

    private var groupedVideos: [VideoDateGroup] {
        var order: [String] = []
        var map: [String: [DashcamVideoItem]] = [:]
        for video in filteredVideos {
            let key: String
            if let date = video.modifiedDate {
                if Calendar.current.isDateInToday(date) {
                    key = "今天"
                } else if Calendar.current.isDateInYesterday(date) {
                    key = "昨天"
                } else {
                    key = Self.dayHeaderFormatter.string(from: date)
                }
            } else {
                key = "未标注日期"
            }
            if map[key] == nil {
                order.append(key)
            }
            map[key, default: []].append(video)
        }
        return order.map { key in
            VideoDateGroup(id: key, title: key, videos: map[key] ?? [])
        }
    }

    private var selectedVideos: [DashcamVideoItem] {
        filteredVideos.filter { selectedVideoIds.contains($0.id) }
    }

    private var selectedTotalBytes: Int64 {
        selectedVideos.reduce(0) { $0 + max(0, $1.size) }
    }

    private var savedCount: Int {
        store.dashcamVideos.filter { store.isDashcamVideoSaved($0) }.count
    }

    private var gridColumns: [GridItem] {
        if horizontalSizeClass == .regular {
            return [GridItem(.adaptive(minimum: 220, maximum: 300), spacing: 12)]
        }
        return [
            GridItem(.flexible(), spacing: 12),
            GridItem(.flexible(), spacing: 12)
        ]
    }

    var body: some View {
        ScrollView {
            VStack(spacing: AuroraMetrics.pageSpacing) {
                connectionHeroCard

                if let downloadingId = store.dashcamDownloadingId {
                    activeDownloadCard(downloadingId: downloadingId)
                }

                if store.dashcamEndpoint != nil {
                    gallerySection
                }

                Text("录像通过车机热点直接传输到手机，不经过云端后台或互联网。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4)
            }
            .auroraPageContainer(
                topPadding: 10,
                bottomPadding: (isSelectionMode && !selectedVideos.isEmpty) ? 96 : 28
            )
        }
        .background(AuroraBackdrop())
        .auroraAccent(AuroraColor.brand)
        .searchable(text: $searchText, prompt: "搜索录像文件名、分类或视角")
        .refreshable {
            if store.dashcamEndpoint != nil {
                store.refreshDashcamVideos()
            }
        }
        .toolbar {
            if store.dashcamEndpoint != nil && (isSelectionMode || !filteredVideos.isEmpty) {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(isSelectionMode ? "完成" : "选择") {
                        AuroraHaptics.tap()
                        withAnimation(AuroraMotion.gentle) {
                            isSelectionMode.toggle()
                            if !isSelectionMode {
                                selectedVideoIds.removeAll()
                            }
                        }
                    }
                    .fontWeight(isSelectionMode ? .semibold : .regular)
                    .disabled(store.dashcamDownloadingId != nil)
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if isSelectionMode && !selectedVideos.isEmpty {
                batchActionBar
            }
        }
        .onChange(of: store.dashcamVideos) { _ in
            if !availableSources.contains(selectedSourceFilter) {
                selectedSourceFilter = "全部"
            }
            pruneHiddenSelections()
        }
        .onChange(of: timePreset) { _ in
            pruneHiddenSelections()
        }
        .onChange(of: selectedSourceFilter) { _ in
            pruneHiddenSelections()
        }
        .onChange(of: searchText) { _ in
            pruneHiddenSelections()
        }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .scanner:
                QRScannerSheet { code in
                    store.handleDashcamQRCode(code)
                }
            case .manualAddress:
                AuroraSheetContainer(title: "手动输入地址", onDismiss: { activeSheet = nil }) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: AuroraMetrics.pageSpacing) {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("车机记录仪局域网地址")
                                    .font(AuroraType.sectionTitle)
                                    .foregroundStyle(.primary)

                                TextField("例如 192.168.43.1:18080", text: $manualAddress)
                                    .keyboardType(.URL)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .auroraField()

                                Text("仅支持私有局域网/车机热点 IPv4 地址（10.x / 172.16-31.x / 192.168.x）。")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(AuroraMetrics.cardPadding)
                            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)

                            Button {
                                AuroraHaptics.tap()
                                store.connectDashcamManual(manualAddress)
                                activeSheet = nil
                            } label: {
                                Text("连接记录仪")
                            }
                            .buttonStyle(AuroraButtonStyle(kind: .primary))
                        }
                        .auroraPageContainer(topPadding: 14, bottomPadding: 28)
                    }
                    .background(AuroraBackdrop())
                    .auroraAccent(AuroraFeature.dashcam.color)
                }
            case .player(let video):
                if let ep = store.dashcamEndpoint {
                    DashcamPlayerSheet(
                        endpoint: ep,
                        video: video,
                        isSaved: store.isDashcamVideoSaved(video),
                        onSave: {
                            activeSheet = nil
                            store.downloadDashcamVideo(video)
                        }
                    )
                }
            }
        }
    }

    // MARK: - Bright Hero Card

    private var connectionHeroCard: some View {
        let isConnected = store.dashcamEndpoint != nil

        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 12) {
                AuroraGlyphTile(
                    .dashcam,
                    size: .s44,
                    tint: AuroraFeature.dashcam.color,
                    selected: isConnected
                )

                VStack(alignment: .leading, spacing: 3) {
                    Text(isConnected ? "记录仪画廊已就绪" : "行车记录仪热点直连")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    if let ep = store.dashcamEndpoint {
                        Text("\(ep.host):\(ep.port) · 局域网高速直连")
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    } else {
                        Text("连接车机热点后，扫码直连免流量读取行车录像")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer(minLength: 4)

                if isConnected {
                    AuroraStatusPill(text: "断点续传", tint: AuroraColor.success, pulsing: true)
                }
            }

            if isConnected && !store.dashcamVideos.isEmpty {
                HStack(spacing: 10) {
                    AuroraMetricChip(
                        icon: "film.stack",
                        label: "录像片段",
                        value: "\(store.dashcamVideos.count) 段",
                        tint: AuroraFeature.dashcam.color
                    )
                    AuroraMetricChip(
                        icon: "checkmark.circle.fill",
                        label: "已存相册",
                        value: "\(savedCount) 段",
                        tint: AuroraColor.success
                    )
                    AuroraMetricChip(
                        icon: "camera.metering.matrix",
                        label: "录像分类",
                        value: "\(max(1, availableSources.count - 1)) 类",
                        tint: AuroraFeature.install.color
                    )
                }
            }

            if let status = store.dashcamStatus {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: store.dashcamError == nil ? "info.circle.fill" : "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(store.dashcamError == nil ? AuroraFeature.dashcam.color : AuroraColor.warning)
                        .padding(.top, 1)
                    Text(status)
                        .font(.caption)
                        .foregroundStyle(store.dashcamError == nil ? Color.secondary : AuroraColor.warning)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(10)
                .background(
                    (store.dashcamError == nil ? AuroraSurface.warmTint(scheme) : AuroraColor.warningTint),
                    in: RoundedRectangle(cornerRadius: AuroraMetrics.radiusSM, style: .continuous)
                )
            }

            HStack(spacing: 10) {
                Button {
                    activeSheet = .scanner
                } label: {
                    Label("扫码连接", systemImage: "qrcode.viewfinder")
                }
                .buttonStyle(AuroraButtonStyle(kind: .primary))

                Button {
                    manualAddress = store.dashcamEndpoint.map { "\($0.host):\($0.port)" } ?? ""
                    activeSheet = .manualAddress
                } label: {
                    Label("手动地址", systemImage: "keyboard")
                }
                .buttonStyle(AuroraButtonStyle(kind: .secondary, fullWidth: false))

                if isConnected {
                    Button {
                        store.refreshDashcamVideos()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .secondary, fullWidth: false))
                    .disabled(store.isLoadingDashcam)
                    .accessibilityLabel("刷新画廊")
                }
            }
        }
        .padding(18)
        .auroraHeroCard()
    }

    // MARK: - Active Download Card

    private func activeDownloadCard(downloadingId: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(
                    store.dashcamBatchTotal > 1
                        ? "批量保存到相册（\(store.dashcamBatchCompleted)/\(store.dashcamBatchTotal)）"
                        : "正在下载到系统相册",
                    systemImage: "arrow.down.circle.fill"
                )
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AuroraFeature.dashcam.color)

                Spacer()

                Text("\(Int(store.dashcamDownloadProgress * 100))%")
                    .font(.caption.monospacedDigit().weight(.bold))
                    .foregroundStyle(AuroraFeature.dashcam.color)
            }

            AuroraProgressBar(value: store.dashcamDownloadProgress)

            HStack {
                Text(store.dashcamDownloadStatus ?? "正在传输 \(downloadingId)…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                Spacer()
                Button("暂停", role: .destructive) {
                    store.cancelDashcamDownload()
                }
                .buttonStyle(AuroraButtonStyle(kind: .danger, size: .compact, fullWidth: false))
            }
        }
        .padding(16)
        .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
    }

    // MARK: - Grouped Gallery Section

    private var timeRangeFilterCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(aurora: .calendar)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AuroraFeature.dashcam.color)
                Text("按时间区间筛选")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if hasActiveFilters {
                    Button("清空筛选") {
                        AuroraHaptics.soft()
                        withAnimation(AuroraMotion.snappy) {
                            timePreset = .all
                            selectedSourceFilter = "全部"
                            searchText = ""
                        }
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AuroraColor.brand)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(DashcamTimeFilterPreset.allCases) { preset in
                        let selected = timePreset == preset
                        Button {
                            AuroraHaptics.tap()
                            withAnimation(AuroraMotion.snappy) {
                                timePreset = preset
                            }
                        } label: {
                            Text(preset.title)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(selected ? (scheme == .dark ? AuroraPalette.onGoldDarkText : Color.white) : Color.primary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(
                                    selected ? AuroraFeature.dashcam.color : AuroraSurface.warmTint(scheme),
                                    in: Capsule()
                                )
                                .overlay(
                                    Capsule().stroke(selected ? Color.clear : AuroraColor.cardStroke, lineWidth: 0.5)
                                )
                        }
                        .buttonStyle(AuroraPressStyle(scale: 0.96))
                    }
                }
            }

            if timePreset == .custom {
                VStack(spacing: 8) {
                    dashcamDatePickerRow(title: "开始时间", selection: $customStartDate)
                    AuroraRowDivider()
                    dashcamDatePickerRow(title: "结束时间", selection: $customEndDate)
                }
                .padding(.top, 2)
            }

            if timeFilterResult.isInvalidRange {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(AuroraColor.danger)
                    Text("开始时间不能晚于结束时间")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AuroraColor.danger)
                    Spacer(minLength: 0)
                }
                .padding(9)
                .background(AuroraColor.dangerTint, in: RoundedRectangle(cornerRadius: AuroraMetrics.radiusSM, style: .continuous))
            }
        }
        .padding(14)
        .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
    }

    private var gallerySection: some View {
        VStack(alignment: .leading, spacing: 16) {
            if !store.dashcamVideos.isEmpty {
                timeRangeFilterCard
            }

            if availableSources.count > 1 || isSelectionMode {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(availableSources, id: \.self) { src in
                            let selected = selectedSourceFilter == src
                            Button {
                                AuroraHaptics.tap()
                                selectedSourceFilter = src
                            } label: {
                                Text(src)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(selected ? (scheme == .dark ? AuroraPalette.onGoldDarkText : Color.white) : Color.primary)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(
                                        selected ? AuroraFeature.dashcam.color : AuroraSurface.card(scheme),
                                        in: Capsule()
                                    )
                                    .overlay(
                                        Capsule().stroke(selected ? Color.clear : AuroraColor.cardStroke, lineWidth: 0.5)
                                    )
                            }
                            .buttonStyle(AuroraPressStyle(scale: 0.96))
                        }

                        if isSelectionMode {
                            Button {
                                let unsaved = filteredVideos.filter { !store.isDashcamVideoSaved($0) }.map(\.id)
                                selectedVideoIds = Set(unsaved.isEmpty ? filteredVideos.map(\.id) : unsaved)
                            } label: {
                                Text("全选未保存")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(AuroraFeature.install.color)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(AuroraFeature.install.color.opacity(0.12), in: Capsule())
                            }
                            .buttonStyle(.plain)

                            if !selectedVideos.isEmpty {
                                Button("清空已选") {
                                    selectedVideoIds.removeAll()
                                }
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.horizontal, 2)
                }
            }

            if store.isLoadingDashcam {
                AuroraSkeletonCard(message: "正在从车机读取录像画廊…", rows: 3)
            } else if timeFilterResult.isInvalidRange {
                AuroraEmptyState(
                    icon: "calendar.badge.exclamationmark",
                    title: "开始时间不能晚于结束时间",
                    message: "请调整上方自定义起止时间，或点击「清空筛选」恢复全部录像。",
                    compact: true
                )
                .auroraCard()
            } else if filteredVideos.isEmpty {
                AuroraEmptyState(
                    icon: "film.stack",
                    title: hasActiveFilters ? "筛选条件下暂无匹配录像" : "当前分类暂无录像文件",
                    message: hasActiveFilters ? "可放宽时间区间或点击「清空筛选」查看全部片段。" : "请确认车机端已打开记录仪传输页，下拉或点击上方按钮刷新。",
                    compact: true
                )
                .auroraCard()
            } else {
                ForEach(groupedVideos) { group in
                    VStack(alignment: .leading, spacing: 10) {
                        AuroraSectionHeader(
                            title: group.title,
                            trailing: "\(group.videos.count) 段"
                        )
                        .padding(.horizontal, 4)

                        LazyVGrid(columns: gridColumns, spacing: 12) {
                            ForEach(group.videos) { video in
                                DashcamGalleryCard(
                                    video: video,
                                    isSaved: store.isDashcamVideoSaved(video),
                                    partialBytes: store.dashcamPartialBytes(for: video),
                                    isDownloading: store.dashcamDownloadingId == video.id,
                                    anyDownloading: store.dashcamDownloadingId != nil,
                                    isSelectionMode: isSelectionMode,
                                    isSelected: selectedVideoIds.contains(video.id),
                                    onTapCard: {
                                        if isSelectionMode {
                                            toggleSelection(video.id)
                                        } else {
                                            activeSheet = .player(video)
                                        }
                                    },
                                    onDownload: {
                                        store.downloadDashcamVideo(video)
                                    }
                                )
                            }
                        }
                    }
                }
            }
        }
    }

    private var batchActionBar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("已选 \(selectedVideos.count) 段录像")
                    .font(.subheadline.weight(.bold))
                Text("合计 \(ByteCountFormatter.string(fromByteCount: selectedTotalBytes, countStyle: .file)) · 自动断点续传")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                let batch = selectedVideos
                isSelectionMode = false
                selectedVideoIds.removeAll()
                store.downloadDashcamBatch(batch)
            } label: {
                Label("批量存相册", systemImage: "square.and.arrow.down.on.square.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(scheme == .dark ? AuroraPalette.onGoldDarkText : Color.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(AuroraFeature.dashcam.color, in: Capsule())
            }
            .buttonStyle(AuroraPressStyle())
            .disabled(store.dashcamDownloadingId != nil)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(AuroraColor.cardStroke, lineWidth: 0.5)
        )
        .shadow(color: Color.black.opacity(0.08), radius: 12, x: 0, y: 4)
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
    }

    private func dashcamDatePickerRow(title: String, selection: Binding<Date>) -> some View {
        ViewThatFits(in: .horizontal) {
            DatePicker(title, selection: selection, displayedComponents: [.date, .hourAndMinute])
                .font(.caption.weight(.medium))
                .tint(AuroraColor.brand)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                DatePicker(title, selection: selection, displayedComponents: [.date, .hourAndMinute])
                    .labelsHidden()
                    .tint(AuroraColor.brand)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func pruneHiddenSelections() {
        let visibleIds = Set(filteredVideos.map(\.id))
        selectedVideoIds = selectedVideoIds.intersection(visibleIds)
    }

    private func toggleSelection(_ id: String) {
        if selectedVideoIds.contains(id) {
            selectedVideoIds.remove(id)
        } else {
            selectedVideoIds.insert(id)
        }
    }
}

// MARK: - Photos-style Video Card

private struct DashcamGalleryCard: View {
    @Environment(\.colorScheme) private var scheme
    let video: DashcamVideoItem
    let isSaved: Bool
    let partialBytes: Int64
    let isDownloading: Bool
    let anyDownloading: Bool
    let isSelectionMode: Bool
    let isSelected: Bool
    let onTapCard: () -> Void
    let onDownload: () -> Void

    private static let timeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "HH:mm:ss"
        return df
    }()

    private var channelTint: Color {
        switch video.cameraChannel {
        case "前视": return AuroraFeature.install.color
        case "后视": return AuroraFeature.apps.color
        case "左侧": return AuroraFeature.market.color
        case "右侧": return AuroraFeature.remote.color
        case "车内": return AuroraFeature.vehicle.color
        default: return AuroraFeature.dashcam.color
        }
    }

    private var resumePercent: Int? {
        guard partialBytes > 0, video.size > 0, partialBytes < video.size else { return nil }
        return max(1, min(99, Int((Double(partialBytes) / Double(video.size)) * 100)))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button(action: onTapCard) {
                ZStack(alignment: .topLeading) {
                    AuroraPalette.heroGradient
                    .overlay(
                        LinearGradient(
                            colors: [channelTint.opacity(0.28), Color.clear],
                            startPoint: .topTrailing,
                            endPoint: .bottomLeading
                        )
                    )
                    .frame(height: 90)
                    .overlay {
                        if isSelectionMode {
                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .font(.title.weight(.semibold))
                                .foregroundStyle(isSelected ? AuroraFeature.dashcam.color : Color.white.opacity(0.85))
                                .background(
                                    Circle()
                                        .fill(isSelected ? Color.white : Color.black.opacity(0.25))
                                        .frame(width: 26, height: 26)
                                )
                        } else {
                            Image(systemName: "play.fill")
                                .font(.callout.weight(.bold))
                                .foregroundStyle(.white)
                                .frame(width: 38, height: 38)
                                .background(.ultraThinMaterial, in: Circle())
                                .environment(\.colorScheme, .dark)
                        }
                    }

                    HStack {
                        Text(video.cameraChannel == "全部视角" ? video.localizedSource : video.cameraChannel)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(scheme == .dark ? AuroraPalette.onGoldDarkText : Color.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(channelTint, in: Capsule())

                        Spacer()

                        if isSaved {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(AuroraPalette.emerald)
                                .padding(4)
                                .background(Color.black.opacity(0.45), in: Circle())
                        }
                    }
                    .padding(8)

                    VStack {
                        Spacer()
                        HStack {
                            Text(ByteCountFormatter.string(fromByteCount: video.size, countStyle: .file))
                                .font(.caption2.monospacedDigit().weight(.medium))
                                .foregroundStyle(.white.opacity(0.92))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Color.black.opacity(0.48), in: Capsule())
                            Spacer()
                            if let pct = resumePercent {
                                Text("已传 \(pct)%")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(scheme == .dark ? AuroraPalette.onGoldDarkText : Color.white)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(AuroraColor.warning, in: Capsule())
                            }
                        }
                        .padding(8)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 3) {
                Text(video.name)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.middle)

                HStack(spacing: 4) {
                    Text(video.localizedSource)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    if let date = video.modifiedDate {
                        Text("· \(Self.timeFormatter.string(from: date))")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if !isSelectionMode {
                let buttonTint: Color = resumePercent != nil
                    ? AuroraColor.warning
                    : (isSaved ? Color.secondary : AuroraFeature.dashcam.color)

                Button(action: onDownload) {
                    HStack(spacing: 5) {
                        if isDownloading {
                            AuroraInlineSpinner()
                            Text("传输中…")
                        } else if resumePercent != nil {
                            Image(systemName: "arrow.clockwise.circle.fill")
                            Text("继续下载")
                        } else {
                            Image(systemName: isSaved ? "arrow.down.circle" : "square.and.arrow.down")
                            Text(isSaved ? "再存一份" : "存相册")
                        }
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(isDownloading || anyDownloading ? Color.secondary : buttonTint)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(
                        (isDownloading || anyDownloading ? AuroraColor.softSecondaryPill : buttonTint.opacity(0.12)),
                        in: RoundedRectangle(cornerRadius: AuroraMetrics.radiusSM, style: .continuous)
                    )
                }
                .buttonStyle(AuroraPressStyle(scale: 0.97))
                .disabled(anyDownloading)
            }
        }
        .padding(10)
        .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        .overlay(
            RoundedRectangle(cornerRadius: AuroraMetrics.radiusLG, style: .continuous)
                .stroke(isSelected ? AuroraFeature.dashcam.color : Color.clear, lineWidth: 2)
        )
    }
}

private struct DashcamPlayerSheet: View {
    let endpoint: DashcamLanEndpoint
    let video: DashcamVideoItem
    let isSaved: Bool
    let onSave: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var player: AVPlayer?
    @State private var streamError: String?
    @State private var statusObservation: NSKeyValueObservation?

    var body: some View {
        AuroraSheetContainer(title: "录像预览", onDismiss: { dismiss() }) {
            VStack(spacing: 0) {
                if let streamError {
                    AuroraEmptyState(
                        icon: "exclamationmark.triangle.fill",
                        title: "无法在线播放该车机录像",
                        message: streamError
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(AuroraBackdrop())
                } else if let player {
                    VideoPlayer(player: player)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.black)
                } else {
                    VStack(spacing: 12) {
                        AuroraInlineSpinner()
                        Text("正在缓冲车机视频流…")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(AuroraBackdrop())
                }

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(video.name)
                            .font(.footnote.weight(.semibold))
                            .lineLimit(1)
                        Text("\(video.localizedSource) · \(ByteCountFormatter.string(fromByteCount: video.size, countStyle: .file))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        onSave()
                    } label: {
                        Label(isSaved ? "再存一份" : "存到相册", systemImage: "square.and.arrow.down")
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .primary, size: .compact, fullWidth: false))
                }
                .padding(16)
                .background(.regularMaterial)
                .overlay(alignment: .top) { AuroraRowDivider() }
            }
            .auroraAccent(AuroraFeature.dashcam.color)
            .onAppear {
                if let asset = DashcamClient.shared.makePreviewAsset(endpoint: endpoint, video: video) {
                    let item = AVPlayerItem(asset: asset)
                    statusObservation = item.observe(\.status, options: [.new]) { observedItem, _ in
                        if observedItem.status == .failed {
                            let detail = observedItem.error?.localizedDescription ?? "请确认仍连接车机热点且车机记录仪传输页未关闭。"
                            Task { @MainActor in
                                self.streamError = detail
                            }
                        }
                    }
                    let avPlayer = AVPlayer(playerItem: item)
                    self.player = avPlayer
                    avPlayer.play()
                } else {
                    streamError = "无法构造车机录像播放地址。"
                }
            }
            .onDisappear {
                statusObservation?.invalidate()
                statusObservation = nil
                player?.pause()
                player = nil
            }
        }
    }
}
