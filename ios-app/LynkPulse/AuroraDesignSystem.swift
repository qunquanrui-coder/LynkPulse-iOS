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
    static let cyan = Color(red: 0.24, green: 0.56, blue: 0.64)
    static let electricBlue = Color(red: 0.25, green: 0.45, blue: 0.66)
    static let amber = Color(red: 0.80, green: 0.54, blue: 0.20)
    static let gold = Color(red: 0.60, green: 0.42, blue: 0.16)
    static let emerald = Color(red: 0.15, green: 0.52, blue: 0.34)
    static let violet = Color(red: 0.48, green: 0.40, blue: 0.64)
    static let magenta = Color(red: 0.76, green: 0.34, blue: 0.36)

    /// 沉浸深色面板（远程视频视口 / 暗色展示卡片）
    static let heroGradient = LinearGradient(
        colors: [
            Color(red: 0.13, green: 0.12, blue: 0.10),
            Color(red: 0.08, green: 0.07, blue: 0.06)
        ],
        startPoint: .top,
        endPoint: .bottom
    )

    static let evGradient = LinearGradient(
        colors: [Color(red: 0.65, green: 0.48, blue: 0.22), Color(red: 0.54, green: 0.38, blue: 0.15)],
        startPoint: .leading,
        endPoint: .trailing
    )

    static let fuelGradient = LinearGradient(
        colors: [Color(red: 0.15, green: 0.52, blue: 0.34), Color(red: 0.22, green: 0.64, blue: 0.43)],
        startPoint: .leading,
        endPoint: .trailing
    )

    /// 主按钮：流金暖棕
    static let buttonGradient = LinearGradient(
        colors: [Color(red: 0.60, green: 0.42, blue: 0.16), Color(red: 0.52, green: 0.36, blue: 0.13)],
        startPoint: .top,
        endPoint: .bottom
    )

    static let auroraGradient = LinearGradient(
        colors: [Color(red: 0.72, green: 0.53, blue: 0.25), Color(red: 0.56, green: 0.39, blue: 0.15)],
        startPoint: .leading,
        endPoint: .trailing
    )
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

    static let warning = Color.auroraAdaptive(
        light: .aurora(0.796, 0.478, 0.118),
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

    /// 柔和次要胶囊按钮底色（如「读取后屏版本」「解除本机绑定」）
    static let softSecondaryPill = Color.auroraAdaptive(
        light: .aurora(0.949, 0.890, 0.941),
        dark: .aurora(0.247, 0.204, 0.243)
    )

    /// 柔暖香槟描边（主车辆卡片、车外实况、当前选中项）
    static let goldStroke = Color.auroraAdaptive(
        light: .aurora(0.745, 0.635, 0.475, 0.72),
        dark: .aurora(0.831, 0.663, 0.380, 0.38)
    )

    /// 列表分隔线
    static let separator = Color.auroraAdaptive(
        light: .aurora(0.545, 0.490, 0.404, 0.14),
        dark: .aurora(1.0, 0.96, 0.88, 0.10)
    )

    /// 普通卡片柔和描边
    static let cardStroke = Color.auroraAdaptive(
        light: .aurora(0.580, 0.514, 0.416, 0.16),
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
        case .vehicle:
            return AuroraColor.brand
        case .remote:
            return Color.auroraAdaptive(light: .aurora(0.620, 0.427, 0.161), dark: .aurora(0.863, 0.686, 0.380))
        case .lights:
            return Color.auroraAdaptive(light: .aurora(0.686, 0.451, 0.157), dark: .aurora(0.910, 0.710, 0.373))
        case .dashcam:
            return Color.auroraAdaptive(light: .aurora(0.600, 0.424, 0.165), dark: .aurora(0.855, 0.675, 0.392))
        case .install:
            return Color.auroraAdaptive(light: .aurora(0.565, 0.396, 0.161), dark: .aurora(0.824, 0.655, 0.380))
        case .market:
            return Color.auroraAdaptive(light: .aurora(0.180, 0.490, 0.380), dark: .aurora(0.320, 0.760, 0.580))
        case .apps:
            return Color.auroraAdaptive(light: .aurora(0.420, 0.380, 0.560), dark: .aurora(0.680, 0.620, 0.860))
        case .tools:
            return Color.auroraAdaptive(light: .aurora(0.435, 0.392, 0.333), dark: .aurora(0.725, 0.678, 0.604))
        }
    }

    var badge: [Color] {
        switch self {
        case .vehicle:
            return [Color(red: 0.68, green: 0.50, blue: 0.24), Color(red: 0.55, green: 0.38, blue: 0.15)]
        case .remote:
            return [Color(red: 0.74, green: 0.53, blue: 0.24), Color(red: 0.58, green: 0.39, blue: 0.15)]
        case .lights:
            return [Color(red: 0.82, green: 0.58, blue: 0.25), Color(red: 0.64, green: 0.42, blue: 0.15)]
        case .dashcam:
            return [Color(red: 0.70, green: 0.48, blue: 0.22), Color(red: 0.54, green: 0.36, blue: 0.15)]
        case .install:
            return [Color(red: 0.64, green: 0.46, blue: 0.21), Color(red: 0.50, green: 0.35, blue: 0.14)]
        case .market:
            return [Color(red: 0.24, green: 0.60, blue: 0.44), Color(red: 0.15, green: 0.47, blue: 0.34)]
        case .apps:
            return [Color(red: 0.54, green: 0.48, blue: 0.72), Color(red: 0.40, green: 0.35, blue: 0.56)]
        case .tools:
            return [Color(red: 0.54, green: 0.49, blue: 0.42), Color(red: 0.40, green: 0.36, blue: 0.30)]
        }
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
        case .feedback, .profile, .tools: return .tools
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

// MARK: - Layout Metrics

enum AuroraMetrics {
    static let radiusSM: CGFloat = 12
    static let radiusMD: CGFloat = 16
    static let radiusLG: CGFloat = 20
    static let radiusXL: CGFloat = 24

    static let pagePadding: CGFloat = 16
    static let cardPadding: CGFloat = 16
    static let sectionSpacing: CGFloat = 20
    static let itemSpacing: CGFloat = 12
    static let rowHeight: CGFloat = 42
}

// MARK: - Surfaces

enum AuroraSurface {
    /// 页面底色：严格跟随 SwiftUI ColorScheme（确保海报导出与双模显示精准）
    static func page(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.067, green: 0.063, blue: 0.055) // #11100E
            : Color(red: 0.961, green: 0.953, blue: 0.933) // #F5F3EE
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
    var animated: Bool = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        AuroraSurface.page(scheme)
            .ignoresSafeArea()
    }
}

