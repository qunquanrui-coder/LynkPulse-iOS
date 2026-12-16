import SwiftUI
import UIKit

// MARK: - 领驭 900 (LynkPulse) · Warm Sand-Gold Luxury Design System v6
//
// 「暖沙流金」座舱轻奢设计语言（兼容全部 Aurora* 类型与修饰符）：
//   · 白天：暖米白画布 (#F5F3EE) + 纯净暖白卡 (#FCFBF8) + 流金棕主色 (#94692B) + 柔暖金描边
//   · 黑夜：深炭温润底色 (#11100E) + 深咖卡片 (#1C1A17) + 香槟金强调 (#D4A85F)
//   · 柔暖图标方块 + 极简胶囊主按钮 + 底部全宽暖色标签栏

// MARK: - Color Palette

enum AuroraPalette {
    static let amber = Color(red: 0.80, green: 0.54, blue: 0.20)
    static let emerald = Color(red: 0.15, green: 0.52, blue: 0.34)

    /// 沉浸深色面板（远程视频视口 / 暗色展示卡片）
    static let heroGradient = LinearGradient(
        colors: [
            Color(red: 0.13, green: 0.12, blue: 0.10),
            Color(red: 0.08, green: 0.07, blue: 0.06)
        ],
        startPoint: .top,
        endPoint: .bottom
    )

    /// 燃油占比进度条：暖琥珀流金渐变（与森绿纯电条形成清晰冷暖对比）
    static let fuelGradient = LinearGradient(
        colors: [
            Color(red: 0.78, green: 0.49, blue: 0.14),
            Color(red: 0.64, green: 0.40, blue: 0.12)
        ],
        startPoint: .leading,
        endPoint: .trailing
    )

    /// 白天的主按钮使用深青铜底，以保持白字清晰。
    static let primaryButtonLight = LinearGradient(
        colors: [
            Color(red: 0.525, green: 0.349, blue: 0.153),
            Color(red: 0.412, green: 0.271, blue: 0.125)
        ],
        startPoint: .top,
        endPoint: .bottom
    )

    /// 主按钮拉丝香槟渐变（黑夜温润香槟金，配深炭黑字）
    static let primaryButtonDark = LinearGradient(
        colors: [
            Color(red: 0.902, green: 0.761, blue: 0.494),
            Color(red: 0.776, green: 0.592, blue: 0.298)
        ],
        startPoint: .top,
        endPoint: .bottom
    )

    /// 黑夜香槟金主按钮深炭黑文字色（WCAG AAA 高对比度）
    static let onGoldDarkText = Color(red: 0.098, green: 0.086, blue: 0.067)
}

// MARK: - Semantic Colors (白天清晰 / 黑夜沉浸双模)

extension Color {
    static func auroraAdaptive(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }
}

extension UIColor {
    fileprivate static func aurora(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> UIColor {
        UIColor(red: r, green: g, blue: b, alpha: a)
    }
}

enum AuroraColor {
    /// 主品牌流金棕（白天沉稳流金，黑夜温润香槟金）
    static let brand = Color.auroraAdaptive(
        light: .aurora(0.580, 0.408, 0.165),
        dark: .aurora(0.831, 0.663, 0.380)
    )

    static let brandVivid = Color.auroraAdaptive(
        light: .aurora(0.600, 0.424, 0.165),
        dark: .aurora(0.863, 0.706, 0.431)
    )

    static let success = Color.auroraAdaptive(
        light: .aurora(0.137, 0.494, 0.314),
        dark: .aurora(0.247, 0.761, 0.486)
    )

    /// 警示深琥珀（浅色对比度 4.80:1 达 WCAG AA，深色温润暖金）
    static let warning = Color.auroraAdaptive(
        light: .aurora(0.663, 0.369, 0.059),
        dark: .aurora(0.957, 0.659, 0.251)
    )

    static let danger = Color.auroraAdaptive(
        light: .aurora(0.796, 0.235, 0.208),
        dark: .aurora(0.945, 0.388, 0.353)
    )

    static let brandTint = Color.auroraAdaptive(
        light: .aurora(0.580, 0.408, 0.165, 0.12),
        dark: .aurora(0.831, 0.663, 0.380, 0.18)
    )

    static let successTint = Color.auroraAdaptive(
        light: .aurora(0.137, 0.494, 0.314, 0.12),
        dark: .aurora(0.247, 0.761, 0.486, 0.18)
    )

    static let warningTint = Color.auroraAdaptive(
        light: .aurora(0.796, 0.478, 0.118, 0.13),
        dark: .aurora(0.957, 0.659, 0.251, 0.20)
    )

    static let dangerTint = Color.auroraAdaptive(
        light: .aurora(0.796, 0.235, 0.208, 0.11),
        dark: .aurora(0.945, 0.388, 0.353, 0.18)
    )

    /// 柔暖米金图标块底色
    static let softIconTile = Color.auroraAdaptive(
        light: .aurora(0.941, 0.914, 0.863),
        dark: .aurora(0.204, 0.184, 0.153)
    )

