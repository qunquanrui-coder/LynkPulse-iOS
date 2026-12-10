import SwiftUI
import UIKit

/// 「我的」一级 Tab：问题诊断、车辆连接（支持自定义车辆名称）、领克 900 线图 5 色定制、远程查看清晰度、外观场景与应用偏好
struct ProfileSettingsView: View {
    @ObservedObject var store: AppSessionStore
    @ObservedObject private var remote: RemoteViewClient
    let onNavigate: (AppDestination) -> Void

    @AppStorage("app_appearance_mode") private var appearanceMode: Int = 0
    @AppStorage("car_line_art_color") private var lineArtColorRaw: String = CarLineArtColor.classicOrange.rawValue
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var showScanner = false
    @State private var showUnbindConfirm = false
    @State private var showDiagnosticsSheet = false
    @State private var showRenameSheet = false
    @State private var draftNickname = ""

    init(store: AppSessionStore, onNavigate: @escaping (AppDestination) -> Void) {
        self.store = store
        self._remote = ObservedObject(wrappedValue: store.remoteView)
        self.onNavigate = onNavigate
    }

    private var lineArtColor: CarLineArtColor {
        CarLineArtColor.load(raw: lineArtColorRaw)
    }

    private var appVersionLabel: String {
        let ver = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "2.2.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "48"
        return "v\(ver) (Build \(build))"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AuroraMetrics.pageSpacing) {
                    headerView
                    diagnosticsSection
                    vehicleConnectionSection
                    vehicleLineArtSection
                    remoteQualitySection
                    appearanceSection
                    appPreferencesSection
                }
                .auroraPageContainer(topPadding: 16, bottomPadding: 24)
            }
            .background(AuroraBackdrop())
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showScanner) {
                QRScannerSheet { code in
                    store.handleUniversalQRCode(code, onNavigate: onNavigate)
                }
            }
            .sheet(isPresented: $showDiagnosticsSheet) {
                AuroraSheetContainer(title: "运行诊断日志", onDismiss: { showDiagnosticsSheet = false }) {
                    DiagnosticsView(store: store)
                }
            }
            .sheet(isPresented: $showRenameSheet) {
                AuroraSheetContainer(title: "修改车辆名称", onDismiss: { showRenameSheet = false }) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: AuroraMetrics.pageSpacing) {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("车辆本地显示名称")
                                    .font(AuroraType.sectionTitle)
                                    .foregroundStyle(.primary)

                                TextField(store.boundVehicle?.displayName ?? "领驭 900", text: $draftNickname)
                                    .auroraField()

                                Text("仅修改当前手机内的显示名称，留空则恢复默认名称「\(store.boundVehicle?.displayName ?? "领驭 900")」。")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(AuroraMetrics.cardPadding)
                            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)

                            Button {
                                AuroraHaptics.success()
                                store.saveCustomVehicleNickname(draftNickname)
                                showRenameSheet = false
                            } label: {
                                Text("保存车辆名称")
                            }
                            .buttonStyle(AuroraButtonStyle(kind: .primary))
                        }
                        .auroraPageContainer(topPadding: 14, bottomPadding: 28)
                    }
                    .background(AuroraBackdrop())
                    .auroraAccent(AuroraColor.brand)
                }
            }
            .confirmationDialog(
                "确认解除本机与该车辆的绑定？",
                isPresented: $showUnbindConfirm,
                titleVisibility: .visible
            ) {
                Button("解除本机绑定", role: .destructive) {
                    store.unbindCurrentVehicle()
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("解绑后将断开远程查看与灯语控制，可随时重新扫码绑定。")
            }
        }
        .auroraAccent(AuroraColor.brand)
    }

    // MARK: - Header

    private var headerView: some View {
        AuroraPageHeading(title: "设置", subtitle: "车辆、远程查看与应用偏好")
    }

    // MARK: - 问题诊断

    private var diagnosticsSection: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 10))

        return VStack(alignment: .leading, spacing: 12) {
            Text("问题诊断")
                .font(.headline.weight(.bold))
                .foregroundStyle(.primary)
            Text("遇到问题后，可查看或导出最近的运行与车控诊断记录。")
                .font(.caption)
                .foregroundStyle(.secondary)

            layout {
                Button {
                    AuroraHaptics.tap()
                    showDiagnosticsSheet = true
                } label: {
                    HStack(spacing: 6) {
                        Image(aurora: .diagnostics)
                            .symbolRenderingMode(.hierarchical)
                            .font(.caption.weight(.medium))
                        Text("查看诊断日志")
                        Text("\(store.logs.count)")
                            .font(AuroraType.badge)
                            .foregroundStyle(AuroraColor.brand)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(AuroraColor.brandTint, in: Capsule())
                    }
                }
                .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact, fullWidth: false))

                if !store.logs.isEmpty {
                    ShareLink(item: store.formattedLogs) {
                        Label("导出记录", aurora: .export)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AuroraColor.brand)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .frame(minHeight: 44)
                            .background {
                                Capsule().strokeBorder(AuroraColor.goldStroke, lineWidth: AuroraStroke.regular)
                            }
                            .contentShape(Capsule())
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
    }

    // MARK: - 车辆连接

    private var vehicleConnectionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            AuroraSectionHeader(
                title: "车辆连接",
                subtitle: "绑定、命名与设备管理"
            )
            .padding(.horizontal, 2)

            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    AuroraGlyphTile(.vehicle, size: .s44, tint: AuroraColor.brand)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.displayVehicleName)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Text(store.boundVehicle != nil ? "安全设备绑定" : "扫描车机端绑定二维码完成连接")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if store.boundVehicle != nil {
                        Button {
                            AuroraHaptics.tap()
                            draftNickname = store.customVehicleNickname.isEmpty
                                ? (store.boundVehicle?.displayName ?? "")
                                : store.customVehicleNickname
                            showRenameSheet = true
                        } label: {
                            Label("改名", aurora: .edit)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AuroraColor.brand)
                                .padding(.horizontal, 12)
                                .frame(height: 36)
                                .background(AuroraColor.brandTint, in: Capsule())
                        }
                        .buttonStyle(AuroraPressStyle(scale: 0.95))
                    }
                }

                Button {
                    AuroraHaptics.firm()
                    showScanner = true
                } label: {
                    Label("扫码绑定或管理设备", aurora: .scan)
                }
                .buttonStyle(AuroraButtonStyle(kind: .primary))

                if store.boundVehicle != nil {
                    Button {
                        AuroraHaptics.warning()
                        showUnbindConfirm = true
                    } label: {
                        Text("解除本机绑定")
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .dangerSoft))
                    .padding(.top, 4)
                }
            }
            .padding(18)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)

            Text("每辆车最多绑定 5 台手机，已绑定设备可在车机端管理。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
        }
    }

    // MARK: - 车辆线图 5 色定制

    private var vehicleLineArtSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            AuroraSectionHeader(
                title: "车辆线图",
                subtitle: "定制首页与车辆状态中的轮廓颜色"
            )
            .padding(.horizontal, 2)

            VStack(alignment: .leading, spacing: 14) {
                Text("线图颜色")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)

                Lynk900SideLineArtView(colorChoice: lineArtColor, state: .online, animated: true)
                    .frame(maxWidth: .infinity)
                    .frame(height: 138)
                    .padding(.vertical, 4)

                VStack(spacing: 10) {
                    ForEach(CarLineArtColor.allCases) { option in
                        let selected = (option == lineArtColor)
                        Button {
                            AuroraHaptics.select()
                            withAnimation(AuroraMotion.gentle) {
                                lineArtColorRaw = option.rawValue
                            }
                        } label: {
                            HStack(spacing: 12) {
                                ZStack {
                                    Circle()
                                        .fill(option.swatchColor)
                                        .frame(width: 24, height: 24)
                                        .overlay(Circle().stroke(AuroraColor.cardStroke, lineWidth: 1))
                                    if selected {
                                        Circle()
                                            .stroke(AuroraColor.brand, lineWidth: 2)
                                            .frame(width: 30, height: 30)
                                        Image(systemName: "checkmark")
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(option == .daybreakWhite ? AuroraColor.brand : Color.white)
                                    }
                                }
                                .frame(width: 30, height: 30)

                                Text(option.title)
                                    .font(.subheadline.weight(selected ? .semibold : .regular))
                                    .foregroundStyle(.primary)

                                Spacer()

                                if selected {
                                    Image(aurora: .success, selected: true)
                                        .font(.body)
                                        .foregroundStyle(AuroraColor.brand)
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .background(
                                RoundedRectangle(cornerRadius: AuroraMetrics.radiusSM, style: .continuous)
                                    .fill(selected ? AuroraColor.selectionFill : AuroraSurface.warmTint(scheme))
                            )
                        }
                        .buttonStyle(AuroraPressStyle(scale: 0.985))
                    }
                }
            }
            .padding(18)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        }
    }

    // MARK: - 远程查看默认清晰度

    private var remoteQualitySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            AuroraSectionHeader(
                title: "远程查看",
                subtitle: "选择进入画面时的默认规格"
            )
            .padding(.horizontal, 2)

            VStack(alignment: .leading, spacing: 12) {
                Text("默认清晰度")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)

                qualityOptionRow(
                    tag: 0,
                    title: "流畅",
                    detail: "640×360 · 10 fps · 每日 15 分钟"
                )
                qualityOptionRow(
                    tag: 1,
                    title: "高清",
                    detail: "1280×720 · 15 fps · 每日 60 分钟 · 需在车机开通"
                )
                qualityOptionRow(
                    tag: 2,
                    title: "超清",
                    detail: "1920×1080 · 15 fps · 每日 60 分钟 · 需在车机开通"
                )

                Text("每日时长由同一辆车绑定的所有手机共享；等待首帧不计时。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.top, 2)
            }
            .padding(18)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        }
    }

    private func qualityOptionRow(tag: Int, title: String, detail: String) -> some View {
        let selected = remote.selectedQuality == tag
        return Button {
            AuroraHaptics.select()
            remote.selectedQuality = tag
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.primary)
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                if selected {
                    Image(aurora: .success, selected: true)
                        .font(.body)
                        .foregroundStyle(AuroraColor.brand)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(selected ? AuroraColor.selectionFill : AuroraSurface.warmTint(scheme))
            )
        }
        .buttonStyle(AuroraPressStyle(scale: 0.985))
    }

    // MARK: - 外观场景（白天 / 黑夜 + 跟随系统）

    private var appearanceSection: some View {
        let followSystem = Binding<Bool>(
            get: { appearanceMode == 0 },
            set: { isOn in
                AuroraHaptics.select()
                if isOn {
                    appearanceMode = 0
                } else {
                    appearanceMode = (scheme == .dark) ? 1 : 2
                }
            }
        )
        let isLightSelected = (appearanceMode == 2) || (appearanceMode == 0 && scheme == .light)
        let isDarkSelected = (appearanceMode == 1) || (appearanceMode == 0 && scheme == .dark)

        return VStack(alignment: .leading, spacing: 10) {
            AuroraSectionHeader(
                title: "外观场景",
                subtitle: "白天清晰，黑夜沉浸"
            )
            .padding(.horizontal, 2)

            VStack(alignment: .leading, spacing: 14) {
                Text("场景模式")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)

                HStack(spacing: 12) {
                    appearanceTile(
                        title: "白天",
                        subtitle: "明亮清晰",
                        icon: "sun.max",
                        selected: isLightSelected
                    ) {
                        AuroraHaptics.select()
                        appearanceMode = 2
                    }

                    appearanceTile(
                        title: "黑夜",
                        subtitle: "深色沉浸",
                        icon: "circle.lefthalf.filled",
                        selected: isDarkSelected
                    ) {
                        AuroraHaptics.select()
                        appearanceMode = 1
                    }
                }

                AuroraRowDivider()

                Toggle("跟随系统外观", isOn: followSystem)
                    .font(.subheadline.weight(.medium))
            }
            .padding(18)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        }
    }

    private func appearanceTile(
        title: String,
        subtitle: String,
        icon: String,
        selected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: icon)
                        .symbolRenderingMode(.hierarchical)
                        .font(.body.weight(.medium))
                        .foregroundStyle(selected ? AuroraColor.brand : Color.primary)
                    Spacer()
                    if selected {
                        Image(aurora: .success, selected: true)
                            .font(.body)
                            .foregroundStyle(AuroraColor.brand)
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(selected ? AuroraColor.selectionFill : AuroraSurface.warmTint(scheme))
            )
        }
        .buttonStyle(AuroraPressStyle())
    }

    // MARK: - 应用偏好

    private var appPreferencesSection: some View {
        VStack(alignment: .leading, spacing: AuroraMetrics.headerToCard) {
            AuroraSectionHeader(
                title: "应用偏好",
                subtitle: "工具与版本信息"
            )
            .padding(.horizontal, 2)

            AuroraGroupedCard {
                AuroraNavRow(
                    symbol: .tools,
                    tint: AuroraFeature.tools.color,
                    title: "车机工具箱",
                    subtitle: "ADB RSA 密钥、APK 校验与二维码解析"
                ) {
                    onNavigate(.tools)
                }

                AuroraInsetDivider()

                if let releaseURL = URL(string: "https://github.com/qunquanrui-coder/LynkPulse-iOS/releases") {
                    Link(destination: releaseURL) {
                        HStack(spacing: 14) {
                            AuroraGlyphTile(
                                .version,
                                size: .s34,
                                tint: AuroraFeature.install.color
                            )
                            VStack(alignment: .leading, spacing: 2) {
                                Text("检查更新")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Text("当前版本 领驭 900（LynkPulse）\(appVersionLabel)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 8)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Color(.tertiaryLabel))
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .frame(minHeight: AuroraMetrics.rowHeight)
                    }
                }
            }
        }
    }
}