// MARK: - Card Modifiers

struct AuroraCardModifier: ViewModifier {
    var cornerRadius: CGFloat = AuroraMetrics.radiusLG
    var accent: Color? = nil
    var elevated: Bool = false

    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let strokeColor = accent != nil ? AuroraColor.goldStroke : AuroraColor.cardStroke

        return content
            .background(shape.fill(AuroraSurface.card(colorScheme)))
            .overlay(shape.stroke(strokeColor, lineWidth: accent != nil ? 1.0 : 0.6))
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0 : (elevated ? 0.06 : 0.025)),
                radius: elevated ? 14 : 6,
                x: 0,
                y: elevated ? 5 : 2
            )
    }
}

struct AuroraGlassModifier: ViewModifier {
    var cornerRadius: CGFloat = AuroraMetrics.radiusMD
    var stroke: Color = .white

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return content
            .background(shape.fill(Color.white.opacity(0.08)))
            .overlay(shape.stroke(stroke.opacity(0.08), lineWidth: 0.5))
    }
}

extension View {
    func auroraCard(
        cornerRadius: CGFloat = AuroraMetrics.radiusLG,
        accent: Color? = nil,
        elevated: Bool = false
    ) -> some View {
        modifier(AuroraCardModifier(cornerRadius: cornerRadius, accent: accent, elevated: elevated))
    }