    /// 柔和次要胶囊按钮底色（暖沙，如「查看诊断日志」「读取后屏版本」）
    static let softSecondaryPill = Color.auroraAdaptive(
        light: .aurora(0.937, 0.910, 0.863),
        dark: .aurora(0.180, 0.165, 0.141)
    )

    /// 柔暖香槟描边（主车辆卡片、车外实况）
    static let goldStroke = Color.auroraAdaptive(
        light: .aurora(0.745, 0.635, 0.475, 0.55),
        dark: .aurora(0.831, 0.663, 0.380, 0.34)
    )

    /// 选中态实底（导航 / 分段 / 选项卡 / 选中图标块）
    static let selectionFill = Color.auroraAdaptive(
        light: .aurora(0.580, 0.408, 0.165, 0.14),
        dark: .aurora(0.831, 0.663, 0.380, 0.20)
    )

    /// 破坏性柔和按钮（解除绑定 / 彻底卸载 / 删除缓存）
    static let dangerSoftFill = Color.auroraAdaptive(
        light: .aurora(0.796, 0.235, 0.208, 0.10),
        dark: .aurora(0.945, 0.388, 0.353, 0.16)
    )

    static let dangerSoftStroke = Color.auroraAdaptive(
        light: .aurora(0.796, 0.235, 0.208, 0.22),
        dark: .aurora(0.945, 0.388, 0.353, 0.28)
    )

    /// 列表分隔线
    static let separator = Color.auroraAdaptive(
        light: .aurora(0.545, 0.490, 0.404, 0.14),
        dark: .aurora(1.0, 0.96, 0.88, 0.10)
    )

    /// 普通卡片柔和描边
    static let cardStroke = Color.auroraAdaptive(
        light: .aurora(0.580, 0.514, 0.416, 0.12),
        dark: .aurora(1.0, 0.96, 0.88, 0.09)
    )
}

// MARK: - Feature Accent (暖沙流金协调色系)

private struct AuroraAccentKey: EnvironmentKey {
    static let defaultValue: Color = AuroraColor.brand
}

private struct AuroraDuoCoverKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

extension EnvironmentValues {
    var auroraAccent: Color {
        get { self[AuroraAccentKey.self] }
        set { self[AuroraAccentKey.self] = newValue }
    }

    var isDuoCoverScreen: Bool {
        get { self[AuroraDuoCoverKey.self] }
        set { self[AuroraDuoCoverKey.self] = newValue }
    }
}

extension View {
    func auroraAccent(_ color: Color) -> some View {
        environment(\.auroraAccent, color).tint(color)
    }
}

enum AuroraFeature {
    case vehicle
    case remote
    case lights
    case dashcam
    case install
    case market
    case apps
    case tools

    var color: Color {
        switch self {
        case .vehicle, .remote, .lights, .dashcam, .install:
            return AuroraColor.brand
        case .market:
            return Color.auroraAdaptive(light: .aurora(0.180, 0.490, 0.380), dark: .aurora(0.320, 0.760, 0.580))
        case .apps:
            return Color.auroraAdaptive(light: .aurora(0.420, 0.380, 0.560), dark: .aurora(0.680, 0.620, 0.860))
        case .tools:
            return Color.auroraAdaptive(light: .aurora(0.435, 0.392, 0.333), dark: .aurora(0.725, 0.678, 0.604))
        }
    }

    var badge: [Color] {
        [color]
    }

    static func color(for destination: AppDestination) -> Color {
        feature(for: destination).color
    }

    static func feature(for destination: AppDestination) -> AuroraFeature {
        switch destination {
        case .dashboard, .vehicleInfo: return .vehicle
        case .connect, .remote: return .remote
        case .lightShow, .lightStudio: return .lights
        case .dashcam: return .dashcam
        case .installer: return .install
        case .carMarket, .wallpaper: return .market
        case .carApps: return .apps
        case .profile, .tools: return .tools
        }
    }
}

// MARK: - Chart Tokens

enum AuroraChart {
    static let grid = Color.auroraAdaptive(
        light: .aurora(0.545, 0.490, 0.404, 0.14),
        dark: .aurora(1, 0.96, 0.88, 0.10)
    )

    static let axis = Color.auroraAdaptive(
        light: .aurora(0.32, 0.29, 0.25, 0.55),
        dark: .aurora(0.92, 0.88, 0.82, 0.52)
    )

