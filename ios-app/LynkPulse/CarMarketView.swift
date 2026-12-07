import SwiftUI
import UIKit

final class CarMarketClient {
    static let shared = CarMarketClient()

    private let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 600
        return URLSession(configuration: config)
    }()

    func fetchCatalog() async throws -> (categories: [String], apps: [CarMarketApp]) {
        let endpoints = [
            "https://app.xuewan.uk/api/market/apps",
            "https://app.xuewan.uk/market-data.js"
        ]
        var lastError: Error?
        for rawURL in endpoints {
            guard let url = URL(string: rawURL) else { continue }
            do {
                var req = URLRequest(url: url)
                req.cachePolicy = .reloadIgnoringLocalCacheData
                let (data, resp) = try await session.data(for: req)
                let code = (resp as? HTTPURLResponse)?.statusCode ?? -1
                guard (200..<300).contains(code) else {
                    throw NSError(domain: "CarMarket", code: code, userInfo: [NSLocalizedDescriptionKey: "应用市场返回 HTTP \(code)"])
                }
                let parsed = CarMarketApp.parseCatalog(from: data)
                if !parsed.apps.isEmpty {
                    return parsed
                }
            } catch {
                lastError = error
            }
        }
        throw lastError ?? NSError(domain: "CarMarket", code: -1, userInfo: [NSLocalizedDescriptionKey: "无法读取车机应用市场目录"])
    }

    func resolvePackageDownload(packageId: Int) async throws -> (url: URL, isDirectAPK: Bool) {
        guard let url = URL(string: "https://app.xuewan.uk/api/market/packages/\(packageId)/download-url") else {
            throw NSError(domain: "CarMarket", code: -2, userInfo: [NSLocalizedDescriptionKey: "下载地址无效"])
        }
        var req = URLRequest(url: url)
        req.cachePolicy = .reloadIgnoringLocalCacheData
        let (data, resp) = try await session.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? -1
        guard (200..<300).contains(code),
              let resolved = CarMarketApp.parseDownloadURL(from: data)
        else {
            throw NSError(domain: "CarMarket", code: code, userInfo: [NSLocalizedDescriptionKey: "未获取到有效下载地址（HTTP \(code)）"])
        }
        return resolved
    }

    func downloadDirectAPK(
        from url: URL,
        suggestedName: String,
        onProgress: @escaping @Sendable (Int64, Int64) -> Void
    ) async throws -> URL {
        let delegate = CarMarketDownloadDelegate(onProgress: onProgress)
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 600
        let dlSession = URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
        defer { dlSession.finishTasksAndInvalidate() }

        let tmpURL = try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<URL, Error>) in
                let task = dlSession.downloadTask(with: url)
                if delegate.attach(continuation: continuation, task: task) {
                    task.resume()
                }
            }
        } onCancel: {
            delegate.cancel()
        }

        guard let baseCache = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else {
            try? FileManager.default.removeItem(at: tmpURL)
            throw NSError(domain: "CarMarket", code: -3, userInfo: [NSLocalizedDescriptionKey: "无法访问本机缓存目录"])
        }
        let cacheDir = baseCache.appendingPathComponent("CarMarketAPKs", isDirectory: true)
        try FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
        let safeName = suggestedName.replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: " ", with: "_")
        let dest = cacheDir.appendingPathComponent(safeName.hasSuffix(".apk") ? safeName : "\(safeName).apk")
        try? FileManager.default.removeItem(at: dest)
        try FileManager.default.moveItem(at: tmpURL, to: dest)
        return dest
    }
}

private final class CarMarketDownloadDelegate: NSObject, URLSessionDownloadDelegate {
    let onProgress: @Sendable (Int64, Int64) -> Void
    private let lock = NSLock()
    private var continuation: CheckedContinuation<URL, Error>?
    private weak var task: URLSessionDownloadTask?
    private var completed = false
    private var cancelled = false

    init(onProgress: @escaping @Sendable (Int64, Int64) -> Void) {
        self.onProgress = onProgress
    }

    func attach(continuation: CheckedContinuation<URL, Error>, task: URLSessionDownloadTask) -> Bool {
        lock.lock()
        if cancelled {
            completed = true
            lock.unlock()
            task.cancel()
            continuation.resume(throwing: CancellationError())
            return false
        }
        self.continuation = continuation
        self.task = task
        lock.unlock()
        return true
    }

    func cancel() {
        lock.lock()
        cancelled = true
        let active = task
        let cont = completed ? nil : continuation
        if cont != nil {
            completed = true
            continuation = nil
        }
        lock.unlock()
        active?.cancel()
        cont?.resume(throwing: CancellationError())
    }