    func auroraGlass(cornerRadius: CGFloat = AuroraMetrics.radiusMD, stroke: Color = .white) -> some View {
        modifier(AuroraGlassModifier(cornerRadius: cornerRadius, stroke: stroke))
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

    func body(content: Content) -> some View {
        content
            .padding(.leading, AuroraMetrics.pagePadding)
            .padding(.trailing, isDuoCover ? 8 : AuroraMetrics.pagePadding)
            .padding(.top, isDuoCover ? max(topPadding, 14) : topPadding)
            .padding(.bottom, isDuoCover ? 18 : bottomPadding)
            .frame(maxWidth: 560)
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
            .overlay(shape.stroke(AuroraColor.cardStroke, lineWidth: 0.8))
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
            .overlay(shape.stroke(Color.white.opacity(isDark ? 0.10 : 0.06), lineWidth: 0.5))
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

struct AuroraSectionHeader: View {
    let title: String
    var subtitle: String? = nil
    var trailing: String? = nil
    var accent: Color = AuroraColor.brand

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.primary)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            if let trailing {
                Text(trailing)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Components

/// 暖沙柔光图标方块（替代刺眼高饱和渐变，保持全部调用点兼容）
struct AuroraIconBadge: View {
    let systemImage: String
    let colors: [Color]
    var size: CGFloat = 40
    var cornerRadius: CGFloat = 12

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
        let tint = colors.last ?? AuroraColor.brand

        Image(systemName: systemImage)
            .font(.system(size: size * 0.43, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(shape.fill(AuroraColor.softIconTile))
            .overlay(shape.stroke(AuroraColor.goldStroke.opacity(0.28), lineWidth: 0.6))
    }
}

/// 柔暖方形图标（带细腻微金描边，支持传入自定义前景色）
struct WarmIconTile: View {
    let systemImage: String
    var tint: Color = AuroraColor.brand
    var size: CGFloat = 42

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
        Image(systemName: systemImage)
            .font(.system(size: size * 0.42, weight: .medium))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(shape.fill(AuroraColor.softIconTile))
            .overlay(shape.stroke(AuroraColor.goldStroke.opacity(0.32), lineWidth: 0.6))
    }
}

struct AuroraStatusPill: View {
    let text: String
    let tint: Color
    var showDot: Bool = true
    var darkSurface: Bool = false
    var pulsing: Bool = false

    @Environment(\.colorScheme) private var scheme
    @State private var pulse = false

    var body: some View {
        HStack(spacing: 6) {
            if showDot {
                Circle()
                    .fill(tint)
                    .frame(width: 6, height: 6)
                    .overlay {
                        if pulsing {
                            Circle()
                                .stroke(tint, lineWidth: 1.5)
                                .scaleEffect(pulse ? 2.5 : 1)
                                .opacity(pulse ? 0 : 0.85)
                        }
                    }
                    .onAppear {
                        guard pulsing else { return }
                        withAnimation(.easeOut(duration: 1.6).repeatForever(autoreverses: false)) {
                            pulse = true
                        }
                    }
            }
            Text(text)
                .font(.caption.weight(.medium))
                .foregroundStyle(darkSurface ? Color.white : Color.primary)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 5)
        .background(
            darkSurface ? tint.opacity(0.28) : AuroraSurface.card(scheme),
            in: Capsule()
        )
        .overlay(
            Capsule()
                .stroke(darkSurface ? tint.opacity(0.32) : AuroraColor.cardStroke, lineWidth: 0.7)
        )
    }
}

struct AuroraLightbarAccent: View {
    var animated: Bool = true

    var body: some View {
        Capsule()
            .fill(AuroraColor.separator)
            .frame(height: 1)
    }
}

// MARK: - Interaction & Buttons

struct AuroraPressStyle: ButtonStyle {
    var scale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(.spring(response: 0.26, dampingFraction: 0.76), value: configuration.isPressed)
    }
}

enum AuroraButtonKind {
    case primary
    case secondary
    case ghost
    case danger
}

enum AuroraButtonSize {
    case regular
    case compact

    var height: CGFloat { self == .regular ? 48 : 36 }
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

    func makeBody(configuration: Configuration) -> some View {
        let shape = Capsule(style: .continuous)

        return configuration.label
            .font(size.font)
            .lineLimit(1)
            .minimumScaleFactor(0.82)
            .foregroundStyle(foreground)
            .frame(maxWidth: fullWidth ? CGFloat.infinity : nil)
            .frame(height: size.height)
            .padding(.horizontal, fullWidth ? 16 : size.horizontalPadding)
            .background {
                switch kind {
                case .primary:
                    shape.fill(accent)
                case .secondary:
                    shape.fill(onDarkSurface ? Color.white.opacity(0.14) : AuroraSurface.warmTint(scheme))
                case .ghost:
                    shape.fill(Color.clear)
                case .danger:
                    shape.fill(onDarkSurface ? Color.white.opacity(0.14) : AuroraColor.dangerTint)
                }
            }
            .overlay(shape.stroke(stroke, lineWidth: kind == .ghost ? 1 : 0))
            .contentShape(shape)
            .opacity(isEnabled ? 1 : 0.45)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.26, dampingFraction: 0.76), value: configuration.isPressed)
    }

    private var foreground: Color {
        switch kind {
        case .primary: return Color.white
        case .secondary:
            return onDarkSurface ? Color.white : Color.primary
        case .ghost:
            return onDarkSurface ? Color.white : accent
        case .danger:
            return onDarkSurface ? Color(red: 1.0, green: 0.48, blue: 0.48) : AuroraColor.danger
        }
    }

    private var stroke: Color {
        switch kind {
        case .primary, .secondary: return Color.clear
        case .ghost: return onDarkSurface ? Color.white.opacity(0.34) : AuroraColor.goldStroke
        case .danger: return onDarkSurface ? Color.white.opacity(0.20) : AuroraColor.danger.opacity(0.28)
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
    }
}

struct AuroraRowDivider: View {
    var body: some View {
        Rectangle()
            .fill(AuroraColor.separator)
            .frame(height: 0.7)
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
                Image(systemName: icon)
                    .font(.system(size: compact ? 20 : 25, weight: .medium))
                    .foregroundStyle(accent)
            }

            VStack(spacing: 6) {
                Text(title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.primary)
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
                                AuroraSurface.heroHighlight(scheme).opacity(isDark ? 0.65 : 0.85),
                                AuroraSurface.card(scheme).opacity(0.0)
                            ],
                            startPoint: .topTrailing,
                            endPoint: .bottomLeading
                        )
                    )
                }
            )
            .overlay(shape.stroke(AuroraColor.goldStroke, lineWidth: 1.0))
            .shadow(color: Color.black.opacity(isDark ? 0 : 0.04), radius: 12, x: 0, y: 4)
    }
}