    static func area(_ tint: Color) -> LinearGradient {
        LinearGradient(
            colors: [tint.opacity(0.32), tint.opacity(0.02)],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

// MARK: - Layout Metrics, Stroke & Motion Tokens

enum AuroraMetrics {
    static let radiusXS: CGFloat = 8
    static let radiusSM: CGFloat = 12
    static let radiusMD: CGFloat = 16
    static let radiusLG: CGFloat = 20
    static let radiusXL: CGFloat = 24

    static let space2: CGFloat = 2
    static let space4: CGFloat = 4
    static let space8: CGFloat = 8
    static let space12: CGFloat = 12
    static let space16: CGFloat = 16
    static let space20: CGFloat = 20
    static let space24: CGFloat = 24

    static let pagePadding: CGFloat = 16
    static let cardPaddingCompact: CGFloat = 14
    static let cardPadding: CGFloat = 16
    static let cardPaddingHero: CGFloat = 18
    static let pageSpacingCompact: CGFloat = 16
    static let pageSpacing: CGFloat = 18
    static let sectionSpacing: CGFloat = 24
    static let itemSpacing: CGFloat = 12
    static let rowHeight: CGFloat = 48
    /// 区块标题与其下方卡片的统一间距
    static let headerToCard: CGFloat = 10
}

/// 统一整数物理像素 UI 描边线宽（0.5pt 倍数，避免 2x 屏边缘发虚）
enum AuroraStroke {
    static let hairline: CGFloat = 0.5
    static let regular: CGFloat = 1.0
    static let emphasis: CGFloat = 1.5
}

/// 全应用统一语义动效曲线
enum AuroraMotion {
    /// 状态切换、胶囊选中态
    static let snappy = Animation.spring(response: 0.26, dampingFraction: 0.78)
    /// 按钮与卡片按压回弹
    static let press = Animation.spring(response: 0.25, dampingFraction: 0.80)
    /// 展开折叠、温和数值变化
    static let gentle = Animation.easeInOut(duration: 0.20)
}

// MARK: - Surfaces

enum AuroraSurface {
    /// 页面底色：严格跟随 SwiftUI ColorScheme（确保海报导出与双模显示精准）
    static func page(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.067, green: 0.063, blue: 0.055) // #11100E
            : Color(red: 0.957, green: 0.945, blue: 0.918) // #F4F1EA
    }

    static func pageWash(_ scheme: ColorScheme) -> LinearGradient {
        LinearGradient(
            colors: [
                scheme == .dark
                    ? Color(red: 0.125, green: 0.102, blue: 0.071)
                    : Color(red: 0.985, green: 0.970, blue: 0.936),
                page(scheme)
            ],
            startPoint: .topLeading,
            endPoint: UnitPoint(x: 0.6, y: 0.7)
        )
    }

    /// 卡片面：白天纯净暖白，黑夜深炭暖灰
    static func card(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.114, green: 0.106, blue: 0.094) // #1D1B18
            : Color(red: 0.996, green: 0.992, blue: 0.984) // #FEFDFB
    }

    /// 次级内嵌暖沙块（胎压格、纯电/燃油条、未选中选项）
    static func warmTint(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.165, green: 0.153, blue: 0.133) // #2A2722
            : Color(red: 0.937, green: 0.922, blue: 0.894) // #EFEBE4
    }

    /// 香槟金高亮卡片面（首页车辆主卡、车外实况主卡、当前选中项）
    static func heroHighlight(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.157, green: 0.137, blue: 0.106) // #28231B
            : Color(red: 0.965, green: 0.941, blue: 0.898) // #F6F0E5
    }
}

// MARK: - Backdrop

struct AuroraBackdrop: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        AuroraSurface.pageWash(scheme)
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

// MARK: - Card Modifiers

struct AuroraCardModifier: ViewModifier {
    var cornerRadius: CGFloat = AuroraMetrics.radiusLG
    var accent: Bool = false

    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let strokeColor = accent ? AuroraColor.goldStroke : AuroraColor.cardStroke

        return content
            .background(shape.fill(AuroraSurface.card(colorScheme)))
            .overlay(shape.stroke(strokeColor, lineWidth: accent ? AuroraStroke.regular : AuroraStroke.hairline))
            .auroraShadow(.card)
    }
}

extension View {
    func auroraCard(
        cornerRadius: CGFloat = AuroraMetrics.radiusLG,
        accent: Bool = false
    ) -> some View {
        modifier(AuroraCardModifier(cornerRadius: cornerRadius, accent: accent))
    }

    func auroraHeroSurface(cornerRadius: CGFloat = 22) -> some View {
        modifier(AuroraHeroSurfaceModifier(cornerRadius: cornerRadius))
    }

    func auroraHeroCard(cornerRadius: CGFloat = 24, tint: Color? = nil) -> some View {
        modifier(AuroraHeroCardModifier(cornerRadius: cornerRadius, tint: tint))
    }

    func auroraListBackground() -> some View {
        scrollContentBackground(.hidden)
            .background(AuroraBackdrop())
    }

    func auroraListRow() -> some View {
        listRowBackground(AuroraListRowBackground())
    }

    func auroraField() -> some View {
        modifier(AuroraFieldModifier())
    }

    /// 适配标准 iPhone 与 iPhone Duo 外屏（含外屏右侧垂直导航轨）的统一滚动容器内边距与最大列宽
    func auroraPageContainer(topPadding: CGFloat = 14, bottomPadding: CGFloat = 24) -> some View {
        modifier(AuroraPageContainerModifier(topPadding: topPadding, bottomPadding: bottomPadding))
    }
}

