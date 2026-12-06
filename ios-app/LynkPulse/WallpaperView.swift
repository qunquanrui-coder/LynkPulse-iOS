import SafariServices
import SwiftUI
import UIKit

/// 动态壁纸页面：云端壁纸状态查询（`wallpaper.status`）+ 车机局域网扫码上传自定义 MP4 + 壁纸组件安装入口
struct WallpaperView: View {
    @ObservedObject var store: AppSessionStore
    @ObservedObject var control: VehicleControlClient
    var onNavigate: ((AppDestination) -> Void)? = nil

    @Environment(\.colorScheme) private var scheme
    @Environment(\.openURL) private var openURL

    @State private var showScanner = false
    @State private var activeUploadURL: IdentifiableUploadURL?
    @State private var scanError: String?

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
            VStack(alignment: .leading, spacing: 20) {
                wallpaperStatusCard
                mp4UploadCard
                wallpaperPackageCard
            }
            .padding(.horizontal, AuroraMetrics.pagePadding)
            .padding(.top, 10)
            .padding(.bottom, 28)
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
                if isMatchedReady && !control.wallpaperStatus.hasData {
                    control.refreshWallpaperStatus()
                }
            }
        }
        .onChange(of: store.pendingWallpaperUploadURL) { newURL in
            if let url = newURL {
                store.pendingWallpaperUploadURL = nil
                activeUploadURL = IdentifiableUploadURL(url: url)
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

    // MARK: - 1. Cloud Wallpaper Status (`wallpaper.status`)

    private var wallpaperStatusCard: some View {
        let wp = control.wallpaperStatus
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                WarmIconTile(systemImage: "photo.on.rectangle.angled", tint: AuroraColor.brand, size: 44)
                VStack(alignment: .leading, spacing: 3) {
                    Text("车机壁纸状态")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.primary)
                    Text(wp.summaryText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 8)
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
                Text("绑定车辆后，可通过云端安全通道远程查询车机当前动态壁纸状态。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("车机端仅开放壁纸状态只读查询；更换或启用壁纸请在上传后于车机端完成。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(18)
        .auroraHeroCard(cornerRadius: AuroraMetrics.radiusXL)
    }

    // MARK: - 2. LAN QR Upload Custom MP4

    private var mp4UploadCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            AuroraSectionHeader(
                title: "上传自己的 MP4 壁纸",
                subtitle: "局域网直传 · 不经过云端服务器"
            )

            VStack(alignment: .leading, spacing: 10) {
                stepLine(number: "1", text: "手机与车机连接同一车机热点或局域网 Wi-Fi")
                stepLine(number: "2", text: "在车机 LIGHTBOX MAX 打开「动态壁纸 → 扫码上传视频」")
                stepLine(number: "3", text: "点击下方扫码直连上传页面，从相册或文件选择 MP4 直传，完成后在车机「我的」里设为壁纸")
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

    // MARK: - 3. Wallpaper Component Installer Entry

    private var wallpaperPackageCard: some View {
        AuroraGroupedCard {
            AuroraNavRow(
                systemImage: "arrow.down.square",
                colors: AuroraFeature.install.badge,
                title: "安装或更新壁纸组件",
                subtitle: "uk.xuewan.lightbox.wallpaper · 配合 LIGHTBOX MAX 使用"
            ) {
                onNavigate?(.installer)
            }
        }
    }

    // MARK: - QR Handler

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