struct AuroraGroupedCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0, content: content)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
    }
}

struct AuroraInsetDivider: View {
    var leading: CGFloat = 62

    var body: some View {
        AuroraRowDivider()
            .padding(.leading, leading)
    }
}

struct AuroraNavRow<Trailing: View>: View {
    let systemImage: String
    let colors: [Color]
    let title: String
    var subtitle: String? = nil
    var showChevron: Bool = true
    var action: () -> Void
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            HStack(spacing: 12) {
                AuroraIconBadge(systemImage: systemImage, colors: colors, size: 38)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                }

                Spacer(minLength: 8)

                trailing()

                if showChevron {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color(.tertiaryLabel))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(AuroraRowPressStyle())
    }
}

extension AuroraNavRow where Trailing == EmptyView {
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
            .background(configuration.isPressed ? AuroraColor.brandTint : Color.clear)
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
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            VStack(spacing: 8) {
                AuroraIconBadge(systemImage: systemImage, colors: colors, size: 48)
                    .opacity(disabled ? 0.45 : 1)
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
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(tint)
                Text(label)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Text(value)
                .font(.system(.subheadline, design: .rounded).monospacedDigit().weight(.bold))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(AuroraSurface.warmTint(scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: - Warm Luxury Bottom Tab Bar (5-Tab · iPhone & iPhone Duo Cover Safe)

struct AuroraTabBar: View {
    @Binding var selection: AppDestination
    let items: [(destination: AppDestination, title: String, icon: String)]

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(AuroraColor.separator)
                .frame(height: 0.6)
                .ignoresSafeArea(edges: .horizontal)

            HStack(spacing: 0) {
                ForEach(items, id: \.destination) { item in
                    let active = selection == item.destination
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        withAnimation(.easeInOut(duration: 0.16)) {
                            selection = item.destination
                        }
                    } label: {
                        VStack(spacing: 3) {
                            ZStack {
                                if active {
                                    Capsule()
                                        .fill(AuroraColor.brandTint)
                                        .frame(width: 42, height: 26)
                                }
                                Image(systemName: item.icon)
                                    .font(.system(size: 17, weight: active ? .semibold : .regular))
                                    .foregroundStyle(active ? AuroraColor.brand : Color.secondary)
                            }
                            .frame(height: 26)

                            Text(item.title)
                                .font(.system(size: 10, weight: active ? .semibold : .medium))
                                .foregroundStyle(active ? AuroraColor.brand : Color.secondary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 5)
                        .padding(.bottom, 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(AuroraPressStyle(scale: 0.94))
                }
            }
            .padding(.horizontal, 8)
            .frame(maxWidth: 540)
            .frame(maxWidth: .infinity)
        }
        .background(
            AuroraSurface.card(scheme)
                .ignoresSafeArea(edges: [.bottom, .horizontal])
        )
    }
}

// MARK: - iPhone Duo Outer Cover Screen Right-Side Vertical Navigation Rail

/// 专为 iPhone Duo 折叠外屏右侧状态栏下方区域定制的垂直胶囊导航轨：
/// 精确与顶部时钟/电量圆环同轴居中，释放左侧主画布 100% 纵向高度。
struct AuroraDuoSideRail: View {
    @Binding var selection: AppDestination
    let items: [(destination: AppDestination, title: String, icon: String)]
    let railWidth: CGFloat
    let fullHeight: CGFloat

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let topClearance = max(fullHeight * 0.245, 124)
        let dockWidth = min(56, max(46, railWidth - 12))
        let dockShape = RoundedRectangle(cornerRadius: dockWidth * 0.44, style: .continuous)

        VStack(spacing: 0) {
            // Top clearance under iOS 27 system clock & battery/Wi-Fi ring (pass-through touches)
            Color.clear
                .frame(height: topClearance)
                .allowsHitTesting(false)

            Spacer(minLength: 6)

            VStack(spacing: 4) {
                ForEach(items, id: \.destination) { item in
                    let active = selection == item.destination
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        withAnimation(.spring(response: 0.26, dampingFraction: 0.78)) {
                            selection = item.destination
                        }
                    } label: {
                        VStack(spacing: 2) {
                            ZStack {
                                if active {
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .fill(AuroraSurface.heroHighlight(scheme))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                                .stroke(AuroraColor.goldStroke, lineWidth: 0.9)
                                        )
                                        .frame(width: dockWidth - 8, height: 28)
                                }
                                Image(systemName: item.icon)
                                    .font(.system(size: 16, weight: active ? .semibold : .regular))
                                    .foregroundStyle(active ? AuroraColor.brand : Color.secondary)
                            }
                            .frame(height: 28)

                            Text(item.title)
                                .font(.system(size: 9.5, weight: active ? .semibold : .medium))
                                .foregroundStyle(active ? AuroraColor.brand : Color.secondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(width: dockWidth - 6)
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(AuroraPressStyle(scale: 0.92))
                }
            }
            .padding(.vertical, 8)
            .frame(width: dockWidth)
            .background(dockShape.fill(AuroraSurface.card(scheme)))
            .overlay(dockShape.stroke(AuroraColor.goldStroke.opacity(0.60), lineWidth: 0.8))
            .shadow(
                color: Color.black.opacity(scheme == .dark ? 0.28 : 0.06),
                radius: 12,
                x: 0,
                y: 4
            )

            Spacer(minLength: 14)
        }
        .frame(width: railWidth, height: fullHeight)
    }
}

// MARK: - UIKit Appearance

enum AuroraAppearance {
    static func apply() {
        let nav = UINavigationBarAppearance()
        nav.configureWithDefaultBackground()
        nav.titleTextAttributes = [.foregroundColor: UIColor.label]
        nav.largeTitleTextAttributes = [.foregroundColor: UIColor.label]

        let navEdge = UINavigationBarAppearance()
        navEdge.configureWithTransparentBackground()
        navEdge.titleTextAttributes = [.foregroundColor: UIColor.label]
        navEdge.largeTitleTextAttributes = [.foregroundColor: UIColor.label]

        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = navEdge
        UINavigationBar.appearance().compactAppearance = nav
    }
}