private struct AuroraPageContainerModifier: ViewModifier {
    let topPadding: CGFloat
    let bottomPadding: CGFloat
    @Environment(\.isDuoCoverScreen) private var isDuoCover
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    func body(content: Content) -> some View {
        let isDuoWideInner = isDuoCover && horizontalSizeClass == .regular
        content
            .padding(.leading, isDuoWideInner ? 20 : AuroraMetrics.pagePadding)
            .padding(.trailing, isDuoCover ? 10 : AuroraMetrics.pagePadding)
            .padding(.top, isDuoCover ? max(topPadding, 18) : topPadding)
            .padding(.bottom, isDuoCover ? 18 : bottomPadding)
            .frame(maxWidth: isDuoWideInner ? 860 : 560)
            .frame(maxWidth: .infinity)
    }
}

struct AuroraFieldModifier: ViewModifier {
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return content
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(AuroraSurface.card(scheme), in: shape)
            .overlay(shape.stroke(AuroraColor.cardStroke, lineWidth: AuroraStroke.regular))
    }
}

struct AuroraHeroSurfaceModifier: ViewModifier {
    var cornerRadius: CGFloat = 22

    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let isDark = scheme == .dark

        return content
            .background(shape.fill(AuroraPalette.heroGradient))
            .overlay(shape.stroke(Color.white.opacity(isDark ? 0.10 : 0.06), lineWidth: AuroraStroke.hairline))
            .shadow(color: Color.black.opacity(isDark ? 0.0 : 0.14), radius: 16, x: 0, y: 6)
    }
}

struct AuroraListRowBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        AuroraSurface.card(scheme)
    }
}

// MARK: - Section Header

