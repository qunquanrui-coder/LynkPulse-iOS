import SwiftUI
import UIKit

// MARK: - 领驭 900 · v2.1 精修通用组件
//
//   · AuroraShadow      统一卡片 / 浮层阴影
//   · AuroraHaptics     统一触感反馈（iOS 16 可用）
//   · AuroraType        字号层级
//   · AuroraGlyphTile   统一图标方块（取代 AuroraIconBadge / WarmIconTile）
//   · AuroraValueText   「大数字 + 小单位」数值排版
//   · AuroraSegmented   暖色滑块分段控件（取代系统 .segmented）
//   · AuroraCornerBadge 卡片右上角「可进入」角标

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
}

// MARK: - Glyph Tile

/// 统一图标方块：圆角 = 尺寸 × 0.30，暖沙底 + 极细金描边，层级渲染 + medium 字重。
struct AuroraGlyphTile: View {
    enum Size: CGFloat {
        case s28 = 28
        case s34 = 34
        case s38 = 38
        case s44 = 44
        case s52 = 52
    }

    private let systemName: String
    private let size: CGFloat
    private let tint: Color
    private let selected: Bool
    private let disabled: Bool

    init(
        _ symbol: AuroraSymbol,
        size: Size = .s38,
        tint: Color = AuroraColor.brand,
        selected: Bool = false,
        disabled: Bool = false
    ) {
        self.systemName = symbol.name(selected: selected)
        self.size = size.rawValue
        self.tint = tint
        self.selected = selected
        self.disabled = disabled
    }

    /// 兼容任意 SF Symbol 名称与自定义尺寸
    init(
        systemName: String,
        size: CGFloat = 38,
        tint: Color = AuroraColor.brand,
        selected: Bool = false,
        disabled: Bool = false
    ) {
        self.systemName = systemName
        self.size = size
        self.tint = tint
        self.selected = selected
        self.disabled = disabled
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)

        Image(systemName: systemName)
            .symbolRenderingMode(.hierarchical)
            .font(.system(size: size * 0.44, weight: .medium))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(shape.fill(selected ? AuroraColor.selectionFill : AuroraColor.softIconTile))
            .overlay(shape.stroke(AuroraColor.goldStroke.opacity(selected ? 0.0 : 0.30), lineWidth: AuroraStroke.hairline))
            .opacity(disabled ? 0.45 : 1)
            .accessibilityHidden(true)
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
