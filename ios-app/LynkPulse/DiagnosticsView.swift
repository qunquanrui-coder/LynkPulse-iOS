import SwiftUI
import UIKit

struct DiagnosticsView: View {
    @ObservedObject var store: AppSessionStore

    private var appVersionLabel: String {
        let ver = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "2.2.1"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "49"
        return build.isEmpty ? "v\(ver)" : "v\(ver) (Build \(build))"
    }

    private var errorCount: Int {
        store.logs.filter { $0.isError }.count
    }

    var body: some View {
        ScrollView {
            VStack(spacing: AuroraMetrics.pageSpacing) {
                summaryHero

                VStack(alignment: .leading, spacing: 10) {
                    AuroraSectionHeader(
                        title: "核心能力清单",
                        subtitle: "领驭 900（LynkPulse）· \(appVersionLabel)"
                    )
                    .padding(.horizontal, 4)

                    AuroraGroupedCard {
                        capabilityRow(
                            "暖沙流金座舱视觉与外观主题切换（跟随系统 / 黑夜 / 白天）",
                            symbol: .tools, feature: .tools, done: true
                        )
                        AuroraInsetDivider()
                        capabilityRow(
                            "车辆信息自定义座舱看板：油电续航条、工业钢笔四轮胎压、触控趋势图与一键分享海报",
                            symbol: .vehicle, feature: .vehicle, done: true
                        )
                        AuroraInsetDivider()
                        capabilityRow(
                            "远程查看 WebRTC 多镜头、全屏 4x 缩放、帧级高清抓拍、远程喊话与内嵌行人停留预警",
                            symbol: .remote, feature: .remote, done: true
                        )
                        AuroraInsetDivider()
                        capabilityRow(
                            "远程灯语视觉网格、悬浮快捷控灯坞、车机内置灯效、凝视开关与寻车播报",
                            symbol: .lights, feature: .lights, done: true
                        )
                        AuroraInsetDivider()
                        capabilityRow(
                            "灯语创作工作室：自定义 TTF/OTF 字体（≤10MB）、字号/速度滑块、实车 LED 点阵预览与 GIF/视频导入",
                            symbol: .lightStudio, feature: .lights, done: true
                        )
                        AuroraInsetDivider()
                        capabilityRow(
                            "行车记录仪热点直连：HTTP Range 断点续传、按日期分组双列画廊与多选批量保存到相册",
                            symbol: .dashcam, feature: .dashcam, done: true
                        )
                        AuroraInsetDivider()
                        capabilityRow(
                            "原生 Swift ADB TCP / RSA-2048 认证、极光安装引导与多屏空间（user 12 / 13 / 100）维护",
                            symbol: .installer, feature: .install, done: true
                        )
                        AuroraInsetDivider()
                        capabilityRow(
                            "车机应用市场、自定义 APK 推送、清除数据与悬浮窗/无障碍权限体检",
                            symbol: .market, feature: .market, done: true
                        )
                        AuroraInsetDivider()
                        capabilityRow(
                            "iOS 16+ 原生 Siri 快捷指令（AppIntents）、深链唤起与 iPhone Duo 折叠屏双胶囊自适应",
                            symbol: .apps, feature: .apps, done: true
                        )
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    AuroraSectionHeader(title: "运行日志", subtitle: "最新在前")
                        .padding(.horizontal, 4)

                    logCard
                }
            }
            .auroraPageContainer(topPadding: 10, bottomPadding: 28)
        }
        .background(AuroraBackdrop())
        .auroraAccent(AuroraFeature.tools.color)
        .navigationTitle("状态与日志")
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarLeading) {
                Button {
                    AuroraHaptics.tap()
                    UIPasteboard.general.string = store.formattedLogs
                } label: {
                    Image(aurora: .copy)
                }
                .disabled(store.logs.isEmpty)
                .accessibilityLabel("复制日志")

                Button(role: .destructive) {
                    AuroraHaptics.warning()
                    store.clearLogs()
                } label: {
                    Image(aurora: .deleteCache)
                }
                .disabled(store.logs.isEmpty)
                .accessibilityLabel("清空日志")
            }
        }
    }

    // MARK: - Summary

    private var summaryHero: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                AuroraGlyphTile(
                    .diagnostics,
                    size: .s44,
                    tint: AuroraFeature.tools.color
                )
                VStack(alignment: .leading, spacing: 3) {
                    Text("运行状态")
                        .font(.title3.weight(.semibold))
                    Text("领驭 900（LynkPulse）\(appVersionLabel)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 10) {
                AuroraMetricChip(icon: "list.bullet.rectangle", label: "日志条数", value: "\(store.logs.count)", tint: AuroraFeature.install.color)
                AuroraMetricChip(
                    icon: errorCount == 0 ? "checkmark.circle.fill" : "exclamationmark.triangle.fill",
                    label: "错误",
                    value: "\(errorCount)",
                    tint: errorCount == 0 ? AuroraColor.success : AuroraColor.danger
                )
                AuroraMetricChip(icon: "checkmark.seal.fill", label: "能力", value: "9 / 9", tint: AuroraColor.success)
            }
        }
        .padding(18)
        .auroraHeroCard()
    }

    // MARK: - Log card

    @ViewBuilder
    private var logCard: some View {
        if store.logs.isEmpty {
            AuroraEmptyState(
                icon: "text.append",
                title: "暂无日志记录",
                message: "连接车机或执行操作后，运行日志会显示在这里。",
                compact: true
            )
            .auroraCard()
        } else {
            let entries = Array(store.logs.reversed())
            LazyVStack(spacing: 0) {
                ForEach(entries) { entry in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(entry.isError ? AuroraColor.danger : AuroraColor.success)
                                .frame(width: 6, height: 6)
                            Text(entry.timestamp)
                                .font(.caption2.monospaced())
                                .foregroundStyle(.secondary)
                        }
                        Text(entry.message)
                            .font(.caption.monospaced())
                            .foregroundStyle(entry.isError ? AuroraColor.danger : Color.primary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)

                    if entry.id != entries.last?.id {
                        AuroraRowDivider()
                            .padding(.leading, 14)
                    }
                }
            }
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
        }
    }

    // MARK: - Rows

    private func capabilityRow(_ title: String, symbol: AuroraSymbol, feature: AuroraFeature, done: Bool) -> some View {
        HStack(alignment: .center, spacing: 12) {
            AuroraGlyphTile(symbol, size: .s34, tint: feature.color)
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: done ? "checkmark.circle.fill" : "clock.fill")
                .font(.body)
                .foregroundStyle(done ? AuroraColor.success : AuroraColor.warning)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }
}