    private func resumeOnce(_ result: Result<URL, Error>) {
        lock.lock()
        guard !completed else {
            lock.unlock()
            return
        }
        completed = true
        let cont = continuation
        continuation = nil
        lock.unlock()
        cont?.resume(with: result)
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        onProgress(totalBytesWritten, max(totalBytesExpectedToWrite, totalBytesWritten))
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        if let http = downloadTask.response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            resumeOnce(.failure(NSError(domain: "CarMarket", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "下载 APK 失败（HTTP \(http.statusCode)）"])))
            return
        }
        let tempCopy = FileManager.default.temporaryDirectory.appendingPathComponent("market-\(UUID().uuidString).apk")
        do {
            try? FileManager.default.removeItem(at: tempCopy)
            try FileManager.default.moveItem(at: location, to: tempCopy)
            resumeOnce(.success(tempCopy))
        } catch {
            resumeOnce(.failure(error))
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error {
            let ns = error as NSError
            if ns.domain == NSURLErrorDomain && ns.code == NSURLErrorCancelled {
                resumeOnce(.failure(CancellationError()))
            } else {
                resumeOnce(.failure(error))
            }
        }
    }
}

// MARK: - Market Theme Helpers

private enum MarketCategoryStyle {
    static func icon(for category: String) -> String {
        switch category {
        case "全部": return "square.grid.2x2.fill"
        case "音乐": return "music.note"
        case "影视": return "tv.fill"
        case "浏览器": return "safari.fill"
        case "工具": return "wrench.and.screwdriver.fill"
        case "导航": return "location.fill"
        default: return "car.fill"
        }
    }

    static func feature(for category: String) -> AuroraFeature {
        switch category {
        case "音乐": return .lights
        case "影视": return .remote
        case "浏览器": return .install
        case "工具": return .apps
        case "导航": return .vehicle
        default: return .market
        }
    }
}

// MARK: - CarMarketView (App Store Style)

struct CarMarketView: View {
    @ObservedObject var store: AppSessionStore

    @State private var categories: [String] = []
    @State private var apps: [CarMarketApp] = []
    @State private var selectedCategory = "全部"
    @State private var searchText = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var selectedApp: CarMarketApp?

    private var installedPackages: Set<String> {
        Set(store.carThirdPartyApps.filter(\.isInstalled).map(\.packageName))
    }

    private var filteredApps: [CarMarketApp] {
        apps.filter { app in
            let catMatch = (selectedCategory == "全部") || (app.category == selectedCategory)
            let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let qMatch = q.isEmpty
                || app.name.localizedCaseInsensitiveContains(q)
                || app.description.localizedCaseInsensitiveContains(q)
                || app.category.localizedCaseInsensitiveContains(q)
            return catMatch && qMatch
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                marketHeroCard

                if !categories.isEmpty {
                    categoryStrip
                }

                if let errorMessage {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(AuroraColor.danger)
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(AuroraColor.danger)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(12)
                    .background(AuroraColor.dangerTint, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                appsSection

                Text("下载直链 APK 后会自动校验 SHA-256 并载入待装区，连接车机热点即可一键推送到目标屏幕。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
            }
            .padding(.horizontal, AuroraMetrics.pagePadding)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .background(AuroraBackdrop())
        .auroraAccent(AuroraFeature.market.color)
        .navigationTitle("车机应用市场")
        .searchable(text: $searchText, prompt: "搜索车机音乐、影视或工具")
        .refreshable {
            loadMarket()
            try? await Task.sleep(nanoseconds: 600_000_000)
        }
        .onAppear {
            if apps.isEmpty {
                loadMarket()
            }
        }
        .sheet(item: $selectedApp) { app in
            NavigationStack {
                CarMarketDetailSheet(store: store, app: app)
            }
        }
    }

    // MARK: Hero

    private var marketHeroCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                AuroraIconBadge(
                    systemImage: "bag.fill",
                    colors: AuroraFeature.market.badge,
                    size: 48
                )

                VStack(alignment: .leading, spacing: 3) {
                    Text("精选车机应用")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.primary)
                    Text("适配大屏横版交互的音乐、影视与实用工具")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 4)

                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    loadMarket()
                } label: {
                    Group {
                        if isLoading {
                            ProgressView()
                                .frame(width: 34, height: 34)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AuroraFeature.market.color)
                                .frame(width: 34, height: 34)
                                .background(AuroraFeature.market.color.opacity(0.14), in: Circle())
                        }
                    }
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(AuroraPressStyle())
                .disabled(isLoading)
                .accessibilityLabel("刷新目录")
            }