struct AuroraPageHeading: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(AuroraType.pageTitle)
                .foregroundStyle(.primary)
                .accessibilityAddTraits(.isHeader)
            Text(subtitle)
                .font(AuroraType.pageSubtitle)
                .foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct AuroraSectionHeader: View {
    @Environment(\.auroraAccent) private var accent
    let title: String
    var subtitle: String? = nil
    var trailing: String? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                heading.fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 0)
                accessory.fixedSize(horizontal: true, vertical: false)
            }

            VStack(alignment: .leading, spacing: 4) {
                heading
                accessory
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(AuroraType.sectionTitle)
                .foregroundStyle(.primary)
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var accessory: some View {
        if let actionTitle, let action {
            Button {
                AuroraHaptics.tap()
                action()
            } label: {
                HStack(spacing: 4) {
                    Text(actionTitle)
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .accessibilityHidden(true)
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(accent)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(AuroraPressStyle(scale: 0.96))
        } else if let trailing {
            Text(trailing)
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Status Pill

struct AuroraStatusPill: View {
    let text: String
    let tint: Color
    var showDot: Bool = true
    var pulsing: Bool = false
    var symbol: AuroraSymbol? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false

    var body: some View {
        HStack(spacing: 6) {
            if let symbol {
                Image(aurora: symbol)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(tint)
            } else if showDot {
                Circle()
                    .fill(tint)
                    .frame(width: 6, height: 6)
                    .overlay {
                        if pulsing && !reduceMotion {
                            Circle()
                                .stroke(tint, lineWidth: AuroraStroke.emphasis)
                                .scaleEffect(pulse ? 2.5 : 1)
                                .opacity(pulse ? 0 : 0.85)
                        }
                    }
                    .onAppear {
                        guard pulsing, !reduceMotion else { return }
                        withAnimation(.easeOut(duration: 1.6).repeatForever(autoreverses: false)) {
                            pulse = true
                        }
                    }
            }
            Text(text)
                .font(.caption.weight(.medium))
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
        .fixedSize(horizontal: true, vertical: false)
        .padding(.horizontal, 11)
        .padding(.vertical, 5)
        .background(tint.opacity(0.10), in: Capsule())
        .overlay(Capsule().stroke(tint.opacity(0.22), lineWidth: AuroraStroke.hairline))
        .animation(reduceMotion ? nil : AuroraMotion.gentle, value: text)
    }
}

// MARK: - Interaction & Buttons

struct AuroraPressStyle: ButtonStyle {
    var scale: CGFloat = 0.98
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? scale : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(reduceMotion ? nil : AuroraMotion.press, value: configuration.isPressed)
    }
}

enum AuroraButtonKind {
    case primary
    case secondary
    case ghost
    case danger
    case dangerSoft
}

enum AuroraButtonSize {
    case regular
    case compact

    var height: CGFloat { self == .regular ? 48 : 44 }
    var cornerRadius: CGFloat { self == .regular ? 24 : 18 }
    var horizontalPadding: CGFloat { self == .regular ? 20 : 14 }

    var font: Font {
        self == .regular ? .subheadline.weight(.semibold) : .caption.weight(.semibold)
    }
}

struct AuroraButtonStyle: ButtonStyle {
    var kind: AuroraButtonKind = .primary
    var size: AuroraButtonSize = .regular
    var fullWidth: Bool = true
    var onDarkSurface: Bool = false

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.auroraAccent) private var accent
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let shape = Capsule(style: .continuous)

        return configuration.label
            .font(size.font)
            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
            .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 1 : 0.82)
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(foreground)
            .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? 10 : 4)
            .frame(maxWidth: fullWidth ? CGFloat.infinity : nil)
            .frame(minHeight: size.height)
            .padding(.horizontal, fullWidth ? 16 : size.horizontalPadding)
            .background {
                switch kind {
                case .primary:
                    ZStack {
                        shape.fill(scheme == .dark ? AuroraPalette.primaryButtonDark : AuroraPalette.primaryButtonLight)
                        if !configuration.isPressed {
                            shape.fill(
                                LinearGradient(
                                    colors: [Color.white.opacity(scheme == .dark ? 0.16 : 0.05), Color.clear],
                                    startPoint: .top,
                                    endPoint: .center
                                )
                            )
                        }
                    }
                case .secondary:
                    shape.fill(onDarkSurface ? Color.white.opacity(0.14) : AuroraColor.softSecondaryPill)
                case .ghost:
                    shape.fill(Color.clear)
                case .danger:
                    shape.fill(onDarkSurface ? Color.white.opacity(0.14) : AuroraColor.dangerTint)
                case .dangerSoft:
                    shape.fill(onDarkSurface ? Color.white.opacity(0.14) : AuroraColor.dangerSoftFill)
                }
            }
            .overlay(shape.stroke(stroke, lineWidth: strokeWidth))
            .shadow(
                color: (kind == .primary && isEnabled)
                    ? Color(red: 0.45, green: 0.30, blue: 0.10).opacity(scheme == .dark ? 0.28 : 0.18)
                    : Color.clear,
                radius: 8, x: 0, y: 3
            )
            .contentShape(shape)
            .opacity(isEnabled ? 1 : 0.45)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(reduceMotion ? nil : AuroraMotion.press, value: configuration.isPressed)
    }

    private var foreground: Color {
        switch kind {
        case .primary:
            return scheme == .dark ? AuroraPalette.onGoldDarkText : Color.white
        case .secondary:
            return onDarkSurface ? Color.white : Color.primary
        case .ghost:
            return onDarkSurface ? Color.white : accent
        case .danger, .dangerSoft:
            return onDarkSurface ? Color(red: 1.0, green: 0.48, blue: 0.48) : AuroraColor.danger
        }
    }

    private var stroke: Color {
        switch kind {
        case .primary: return scheme == .dark ? Color.white.opacity(0.28) : Color.white.opacity(0.16)
        case .secondary: return onDarkSurface ? Color.white.opacity(0.18) : AuroraColor.goldStroke.opacity(0.45)
        case .ghost: return onDarkSurface ? Color.white.opacity(0.34) : AuroraColor.goldStroke
        case .danger: return onDarkSurface ? Color.white.opacity(0.24) : AuroraColor.danger.opacity(0.30)
        case .dangerSoft: return onDarkSurface ? Color.white.opacity(0.20) : AuroraColor.dangerSoftStroke
        }
    }

    private var strokeWidth: CGFloat {
        switch kind {
        case .primary: return AuroraStroke.hairline
        case .secondary: return AuroraStroke.hairline
        case .ghost, .danger: return AuroraStroke.regular
        case .dangerSoft: return AuroraStroke.hairline
        }
    }
}

// MARK: - Dense List Row & Dividers

struct AuroraInfoRow: View {
    @Environment(\.auroraAccent) private var accent
    let label: String
    let value: String
    var valueColor: Color = .primary
    var icon: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            if let icon {
                Image(systemName: icon)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(accent)
                    .frame(width: 16, alignment: .leading)
            }
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(value)
                .font(.subheadline.monospacedDigit().weight(.semibold))
                .foregroundStyle(valueColor)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 5)
        .frame(minHeight: AuroraMetrics.rowHeight)
        .accessibilityElement(children: .combine)
    }
}

struct AuroraRowDivider: View {
    var body: some View {
        Rectangle()
            .fill(AuroraColor.separator)
            .frame(height: AuroraStroke.hairline)
    }
}

// MARK: - Empty State

struct AuroraEmptyState: View {
    @Environment(\.auroraAccent) private var accent
    let icon: String
    let title: String
    var message: String? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil
    var compact: Bool = false

