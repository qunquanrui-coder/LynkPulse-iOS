import SwiftUI
import UIKit

// MARK: - 领驭 900 · v2.2 精修通用组件
//
//   · AuroraShadow           统一卡片 / 浮层阴影
//   · AuroraHaptics          统一触感反馈（iOS 16 可用）
//   · AuroraType             语义字号层级
//   · AuroraGlyphTile        统一图标方块（支持 12 枚双模流金定制资产 + SF Symbol 回退）
//   · AuroraCircleIconButton 悬浮珍珠圆底顶栏按钮（扫一扫 / 分享 / 预警 / 关闭 ✕）
//   · AuroraValueText        「大数字 + 小单位」数值排版
//   · AuroraSegmented        暖色滑块分段控件（取代系统 .segmented）
//   · AuroraProgressBar      暖沙流金进度条（取代原生 ProgressView(value:)）
//   · AuroraSkeletonBlock    暖沙流光骨架屏（取代空卡裸 ProgressView()）
//   · AuroraInlineSpinner    统一轻量内联加载指示器
//   · AuroraCornerBadge      卡片右上角「可进入」角标
//   · AuroraRefreshGlyph     旋转刷新图标

// MARK: - Shadow

enum AuroraShadow {
    /// 普通卡片：浅色双层柔和阴影，深色无阴影（深色靠描边与面色区分层次）
    case card
    /// 浮层 / 悬浮胶囊 / 圆形按钮
    case raised
}

private struct AuroraShadowModifier: ViewModifier {
    let kind: AuroraShadow
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let dark = scheme == .dark
        switch kind {
        case .card:
            content
                .shadow(color: Color.black.opacity(dark ? 0 : 0.035), radius: 1, x: 0, y: 1)
                .shadow(color: Color.black.opacity(dark ? 0 : 0.05), radius: 14, x: 0, y: 6)
        case .raised:
            content
                .shadow(color: Color.black.opacity(dark ? 0 : 0.06), radius: 2, x: 0, y: 1)
                .shadow(color: Color.black.opacity(dark ? 0.35 : 0.10), radius: dark ? 16 : 20, x: 0, y: dark ? 6 : 8)
        }
    }
}

extension View {
    func auroraShadow(_ kind: AuroraShadow) -> some View {
        modifier(AuroraShadowModifier(kind: kind))
    }
}

// MARK: - Haptics

enum AuroraHaptics {
    /// 导航、卡片点击
    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    /// 柔和点击（悬浮胶囊、次要操作）
    static func soft() {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }

    /// 较重确认（长按、拖拽落点）
    static func firm() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    /// 分段、选项、开关切换
    static func select() {
        UISelectionFeedbackGenerator().selectionChanged()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }

    static func error() {
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }
}

// MARK: - Typography

enum AuroraType {
    static let pageTitle = Font.title2.weight(.bold)
    static let pageSubtitle = Font.footnote
    static let sectionTitle = Font.subheadline.weight(.semibold)
    static let cardTitle = Font.subheadline.weight(.semibold)
    static let body = Font.subheadline
    static let caption = Font.caption
    static let badge = Font.caption2.weight(.semibold).monospacedDigit()
    static let micro = Font.caption2.weight(.medium)
}

// MARK: - Glyph Tile

/// 统一图标方块：圆角 = 尺寸 × 0.30，暖沙珍珠底 + 极细香槟金描边。
/// 当传入具备定制流金资产的 `AuroraSymbol` 且尺寸 >= 34 时，自动渲染双模拉丝流金微立体图标。
struct AuroraGlyphTile: View {
    enum Size: CGFloat {
        case s28 = 28
        case s34 = 34
        case s38 = 38
        case s44 = 44
        case s52 = 52
    }

    private let systemName: String
    private let customAssetName: String?
    private let size: CGFloat
    private let tint: Color
    private let selected: Bool
    private let disabled: Bool

    @Environment(\.colorScheme) private var scheme