            HStack(spacing: 10) {
                AuroraMetricChip(
                    icon: "square.stack.3d.up.fill",
                    label: "收录应用",
                    value: isLoading && apps.isEmpty ? "加载中…" : "\(apps.count) 款",
                    tint: AuroraFeature.market.color
                )
                AuroraMetricChip(
                    icon: "tag.fill",
                    label: "应用分类",
                    value: "\(max(1, categories.count)) 类",
                    tint: AuroraFeature.lights.color
                )
                AuroraMetricChip(
                    icon: "car.fill",
                    label: "车机连接",
                    value: store.connectedDeviceInfo == nil ? "未连接" : "已就绪",
                    tint: store.connectedDeviceInfo == nil ? AuroraColor.warning : AuroraColor.success
                )
            }
        }
        .padding(18)
        .auroraHeroCard()
    }

    // MARK: Category Strip

    private var categoryStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(["全部"] + categories, id: \.self) { cat in
                    let selected = (selectedCategory == cat)
                    let catFeature = MarketCategoryStyle.feature(for: cat)
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        withAnimation(AuroraMotion.gentle) {
                            selectedCategory = cat
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: MarketCategoryStyle.icon(for: cat))
                                .font(.caption.weight(.semibold))
                            Text(cat)
                                .font(.subheadline.weight(.semibold))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .foregroundStyle(selected ? Color.white : Color.primary)
                        .background {
                            if selected {
                                Capsule().fill(catFeature.color)
                            } else {
                                Capsule().fill(Color(.secondarySystemGroupedBackground))
                            }
                        }
                        .overlay(
                            Capsule().stroke(selected ? Color.clear : AuroraColor.cardStroke, lineWidth: 0.5)
                        )
                    }
                    .buttonStyle(AuroraPressStyle(scale: 0.96))
                }
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 2)
        }
    }

    // MARK: App List

    @ViewBuilder
    private var appsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            AuroraSectionHeader(
                title: selectedCategory == "全部" ? "推荐应用" : selectedCategory,
                subtitle: "共 \(filteredApps.count) 款"
            )
            .padding(.horizontal, 4)

            if isLoading && apps.isEmpty {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("正在同步车机应用目录…")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(20)
                .auroraCard()
            } else if filteredApps.isEmpty {
                AuroraEmptyState(
                    icon: "bag",
                    title: "暂无匹配的车机应用",
                    message: "请尝试更换分类筛选，或点击右上角刷新目录。",
                    actionTitle: "重新加载",
                    action: { loadMarket() },
                    compact: true
                )
                .auroraCard()
            } else {
                AuroraGroupedCard {
                    ForEach(Array(filteredApps.enumerated()), id: \.element.id) { pair in
                        let app = pair.element
                        let isInstalled = app.packages.contains { !($0.packageName.isEmpty) && installedPackages.contains($0.packageName) }

                        if pair.offset > 0 {
                            AuroraInsetDivider(leading: 80)
                        }

                        Button {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            selectedApp = app
                        } label: {
                            CarMarketAppRow(app: app, isInstalled: isInstalled)
                        }
                        .buttonStyle(AuroraRowPressStyle())
                    }
                }
            }
        }
    }

    private func loadMarket() {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        Task {
            defer { isLoading = false }
            do {
                let result = try await CarMarketClient.shared.fetchCatalog()
                self.categories = result.categories
                self.apps = result.apps
                store.appendLog("车机应用市场加载成功：共 \(result.apps.count) 款应用。")
            } catch {
                self.errorMessage = error.localizedDescription
                store.appendLog("车机应用市场加载失败：\(error.localizedDescription)", isError: true)
            }
        }
    }
}

private struct CarMarketAppRow: View {
    let app: CarMarketApp
    let isInstalled: Bool