    var body: some View {
        VStack(spacing: compact ? 10 : 14) {
            ZStack {
                Circle()
                    .fill(AuroraColor.softIconTile)
                    .frame(width: compact ? 48 : 64, height: compact ? 48 : 64)
                    .overlay(
                        Circle()
                            .stroke(AuroraColor.goldStroke.opacity(0.32), lineWidth: AuroraStroke.hairline)
                    )
                Image(systemName: icon)
                    .symbolRenderingMode(.hierarchical)
                    .font(.system(size: compact ? 20 : 25, weight: .medium))
                    .foregroundStyle(accent)
            }
            .accessibilityHidden(true)

            VStack(spacing: 6) {
                Text(title)
                    .font(AuroraType.sectionTitle)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
                if let message {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(AuroraButtonStyle(kind: .primary, size: .compact, fullWidth: false))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, compact ? 14 : 26)
        .padding(.horizontal, 20)
    }
}

// MARK: - Hero & Grouped Cards

struct AuroraHeroCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 24
    var tint: Color? = nil

    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let isDark = scheme == .dark

        return content
            .background(
                ZStack {
                    shape.fill(AuroraSurface.card(scheme))
                    shape.fill(
                        LinearGradient(
                            colors: [
                                (tint ?? AuroraColor.brand).opacity(isDark ? 0.16 : 0.12),
                                AuroraSurface.heroHighlight(scheme).opacity(isDark ? 0.38 : 0.52),
                                Color.clear
                            ],
                            startPoint: .topTrailing,
                            endPoint: .bottomLeading
                        )
                    )
                }
            )
            .overlay(shape.strokeBorder(AuroraColor.goldStroke, lineWidth: AuroraStroke.regular))
            .auroraShadow(.card)
    }
}

struct AuroraGroupedCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0, content: content)
            .clipShape(RoundedRectangle(cornerRadius: AuroraMetrics.radiusLG, style: .continuous))
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
    }
}

struct AuroraInsetDivider: View {
    var leading: CGFloat = 66

    var body: some View {
        AuroraRowDivider()
            .padding(.leading, leading)
    }
}

struct AuroraNavRow<Trailing: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let symbol: AuroraSymbol?
    let systemImage: String
    let colors: [Color]
    let title: String
    var subtitle: String? = nil
    var showChevron: Bool = true
    var action: () -> Void
    @ViewBuilder var trailing: () -> Trailing

    init(
        symbol: AuroraSymbol,
        tint: Color = AuroraColor.brand,
        title: String,
        subtitle: String? = nil,
        showChevron: Bool = true,
        action: @escaping () -> Void,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.symbol = symbol
        self.systemImage = symbol.outline
        self.colors = [tint]
        self.title = title
        self.subtitle = subtitle
        self.showChevron = showChevron
        self.action = action
        self.trailing = trailing
    }

    init(
        systemImage: String,
        colors: [Color],
        title: String,
        subtitle: String? = nil,
        showChevron: Bool = true,
        action: @escaping () -> Void,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.symbol = nil
        self.systemImage = systemImage
        self.colors = colors
        self.title = title
        self.subtitle = subtitle
        self.showChevron = showChevron
        self.action = action
        self.trailing = trailing
    }

    var body: some View {
        Button {
            AuroraHaptics.tap()
            action()
        } label: {
            HStack(spacing: 14) {
                if let symbol {
                    AuroraGlyphTile(
                        symbol,
                        size: .s34,
                        tint: colors.last ?? AuroraColor.brand
                    )
                } else {
                    AuroraGlyphTile(
                        systemName: systemImage,
                        size: AuroraGlyphTile.Size.s34.rawValue,
                        tint: colors.last ?? AuroraColor.brand
                    )
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                            .multilineTextAlignment(.leading)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 8)

                trailing()

                if showChevron {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color(.tertiaryLabel))
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minHeight: AuroraMetrics.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(AuroraRowPressStyle())
    }
}

extension AuroraNavRow where Trailing == EmptyView {
    init(
        symbol: AuroraSymbol,
        tint: Color = AuroraColor.brand,
        title: String,
        subtitle: String? = nil,
        showChevron: Bool = true,
        action: @escaping () -> Void
    ) {
        self.init(
            symbol: symbol,
            tint: tint,
            title: title,
            subtitle: subtitle,
            showChevron: showChevron,
            action: action,
            trailing: { EmptyView() }
        )
    }

    init(
        systemImage: String,
        colors: [Color],
        title: String,
        subtitle: String? = nil,
        showChevron: Bool = true,
        action: @escaping () -> Void
    ) {
        self.init(
            systemImage: systemImage,
            colors: colors,
            title: title,
            subtitle: subtitle,
            showChevron: showChevron,
            action: action,
            trailing: { EmptyView() }
        )
    }
}

struct AuroraRowPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? AuroraColor.selectionFill.opacity(0.6) : Color.clear)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct AuroraShortcutTile: View {
    let systemImage: String
    let colors: [Color]
    let title: String
    var disabled: Bool = false
    var action: () -> Void