    init(
        _ symbol: AuroraSymbol,
        size: Size = .s38,
        tint: Color = AuroraColor.brand,
        selected: Bool = false,
        disabled: Bool = false,
        useCustomArt: Bool = true
    ) {
        self.systemName = symbol.name(selected: selected)
        self.customAssetName = (useCustomArt && size.rawValue >= 34) ? symbol.customAssetName : nil
        self.size = size.rawValue
        self.tint = tint
        self.selected = selected
        self.disabled = disabled
    }

    /// 内部兼容入口（新代码请统一使用 `AuroraSymbol` 版本）
    init(
        systemName: String,
        size: CGFloat = 38,
        tint: Color = AuroraColor.brand,
        selected: Bool = false,
        disabled: Bool = false
    ) {
        self.systemName = systemName
        self.customAssetName = nil
        self.size = size
        self.tint = tint
        self.selected = selected
        self.disabled = disabled
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
        let isDark = scheme == .dark

        ZStack {
            if let assetName = customAssetName {
                Image(assetName)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .padding(size * 0.14)
            } else {
                Image(systemName: systemName)
                    .symbolRenderingMode(.hierarchical)
                    .font(.system(size: size * 0.44, weight: .medium))
                    .foregroundStyle(tint)
            }
        }
        .frame(width: size, height: size)
        .background {
            if selected {
                shape.fill(AuroraColor.selectionFill)
            } else {
                shape.fill(
                    LinearGradient(
                        colors: isDark
                            ? [Color(red: 0.220, green: 0.198, blue: 0.164), Color(red: 0.176, green: 0.158, blue: 0.130)]
                            : [Color(red: 0.992, green: 0.986, blue: 0.974), Color(red: 0.945, green: 0.918, blue: 0.870)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            }
        }
        .overlay(
            shape.stroke(
                AuroraColor.goldStroke.opacity(selected ? 0.55 : (isDark ? 0.36 : 0.42)),
                lineWidth: AuroraStroke.hairline
            )
        )
        .shadow(color: Color.black.opacity(isDark ? 0.18 : 0.045), radius: 4, x: 0, y: 2)
        .opacity(disabled ? 0.45 : 1)
        .accessibilityHidden(true)
    }
}

// MARK: - Floating Circular Top-Bar Action Button

/// 统一悬浮珍珠圆底按钮（扫一扫 / 分享 / 预警 / 二级页关闭 ✕）：38pt 圆面 + 香槟金细描边 + 44×44 无障碍热区
struct AuroraCircleIconButton: View {
    let symbol: AuroraSymbol
    let accessibilityLabel: String
    var diameter: CGFloat = 38
    var iconSize: CGFloat = 15
    var tint: Color? = nil
    var action: () -> Void

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button {
            AuroraHaptics.tap()
            action()
        } label: {
            Image(aurora: symbol)
                .symbolRenderingMode(.hierarchical)
                .font(.system(size: iconSize, weight: .medium))
                .foregroundStyle(tint ?? (scheme == .dark ? AuroraColor.brand : Color.primary))
                .frame(width: diameter, height: diameter)
                .background(AuroraSurface.card(scheme), in: Circle())
                .overlay(
                    Circle().stroke(
                        AuroraColor.goldStroke.opacity(scheme == .dark ? 0.42 : 0.52),
                        lineWidth: AuroraStroke.hairline
                    )
                )
                .auroraShadow(.raised)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(AuroraPressStyle(scale: 0.93))
        .accessibilityLabel(accessibilityLabel)
    }
}

// MARK: - Value Text

/// 把 "95%"、"882 km"、"280 kPa (2.80 bar)" 排成「大数字 + 小单位（+ 下方补充）」。
/// 无法解析时原样显示。
struct AuroraValueText: View {
    enum Style {
        case hero
        case large
        case medium
        case small

        var size: CGFloat {
            switch self {
            case .hero: return 30
            case .large: return 23
            case .medium: return 18
            case .small: return 15
            }
        }
    }

    let raw: String
    var style: Style = .medium
    var color: Color = .primary
    var showsDetail: Bool = true
    var alignment: HorizontalAlignment = .leading

    @ScaledMetric(relativeTo: .title3) private var scale: CGFloat = 1

    var body: some View {
        let base = style.size * min(max(scale, 0.85), 1.35)

        Group {
            if let parts = MetricValueFormatting.split(raw) {
                VStack(alignment: alignment, spacing: 1) {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text(parts.number)
                            .font(.system(size: base, weight: .semibold, design: .rounded).monospacedDigit())
                            .foregroundStyle(color)
                        if !parts.unit.isEmpty {
                            Text(parts.unit)
                                .font(.system(size: max(10, base * 0.5), weight: .medium, design: .rounded))
                                .foregroundStyle(.secondary)
                        }
                    }
                    if showsDetail, let detail = parts.detail {
                        Text(detail)
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                Text(raw)
                    .font(.system(size: base * 0.85, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(color)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(raw)
    }
}

// MARK: - Segmented

/// 暖色滑块分段控件：暖沙胶囊容器 + 白色选中滑块（matchedGeometryEffect）。
struct AuroraSegmented<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [(value: Value, title: String)]
    var scrollable: Bool = false

    @Namespace private var namespace
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(selection: Binding<Value>, options: [(value: Value, title: String)], scrollable: Bool = false) {
        self._selection = selection
        self.options = options
        self.scrollable = scrollable
    }

    var body: some View {
        if scrollable {
            ScrollView(.horizontal, showsIndicators: false) {
                track
            }
        } else {
            track
        }
    }

    private var track: some View {
        HStack(spacing: 2) {
            ForEach(options.indices, id: \.self) { index in
                let option = options[index]
                let active = option.value == selection

                Button {
                    guard !active else { return }
                    AuroraHaptics.select()
                    if reduceMotion {
                        selection = option.value
                    } else {
                        withAnimation(AuroraMotion.snappy) {
                            selection = option.value
                        }
                    }
                } label: {
                    Text(option.title)
                        .font(.footnote.weight(active ? .semibold : .medium))
                        .foregroundStyle(active ? Color.primary : Color.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, 12)
                        .frame(maxWidth: scrollable ? nil : .infinity)
                        .frame(height: 34)
                        .background {
                            if active {
                                Capsule(style: .continuous)
                                    .fill(AuroraSurface.card(scheme))
                                    .auroraShadow(.card)
                                    .matchedGeometryEffect(id: "aurora.segment.thumb", in: namespace)
                            }
                        }
                        .contentShape(Capsule(style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Capsule(style: .continuous).fill(AuroraSurface.warmTint(scheme)))
        .frame(minHeight: 40)
    }
}

// MARK: - Warm Champagne Progress Bar

/// 暖沙流金进度条：6pt 暖沙轨道 + 流金渐变填充 + 可选等宽百分比胶囊，全面替代原生 ProgressView(value:)
struct AuroraProgressBar: View {
    let value: Double
    var tint: Color? = nil
    var showPercentage: Bool = false
    var height: CGFloat = 6

    @Environment(\.colorScheme) private var scheme

    private var clamped: Double {
        min(max(value, 0), 1)
    }

    var body: some View {
        HStack(spacing: 10) {
            GeometryReader { geo in
                let fillWidth = max(clamped > 0.005 ? height : 0, geo.size.width * clamped)
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(AuroraSurface.warmTint(scheme))

                    Capsule(style: .continuous)
                        .fill(barStyle)
                        .frame(width: fillWidth)
                        .animation(AuroraMotion.gentle, value: clamped)
                }
            }
            .frame(height: height)

            if showPercentage {
                Text("\(Int((clamped * 100).rounded()))%")
                    .font(AuroraType.badge)
                    .foregroundStyle(tint ?? AuroraColor.brand)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(AuroraSurface.warmTint(scheme), in: Capsule())
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("进度 \(Int((clamped * 100).rounded()))%")
    }

    private var barStyle: AnyShapeStyle {
        if let tint {
            return AnyShapeStyle(
                LinearGradient(
                    colors: [tint.opacity(0.85), tint],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
        }
        return AnyShapeStyle(
            LinearGradient(
                colors: scheme == .dark
                    ? [Color(red: 0.78, green: 0.58, blue: 0.28), Color(red: 0.92, green: 0.77, blue: 0.48)]
                    : [Color(red: 0.68, green: 0.47, blue: 0.18), Color(red: 0.85, green: 0.65, blue: 0.34)],
                startPoint: .leading,
                endPoint: .trailing
            )
        )
    }
}

// MARK: - Warm Sand Skeleton & Shimmer

/// 暖沙流光骨架占位块（严格遵循系统「减弱动态效果」降级）
struct AuroraSkeletonBlock: View {
    var height: CGFloat = 14
    var cornerRadius: CGFloat = AuroraMetrics.radiusXS

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: CGFloat = -1.0

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        shape
            .fill(AuroraSurface.warmTint(scheme))
            .overlay {
                if !reduceMotion {
                    GeometryReader { geo in
                        let w = max(40, geo.size.width)
                        LinearGradient(
                            colors: [
                                Color.clear,
                                (scheme == .dark ? AuroraColor.brand.opacity(0.16) : Color.white.opacity(0.55)),
                                Color.clear
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: w * 0.55)
                        .offset(x: phase * w * 1.4)
                    }
                    .clipShape(shape)
                }
            }
            .frame(height: height)
            .onAppear {
                guard !reduceMotion else { return }
                phase = -1.0
                withAnimation(.easeInOut(duration: 1.35).repeatForever(autoreverses: false)) {
                    phase = 1.2
                }
            }
            .accessibilityHidden(true)
    }
}

/// 暖沙卡片式骨架占位（列表/详情加载态）
struct AuroraSkeletonCard: View {
    var message: String? = nil
    var rows: Int = 3

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                AuroraSkeletonBlock(height: 40, cornerRadius: AuroraMetrics.radiusSM)
                    .frame(width: 40)
                VStack(alignment: .leading, spacing: 7) {
                    AuroraSkeletonBlock(height: 14)
                        .frame(maxWidth: 160)
                    AuroraSkeletonBlock(height: 10)
                        .frame(maxWidth: 110)
                }
                Spacer(minLength: 0)
            }

            if rows > 1 {
                AuroraRowDivider()
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(0..<max(1, rows - 1), id: \.self) { idx in
                        AuroraSkeletonBlock(height: 12)
                            .frame(maxWidth: idx % 2 == 0 ? .infinity : 220)
                    }
                }
            }

            if let message {
                HStack(spacing: 8) {
                    AuroraInlineSpinner()
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 2)
            }
        }
        .padding(AuroraMetrics.cardPadding)
        .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
    }
}

// MARK: - Inline Spinner

/// 统一轻量加载指示器（默认暖沙流金色，主按钮内可设 onPrimary = true）
struct AuroraInlineSpinner: View {
    var onPrimary: Bool = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ProgressView()
            .controlSize(.small)
            .tint(onPrimary ? (scheme == .dark ? Color(red: 0.09, green: 0.08, blue: 0.06) : Color.white) : AuroraColor.brand)
    }
}

// MARK: - Corner Badge

/// 卡片右上角「可进入」小角标（↗）
struct AuroraCornerBadge: View {
    var symbol: AuroraSymbol = .externalLink

    var body: some View {
        Image(aurora: symbol)
            .font(.caption.weight(.semibold))
            .foregroundStyle(Color(.tertiaryLabel))
            .accessibilityHidden(true)
    }
}

// MARK: - Spinning refresh glyph

/// 刷新图标：加载中时旋转（减弱动态效果开启时不旋转）
struct AuroraRefreshGlyph: View {
    var isSpinning: Bool
    var size: CGFloat = 15

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var angle: Double = 0

    var body: some View {
        Image(aurora: .refresh)
            .font(.system(size: size, weight: .medium))
            .rotationEffect(.degrees(angle))
            .onAppear { updateSpin(isSpinning) }
            .onChange(of: isSpinning) { updateSpin($0) }
    }

    private func updateSpin(_ spinning: Bool) {
        guard spinning, !reduceMotion else {
            withAnimation(.easeOut(duration: 0.2)) { angle = 0 }
            return
        }
        angle = 0
        withAnimation(.linear(duration: 0.9).repeatForever(autoreverses: false)) {
            angle = 360
        }
    }
}