    private var catFeature: AuroraFeature {
        MarketCategoryStyle.feature(for: app.category)
    }

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            MarketAppIconView(app: app, size: 54)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(app.name)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if !app.version.isEmpty {
                        Text("v\(app.version)")
                            .font(.caption2.monospacedDigit().weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }

                Text(app.description.isEmpty ? app.category : app.description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                HStack(spacing: 6) {
                    Text(app.category)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(catFeature.color)
                    Text("·")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text("\(app.packages.count) 个渠道")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 8)

            if isInstalled {
                AuroraStatusPill(text: "已安装", tint: AuroraColor.success, showDot: false)
            } else {
                Text("获取")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(catFeature.color)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                    .background(catFeature.color.opacity(0.13), in: Capsule())
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}

private struct MarketAppIconView: View {
    let app: CarMarketApp
    let size: CGFloat

    private var catFeature: AuroraFeature {
        MarketCategoryStyle.feature(for: app.category)
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)

        Group {
            if let iconURL = app.iconURL {
                AsyncImage(url: iconURL) { phase in
                    if case .success(let image) = phase {
                        image
                            .resizable()
                            .scaledToFill()
                    } else {
                        fallbackBadge
                    }
                }
            } else {
                fallbackBadge
            }
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .overlay(shape.stroke(AuroraColor.cardStroke, lineWidth: 0.5))
    }

    private var fallbackBadge: some View {
        AuroraIconBadge(
            systemImage: MarketCategoryStyle.icon(for: app.category),
            colors: catFeature.badge,
            size: size
        )
    }
}

// MARK: - Detail Sheet

private struct CarMarketDetailSheet: View {
    @ObservedObject var store: AppSessionStore
    let app: CarMarketApp
    @Environment(\.dismiss) private var dismiss

    @State private var busyPackageId: Int?
    @State private var downloadProgress: Double = 0
    @State private var downloadTask: Task<Void, Never>?
    @State private var downloadedReadyForInstall = false
    @State private var statusText: String?
    @State private var statusIsError = false

    private var catFeature: AuroraFeature {
        MarketCategoryStyle.feature(for: app.category)
    }

    private var installedPackages: Set<String> {
        Set(store.carThirdPartyApps.filter(\.isInstalled).map(\.packageName))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // App Store Header
                HStack(alignment: .center, spacing: 16) {
                    MarketAppIconView(app: app, size: 68)

                    VStack(alignment: .leading, spacing: 5) {
                        Text(app.name)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.primary)

                        HStack(spacing: 8) {
                            AuroraStatusPill(text: app.category, tint: catFeature.color, showDot: false)
                            if !app.version.isEmpty {
                                Text("v\(app.version)")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(18)
                .auroraHeroCard(tint: catFeature.color)

                // Description & Features
                VStack(alignment: .leading, spacing: 10) {
                    AuroraSectionHeader(title: "应用简介")
                        .padding(.horizontal, 4)

                    VStack(alignment: .leading, spacing: 10) {
                        Text(app.description.isEmpty ? "暂无简介" : app.description)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)

                        if !app.features.isEmpty {
                            AuroraRowDivider()
                            VStack(alignment: .leading, spacing: 6) {
                                ForEach(app.features, id: \.self) { feat in
                                    HStack(alignment: .top, spacing: 8) {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.caption)
                                            .foregroundStyle(catFeature.color)
                                            .padding(.top, 2)
                                        Text(feat)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .auroraCard()
                }

                // Package channels
                VStack(alignment: .leading, spacing: 10) {
                    AuroraSectionHeader(
                        title: "安装包渠道",
                        subtitle: "共 \(app.packages.count) 个可选包名版本"
                    )
                    .padding(.horizontal, 4)

                    AuroraGroupedCard {
                        ForEach(Array(app.packages.enumerated()), id: \.element.id) { pair in
                            let pkg = pair.element
                            if pair.offset > 0 {
                                AuroraInsetDivider(leading: 16)
                            }
                            packageRow(pkg)
                        }
                    }

                    if busyPackageId != nil && downloadProgress > 0 {
                        ProgressView(value: downloadProgress)
                            .tint(catFeature.color)
                            .padding(.horizontal, 4)
                    }

                    if let statusText {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: statusIsError ? "exclamationmark.triangle.fill" : "info.circle.fill")
                                .foregroundStyle(statusIsError ? AuroraColor.danger : catFeature.color)
                            Text(statusText)
                                .font(.caption)
                                .foregroundStyle(statusIsError ? AuroraColor.danger : Color.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(12)
                        .background(
                            (statusIsError ? AuroraColor.dangerTint : catFeature.color.opacity(0.11)),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                    }

                    if downloadedReadyForInstall && store.selectedAPKURL != nil && !store.isImportingAPK {
                        if store.connectedDeviceInfo != nil {
                            Button {
                                store.installSelectedAPK()
                                dismiss()
                            } label: {
                                Label("立即推送安装到当前车机", systemImage: "arrow.up.doc.fill")
                            }
                            .buttonStyle(AuroraButtonStyle(kind: .primary))
                            .disabled(store.isInstalling)
                        } else {
                            Text("已就绪：连接车机热点并在「车机安装」页认证 ADB 后，即可一键推送安装。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 4)
                        }
                    }

                    Text("若该渠道为网盘下载页，将自动在 Safari 打开；下载完 `.apk` 后在「文件」中点「共享 → 领驭 900」，或进入「车机安装 → 本地自选 APK」即可推送给车机。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)
                }
            }
            .padding(.horizontal, AuroraMetrics.pagePadding)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .background(AuroraBackdrop())
        .auroraAccent(catFeature.color)
        .navigationTitle(app.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("关闭") {
                    downloadTask?.cancel()
                    dismiss()
                }
            }
        }
        .onDisappear {
            downloadTask?.cancel()
        }
    }

    private func packageRow(_ pkg: CarMarketPackage) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 6) {
                Text(pkg.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)

                if pkg.isPrimary {
                    AuroraStatusPill(text: "推荐", tint: catFeature.color, showDot: false)
                }
                if !pkg.packageName.isEmpty && installedPackages.contains(pkg.packageName) {
                    AuroraStatusPill(text: "车机已装", tint: AuroraColor.success, showDot: false)
                }

                Spacer(minLength: 8)

                if busyPackageId == pkg.id {
                    Button("取消", role: .destructive) {
                        downloadTask?.cancel()
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .danger, size: .compact, fullWidth: false))
                } else {
                    Button {
                        handlePackageTap(pkg)
                    } label: {
                        Text("获取安装包")
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .primary, size: .compact, fullWidth: false))
                    .disabled(busyPackageId != nil)
                }
            }

            if !pkg.packageName.isEmpty {
                Text(pkg.packageName)
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
            }

            if pkg.apkSize > 0 || pkg.downloadCount > 0 {
                HStack(spacing: 10) {
                    if pkg.apkSize > 0 {
                        Text("大小：\(ByteCountFormatter.string(fromByteCount: pkg.apkSize, countStyle: .file))")
                    }
                    if pkg.downloadCount > 0 {
                        Text("下载：\(pkg.downloadCount) 次")
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }

            if !pkg.note.isEmpty {
                Text(pkg.note)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    private func handlePackageTap(_ pkg: CarMarketPackage) {
        downloadTask?.cancel()
        busyPackageId = pkg.id
        downloadProgress = 0
        downloadedReadyForInstall = false
        statusIsError = false
        statusText = "正在获取「\(pkg.name)」下载地址…"

        downloadTask = Task {
            defer {
                busyPackageId = nil
                downloadTask = nil
            }
            do {
                let resolved = try await CarMarketClient.shared.resolvePackageDownload(packageId: pkg.id)
                if resolved.isDirectAPK {
                    statusText = "正在下载 APK…"
                    let fileURL = try await CarMarketClient.shared.downloadDirectAPK(
                        from: resolved.url,
                        suggestedName: "\(app.name)-\(pkg.name).apk"
                    ) { written, total in
                        Task { @MainActor in
                            guard total > 0 else { return }
                            self.downloadProgress = Double(written) / Double(total)
                            self.statusText = String(
                                format: "正在下载：%.1f%%（%@ / %@）",
                                self.downloadProgress * 100,
                                ByteCountFormatter.string(fromByteCount: written, countStyle: .file),
                                ByteCountFormatter.string(fromByteCount: total, countStyle: .file)
                            )
                        }
                    }
                    defer { try? FileManager.default.removeItem(at: fileURL) }
                    statusText = "下载完成，正在校验 SHA-256 并载入待装区…"
                    let fp = try await store.importCustomAPKAsync(from: fileURL)
                    downloadProgress = 1.0
                    downloadedReadyForInstall = true
                    statusIsError = false
                    statusText = "校验通过并已载入「车机安装」：\(fp.name)（SHA \(fp.sha256.prefix(12))…）"
                    store.appendLog("应用市场已下载并校验直链 APK：\(fp.name)（\(pkg.name)）")
                } else {
                    await MainActor.run {
                        UIApplication.shared.open(resolved.url)
                    }
                    statusIsError = false
                    statusText = "已在 Safari 打开网盘下载页；下载完成后在「车机安装」导入该 APK 即可推送车机。"
                    store.appendLog("应用市场已打开渠道下载页：\(app.name)（\(pkg.name)）")
                }
            } catch is CancellationError {
                statusIsError = false
                statusText = "已取消下载。"
                downloadProgress = 0
            } catch {
                statusIsError = true
                statusText = "获取失败：\(error.localizedDescription)"
                store.appendLog("应用市场获取下载失败：\(error.localizedDescription)", isError: true)
            }
        }
    }
}