    var body: some View {
        Button {
            AuroraHaptics.tap()
            action()
        } label: {
            VStack(spacing: 8) {
                AuroraGlyphTile(
                    systemName: systemImage,
                    size: 48,
                    tint: colors.last ?? AuroraColor.brand,
                    disabled: disabled
                )
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(disabled ? Color.secondary : Color.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(AuroraPressStyle(scale: 0.94))
    }
}

struct AuroraMetricChip: View {
    let icon: String
    let label: String
    let value: String
    let tint: Color

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .symbolRenderingMode(.hierarchical)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(tint)
                Text(label)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            AuroraValueText(raw: value, style: .small, showsDetail: false)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(AuroraSurface.warmTint(scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: - Warm Luxury Bottom Tab Bar (4-Tab · iPhone Standard)

struct AuroraTabBar: View {
    @Binding var selection: AppDestination
    let items: [(destination: AppDestination, title: String, icon: String)]

    @Namespace private var tabNamespace
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(AuroraColor.separator)
                .frame(height: AuroraStroke.hairline)
                .ignoresSafeArea(edges: .horizontal)

            HStack(spacing: 0) {
                ForEach(items, id: \.destination) { item in
                    let active = selection == item.destination
                    Button {
                        AuroraHaptics.tap()
                        if reduceMotion {
                            selection = item.destination
                        } else {
                            withAnimation(AuroraMotion.snappy) {
                                selection = item.destination
                            }
                        }
                    } label: {
                        VStack(spacing: 3) {
                            ZStack {
                                if active {
                                    Capsule(style: .continuous)
                                        .fill(AuroraColor.selectionFill)
                                        .overlay(Capsule().strokeBorder(AuroraColor.goldStroke, lineWidth: AuroraStroke.hairline))
                                        .frame(width: 48, height: 28)
                                        .matchedGeometryEffect(id: "aurora.tab.thumb", in: tabNamespace)
                                }
                                Image(aurora: item.destination.symbol, selected: active)
                                    .symbolRenderingMode(.hierarchical)
                                    .font(.system(size: 17, weight: active ? .semibold : .medium))
                                    .foregroundStyle(active ? AuroraColor.brand : Color.secondary)
                                    .accessibilityHidden(true)
                            }
                            .frame(height: 28)

                            Text(item.title)
                                .font(.caption2.weight(active ? .semibold : .medium))
                                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                                .foregroundStyle(active ? AuroraColor.brand : Color.secondary)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .padding(.top, 5)
                        .padding(.bottom, 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(AuroraPressStyle(scale: 0.94))
                    .accessibilityLabel(item.title)
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            .padding(.horizontal, 8)
            .frame(maxWidth: 540)
            .frame(maxWidth: .infinity)
        }
        .background(
            ZStack {
                if !reduceTransparency {
                    Rectangle().fill(.ultraThinMaterial)
                }
                AuroraSurface.card(scheme).opacity(reduceTransparency ? 1 : 0.90)
            }
            .ignoresSafeArea(edges: [.bottom, .horizontal])
        )
    }
}

// MARK: - iPhone Duo (Outer Cover & Unfolded Inner) Right-Side Floating Capsule Dock

/// 专为 iPhone Duo 外屏与展开内屏右侧状态栏下方区域定制的垂直悬浮胶囊导航轨：
/// 精确与右上角系统时钟/电量圆环同轴居中；展开内屏额外在上方提供「车控与工具」快捷悬浮胶囊，随时一键直达。
struct AuroraDuoSideRail: View {
    @Binding var selection: AppDestination
    let items: [(destination: AppDestination, title: String, icon: String)]
    var quickTools: [AppDestination] = []
    var onOpenTool: ((AppDestination) -> Void)? = nil
    let railWidth: CGFloat
    let fullWidth: CGFloat
    let fullHeight: CGFloat

    @Namespace private var railNamespace
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private func capsuleSurface(_ shape: Capsule) -> some View {
        ZStack {
            if !reduceTransparency {
                shape.fill(.ultraThinMaterial)
            }
            shape.fill(AuroraSurface.card(scheme).opacity(reduceTransparency ? 1 : 0.90))
        }
        .overlay(shape.stroke(AuroraColor.goldStroke.opacity(0.45), lineWidth: AuroraStroke.hairline))
    }

    var body: some View {
        let isLandscapeInner = fullWidth > fullHeight
        let topClearance = isLandscapeInner ? max(fullHeight * 0.195, 122) : max(fullHeight * 0.245, 124)
        let dockWidth = min(56, max(48, railWidth - 14))
        let dockShape = Capsule(style: .continuous)
        let showQuickToolsPill = isLandscapeInner && !quickTools.isEmpty && onOpenTool != nil && fullHeight >= 520

        VStack(spacing: 0) {
            // Top clearance under iOS 27 system clock & battery/Wi-Fi ring (pass-through touches)
            Color.clear
                .frame(height: topClearance)
                .allowsHitTesting(false)

            // 展开内屏：右上角「车控与工具」快捷悬浮胶囊（对齐 iOS 27 双胶囊右侧栏规范）
            if showQuickToolsPill, let onOpenTool {
                VStack(spacing: 4) {
                    Button {
                        AuroraHaptics.soft()
                        onOpenTool(.remote)
                    } label: {
                        Image(aurora: .remote)
                            .symbolRenderingMode(.hierarchical)
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(.primary)
                            .frame(width: dockWidth - 8, height: 34)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(AuroraPressStyle(scale: 0.90))
                    .accessibilityLabel("车外实况")

                    Button {
                        AuroraHaptics.soft()
                        onOpenTool(.lightShow)
                    } label: {
                        Image(aurora: .lights)
                            .symbolRenderingMode(.hierarchical)
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(.primary)
                            .frame(width: dockWidth - 8, height: 34)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(AuroraPressStyle(scale: 0.90))
                    .accessibilityLabel("灯语控制")

                    Menu {
                        Section("车控与工具") {
                            ForEach(quickTools) { tool in
                                Button {
                                    AuroraHaptics.tap()
                                    onOpenTool(tool)
                                } label: {
                                    Label(tool.title, aurora: tool.symbol)
                                }
                            }
                        }
                    } label: {
                        Image(aurora: .toolsMenu)
                            .symbolRenderingMode(.hierarchical)
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(.primary)
                            .frame(width: dockWidth - 8, height: 34)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("车控与工具菜单")
                }
                .padding(.vertical, 8)
                .frame(width: dockWidth)
                .background(capsuleSurface(dockShape))
                .auroraShadow(.raised)
            }

            Spacer(minLength: 10)
                .allowsHitTesting(false)

            VStack(spacing: isLandscapeInner ? 8 : 7) {
                ForEach(items, id: \.destination) { item in
                    let active = selection == item.destination
                    Button {
                        AuroraHaptics.tap()
                        if reduceMotion {
                            selection = item.destination
                        } else {
                            withAnimation(AuroraMotion.snappy) {
                                selection = item.destination
                            }
                        }
                    } label: {
                        VStack(spacing: 3) {
                            ZStack {
                                if active {
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(AuroraColor.selectionFill)
                                        .frame(width: dockWidth - 10, height: 30)
                                        .matchedGeometryEffect(id: "aurora.duo.thumb", in: railNamespace)
                                }
                                Image(aurora: item.destination.symbol, selected: active)
                                    .symbolRenderingMode(.hierarchical)
                                    .font(.system(size: 16.5, weight: active ? .semibold : .medium))
                                    .foregroundStyle(active ? AuroraColor.brand : Color.primary.opacity(0.62))
                            }
                            .frame(height: 30)

                            Text(item.title)
                                .font(.system(size: 10, weight: active ? .semibold : .medium))
                                .dynamicTypeSize(...DynamicTypeSize.large)
                                .foregroundStyle(active ? AuroraColor.brand : Color.primary.opacity(0.62))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(width: dockWidth - 6)
                        .padding(.vertical, 5)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(AuroraPressStyle(scale: 0.92))
                    .accessibilityLabel(item.title)
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            .padding(.vertical, 14)
            .frame(width: dockWidth)
            .background(capsuleSurface(dockShape))
            .auroraShadow(.raised)

            Color.clear
                .frame(height: isLandscapeInner ? 20 : 16)
                .allowsHitTesting(false)
        }
        .frame(width: railWidth)
        .frame(maxHeight: .infinity)
    }
}

// MARK: - Unified Warm Sheet Chrome (v2.2 二级页统一暖沙顶栏 + 圆形 ✕ 关闭键)

struct AuroraSheetContainer<Content: View>: View {
    let title: String
    var onDismiss: (() -> Void)? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        NavigationStack {
            content()
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    if let onDismiss {
                        ToolbarItem(placement: .navigationBarTrailing) {
                            AuroraCircleIconButton(
                                symbol: .close,
                                accessibilityLabel: "关闭",
                                diameter: 32,
                                iconSize: 12.5,
                                action: onDismiss
                            )
                        }
                    }
                }
        }
    }
}

// MARK: - UIKit Appearance

enum AuroraAppearance {
    static func apply() {
        let warmBarBg = UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.067, green: 0.063, blue: 0.055, alpha: 0.92)
                : UIColor(red: 0.957, green: 0.945, blue: 0.918, alpha: 0.92)
        }
        let warmSeparator = UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 1.0, green: 0.96, blue: 0.88, alpha: 0.10)
                : UIColor(red: 0.545, green: 0.490, blue: 0.404, alpha: 0.14)
        }

        let nav = UINavigationBarAppearance()
        nav.configureWithDefaultBackground()
        nav.backgroundColor = warmBarBg
        nav.shadowColor = warmSeparator
        nav.titleTextAttributes = [.foregroundColor: UIColor.label]
        nav.largeTitleTextAttributes = [.foregroundColor: UIColor.label]

        let navEdge = UINavigationBarAppearance()
        navEdge.configureWithTransparentBackground()
        navEdge.shadowColor = .clear
        navEdge.titleTextAttributes = [.foregroundColor: UIColor.label]
        navEdge.largeTitleTextAttributes = [.foregroundColor: UIColor.label]

        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = navEdge
        UINavigationBar.appearance().compactAppearance = nav
    }
}
