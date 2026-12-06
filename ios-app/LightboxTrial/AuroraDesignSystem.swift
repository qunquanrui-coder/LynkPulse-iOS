import SwiftUI
import UIKit

// MARK: - 领驭 900 (LynkPulse) · Apple Native Design System v5
//
// 「苹果原生质感」设计语言（类型名保持 Aurora* 以兼容全部调用点）：
//   · 系统分组背景 + 纯色卡片，去掉光晕 / 渐变描边 / 彩色投影
//   · 系统色板（Blue / Teal / Green / Orange / Indigo / Pink），自动适配深浅模式
//   · 连续圆角、发丝描边、克制的阴影，原生导航栏与标签栏
//   · Hero 区域为石墨色面板（类似 Wallet / 健身卡片），保持白字可读

// MARK: - Color Palette

enum AuroraPalette {
    // 命名沿用旧版，取值换成 Apple 系统色（深色模式下的值）
    static let cyan = Color(red: 0.19, green: 0.69, blue: 0.78)          // systemTeal
    static let electricBlue = Color(red: 0.04, green: 0.52, blue: 1.00)  // systemBlue
    static let amber = Color(red: 1.00, green: 0.62, blue: 0.04)         // systemOrange
    static let gold = Color(red: 1.00, green: 0.80, blue: 0.00)          // systemYellow
    static let emerald = Color(red: 0.19, green: 0.82, blue: 0.35)       // systemGreen
    static let violet = Color(red: 0.37, green: 0.36, blue: 0.90)        // systemIndigo
    static let magenta = Color(red: 1.00, green: 0.22, blue: 0.37)       // systemPink

    /// Hero 石墨渐变底
    static let heroGradient = LinearGradient(
        colors: [
            Color(red: 0.15, green: 0.16, blue: 0.19),
            Color(red: 0.08, green: 0.09, blue: 0.11)
        ],
        startPoint: .top,
        endPoint: .bottom
    )

    static let evGradient = LinearGradient(
        colors: [cyan, electricBlue],
        startPoint: .leading,
        endPoint: .trailing
    )

    static let fuelGradient = LinearGradient(
        colors: [amber, gold],
        startPoint: .leading,
        endPoint: .trailing
    )

    /// 主按钮：系统蓝，仅有极轻的纵向明暗
    static let buttonGradient = LinearGradient(
        colors: [Color(red: 0.07, green: 0.53, blue: 1.00), Color(red: 0.00, green: 0.46, blue: 0.96)],
        startPoint: .top,
        endPoint: .bottom
    )

    /// 强调渐变（进度条等少量场景）
    static let auroraGradient = LinearGradient(
        colors: [cyan, electricBlue],
        startPoint: .leading,
        endPoint: .trailing
    )
}

// MARK: - Semantic Colors (浅 / 深双模 · v3)

extension Color {
    /// 随系统外观自动切换的动态色：同一符号在浅色 / 深色下取不同值。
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

/// 语义色层：`AuroraPalette` 是「颜料」（高饱和，用于渐变 / 光效 / 深色面），
/// `AuroraColor` 是「可读色」（按背景自动调整明度，用于文字 / 图标 / 线框）。
/// 浅色模式下品牌青加深到 #08807A，对白底 4.8:1，满足 WCAG AA 正文要求。
enum AuroraColor {
    /// 文字 / 图标可读的品牌青
    static let brand = Color.auroraAdaptive(
        light: .aurora(0.000, 0.478, 1.000),
        dark: .aurora(0.039, 0.518, 1.000)
    )

    /// 高饱和品牌青：只用于渐变、光效、深色面，**不要**用于浅底文字
    static let brandVivid = AuroraPalette.electricBlue

    static let success = Color.auroraAdaptive(
        light: .aurora(0.204, 0.780, 0.349),
        dark: .aurora(0.188, 0.820, 0.345)
    )

    static let warning = Color.auroraAdaptive(
        light: .aurora(1.000, 0.584, 0.000),
        dark: .aurora(1.000, 0.624, 0.039)
    )

    static let danger = Color.auroraAdaptive(
        light: .aurora(1.000, 0.231, 0.188),
        dark: .aurora(1.000, 0.271, 0.227)
    )

    /// 品牌色浅底（次要按钮 / 标签 / 选中底）
    static let brandTint = Color.auroraAdaptive(
        light: .aurora(0.000, 0.478, 1.000, 0.10),
        dark: .aurora(0.039, 0.518, 1.000, 0.20)
    )

    static let successTint = Color.auroraAdaptive(
        light: .aurora(0.204, 0.780, 0.349, 0.12),
        dark: .aurora(0.188, 0.820, 0.345, 0.20)
    )

    static let warningTint = Color.auroraAdaptive(
        light: .aurora(1.000, 0.584, 0.000, 0.12),
        dark: .aurora(1.000, 0.624, 0.039, 0.20)
    )

    static let dangerTint = Color.auroraAdaptive(
        light: .aurora(1.000, 0.231, 0.188, 0.10),
        dark: .aurora(1.000, 0.271, 0.227, 0.18)
    )

    /// 列表分隔线
    static let separator = Color.auroraAdaptive(
        light: .aurora(0, 0, 0, 0.08),
        dark: .aurora(1, 1, 1, 0.10)
    )

    /// 卡片中性描边：浅色模式下白卡需要它才不融进背景
    static let cardStroke = Color.auroraAdaptive(
        light: .aurora(0, 0, 0, 0.07),
        dark: .aurora(1, 1, 1, 0.09)
    )
}

// MARK: - Feature Accent (多彩：每个功能一个标志色)

private struct AuroraAccentKey: EnvironmentKey {
    static let defaultValue: Color = AuroraColor.brand
}

extension EnvironmentValues {
    /// 当前页面的强调色。主按钮、次按钮、Hero 淡染、链接都会读取它。
    var auroraAccent: Color {
        get { self[AuroraAccentKey.self] }
        set { self[AuroraAccentKey.self] = newValue }
    }
}

extension View {
    /// 给整个页面指定强调色（同时设置系统 tint，导航栏按钮 / 开关 / 链接一并跟随）。
    func auroraAccent(_ color: Color) -> some View {
        environment(\.auroraAccent, color).tint(color)
    }
}

/// 功能标志色：像「健康 / 健身 / 家庭」App 那样，每个功能一个主题色，整体不再是一片蓝。
enum AuroraFeature {
    case vehicle      // 车辆信息 / 首页      绿
    case remote       // 远程查看 / 喊话      橙
    case lights       // 灯语 / 灯语工作室     紫粉
    case dashcam      // 行车记录仪           红
    case install      // 车机安装 / ADB        蓝
    case market       // 车机应用市场          青
    case apps         // 车机应用管理          靛
    case tools        // 工具与日志            石墨灰

    /// 主题色（经浅/深双模对比度校准，兼顾白底文字可读性与实心按钮白字对比度）
    var color: Color {
        switch self {
        case .vehicle:
            return Color.auroraAdaptive(light: .aurora(0.10, 0.66, 0.34), dark: .aurora(0.19, 0.82, 0.35))
        case .remote:
            return Color.auroraAdaptive(light: .aurora(0.90, 0.45, 0.02), dark: .aurora(1.00, 0.62, 0.04))
        case .lights:
            return Color.auroraAdaptive(light: .aurora(0.86, 0.18, 0.46), dark: .aurora(1.00, 0.34, 0.60))
        case .dashcam:
            return Color.auroraAdaptive(light: .aurora(0.86, 0.20, 0.23), dark: .aurora(1.00, 0.32, 0.35))
        case .install:
            return Color.auroraAdaptive(light: .aurora(0.00, 0.47, 0.98), dark: .aurora(0.08, 0.54, 1.00))
        case .market:
            return Color.auroraAdaptive(light: .aurora(0.04, 0.56, 0.67), dark: .aurora(0.24, 0.78, 0.88))
        case .apps:
            return Color.auroraAdaptive(light: .aurora(0.34, 0.33, 0.84), dark: .aurora(0.47, 0.46, 0.97))
        case .tools:
            return Color.auroraAdaptive(light: .aurora(0.31, 0.36, 0.44), dark: .aurora(0.58, 0.63, 0.72))
        }
    }

    /// 图标徽章用的双色渐变（浅 → 深）
    var badge: [Color] {
        switch self {
        case .vehicle: return [Color(red: 0.30, green: 0.85, blue: 0.39), Color(red: 0.13, green: 0.70, blue: 0.40)]
        case .remote: return [Color(red: 1.00, green: 0.70, blue: 0.20), Color(red: 1.00, green: 0.48, blue: 0.10)]
        case .lights: return [Color(red: 1.00, green: 0.42, blue: 0.62), Color(red: 0.75, green: 0.35, blue: 0.95)]
        case .dashcam: return [Color(red: 1.00, green: 0.42, blue: 0.40), Color(red: 0.93, green: 0.20, blue: 0.30)]
        case .install: return [Color(red: 0.35, green: 0.68, blue: 1.00), Color(red: 0.10, green: 0.45, blue: 0.98)]
        case .market: return [Color(red: 0.35, green: 0.85, blue: 0.90), Color(red: 0.10, green: 0.65, blue: 0.80)]
        case .apps: return [Color(red: 0.55, green: 0.55, blue: 1.00), Color(red: 0.35, green: 0.30, blue: 0.88)]
        case .tools: return [Color(red: 0.62, green: 0.65, blue: 0.72), Color(red: 0.40, green: 0.43, blue: 0.50)]
        }
    }

    static func color(for destination: AppDestination) -> Color {
        feature(for: destination).color
    }

    static func feature(for destination: AppDestination) -> AuroraFeature {
        switch destination {
        case .dashboard, .vehicleInfo: return .vehicle
        case .installer: return .install
        case .carMarket: return .market
        case .carApps: return .apps
        case .dashcam: return .dashcam
        case .remote: return .remote
        case .lightStudio: return .lights
        case .tools: return .tools
        }
    }
}

// MARK: - Chart Tokens

enum AuroraChart {
    static let grid = Color.auroraAdaptive(
        light: .aurora(0, 0, 0, 0.07),
        dark: .aurora(1, 1, 1, 0.10)
    )

    static let axis = Color.auroraAdaptive(
        light: .aurora(0, 0, 0, 0.42),
        dark: .aurora(1, 1, 1, 0.48)
    )

    static func area(_ tint: Color) -> LinearGradient {
        LinearGradient(
            colors: [tint.opacity(0.34), tint.opacity(0.02)],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

// MARK: - Layout Metrics

enum AuroraMetrics {
    static let radiusSM: CGFloat = 10
    static let radiusMD: CGFloat = 14
    static let radiusLG: CGFloat = 16
    static let radiusXL: CGFloat = 22

    static let pagePadding: CGFloat = 16
    static let cardPadding: CGFloat = 14
    static let sectionSpacing: CGFloat = 18
    static let itemSpacing: CGFloat = 12

    /// 列表行高：v2 的 44pt 信息密度偏低，v3 收到 40pt
    static let rowHeight: CGFloat = 40
}

// MARK: - Surfaces

enum AuroraSurface {
    /// 页面底色：严格跟随 SwiftUI ColorScheme（确保 ImageRenderer 跨深浅模式导出时底色准确）
    static func page(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.000, green: 0.000, blue: 0.000)
            : Color(red: 0.949, green: 0.949, blue: 0.969)
    }

    /// 卡片面：浅色纯白、深色系统二级暗灰 (#1C1C1E)
    static func card(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.110, green: 0.110, blue: 0.118)
            : Color.white
    }
}

// MARK: - Backdrop

/// 页面背景：原生分组底色（保留类型名与 `animated` 参数以兼容调用点）。
struct AuroraBackdrop: View {
    var animated: Bool = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        AuroraSurface.page(scheme)
            .ignoresSafeArea()
    }
}

// MARK: - Card

struct AuroraCardModifier: ViewModifier {
    var cornerRadius: CGFloat = AuroraMetrics.radiusLG
    var accent: Color? = nil
    var elevated: Bool = false

    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        return content
            .background(shape.fill(AuroraSurface.card(colorScheme)))
            .overlay(shape.stroke(AuroraColor.cardStroke, lineWidth: 0.5))
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0 : (elevated ? 0.10 : 0.05)),
                radius: elevated ? 14 : 6,
                x: 0,
                y: elevated ? 6 : 2
            )
    }
}

/// 深色面上的内嵌面板（Hero 卡片内部使用）
struct AuroraGlassModifier: ViewModifier {
    var cornerRadius: CGFloat = AuroraMetrics.radiusMD
    var stroke: Color = .white

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return content
            .background(shape.fill(Color.white.opacity(0.08)))
            .overlay(shape.stroke(stroke.opacity(0.06), lineWidth: 0.5))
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

    /// 座舱 Hero 深色面。
    /// 深色模式靠青色光晕融入暗夜底；浅色模式额外加一层黑色投影 + 更强光晕，
    /// 让这块「座舱屏」在浅色页面上是**浮起来**的，而不是一块突兀的黑块。
    func auroraHeroSurface(cornerRadius: CGFloat = 22) -> some View {
        modifier(AuroraHeroSurfaceModifier(cornerRadius: cornerRadius))
    }

    /// v5 明亮 Hero 卡片：随系统深浅自适应（卡片面 + 品牌色淡染），文字请用 .primary / .secondary，
    /// **不要**再写死 .white。需要沉浸式深色面（视频 / 远程画面）时才用 `auroraHeroSurface`。
    func auroraHeroCard(cornerRadius: CGFloat = 26, tint: Color? = nil) -> some View {
        modifier(AuroraHeroCardModifier(cornerRadius: cornerRadius, tint: tint))
    }

    /// Form / List 容器：隐藏系统底色，透出极光氛围背景
    func auroraListBackground() -> some View {
        scrollContentBackground(.hidden)
            .background(AuroraBackdrop())
    }

    /// Form / List Section 单元格：深色下采用半透明极光玻璃底面，与极光卡片视觉统一
    func auroraListRow() -> some View {
        listRowBackground(AuroraListRowBackground())
    }

    /// 输入框：卡片面色 + 1px 描边。
    /// v2 直接用系统 `tertiarySystemGroupedBackground`，浅色模式下看起来像「禁用态」。
    func auroraField() -> some View {
        modifier(AuroraFieldModifier())
    }
}

struct AuroraFieldModifier: ViewModifier {
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        return content
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(AuroraSurface.card(scheme), in: shape)
            .overlay(shape.stroke(AuroraColor.cardStroke, lineWidth: 0.5))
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
            .shadow(color: Color.black.opacity(isDark ? 0.0 : 0.16), radius: 18, x: 0, y: 8)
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
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.title3.weight(.semibold))
                if let subtitle {
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            if let trailing {
                Text(trailing)
                    .font(.caption2.weight(.semibold))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Components

struct AuroraIconBadge: View {
    let systemImage: String
    let colors: [Color]
    var size: CGFloat = 40
    var cornerRadius: CGFloat = 12

    var body: some View {
        // 与系统 App 图标一致的圆角比例，纯色微渐变，无描边 / 发光
        let shape = RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)

        Image(systemName: systemImage)
            .font(.system(size: size * 0.46, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(
                shape.fill(
                    LinearGradient(
                        colors: [(colors.first ?? .blue), (colors.last ?? .blue).opacity(0.88)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            )
    }
}

struct AuroraStatusPill: View {
    let text: String
    let tint: Color
    var showDot: Bool = true
    var darkSurface: Bool = false
    var pulsing: Bool = false

    @State private var pulse = false

    var body: some View {
        HStack(spacing: 5) {
            if showDot {
                Circle()
                    .fill(tint)
                    .frame(width: 6, height: 6)
                    .overlay {
                        if pulsing {
                            Circle()
                                .stroke(tint, lineWidth: 1.5)
                                .scaleEffect(pulse ? 2.6 : 1)
                                .opacity(pulse ? 0 : 0.9)
                        }
                    }
                                        .onAppear {
                        guard pulsing else { return }
                        withAnimation(.easeOut(duration: 1.5).repeatForever(autoreverses: false)) {
                            pulse = true
                        }
                    }
            }
            Text(text)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(darkSurface ? Color.white : tint)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(
            (darkSurface ? tint.opacity(0.28) : tint.opacity(0.14)),
            in: Capsule()
        )
        .overlay(
            Capsule()
                .stroke(tint.opacity(darkSurface ? 0.30 : 0.0), lineWidth: 0.5)
        )
    }
}

/// Signature slim luminous horizon lightbar inspired by Lynk & Co 900 exterior LED signature.
/// v2：新增一道周期性扫过的流光，呼应车外灯带点亮效果。
struct AuroraLightbarAccent: View {
    var animated: Bool = true

    var body: some View {
        // 原生风格：一条细分隔线，不再流光
        Capsule()
            .fill(Color.white.opacity(0.14))
            .frame(height: 1)
    }
}

// MARK: - Interaction

/// 统一的按压回弹手感（卡片 / 图标按钮通用）
struct AuroraPressStyle: ButtonStyle {
    var scale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

// MARK: - Button Hierarchy (v3)

/// 按钮层级：解决 v2「主次按钮都是青色系、权重不分」的问题。
///   · primary   渐变实心 + 白字 —— 每屏只应有一个
///   · secondary 浅色底 + 深品牌字 —— 并列的次要操作
///   · ghost     透明底 + 描边 —— 卡片内联操作
///   · danger    浅红底 + 红字 —— 断开 / 删除
enum AuroraButtonKind {
    case primary
    case secondary
    case ghost
    case danger
}

enum AuroraButtonSize {
    case regular
    case compact

    var height: CGFloat { self == .regular ? 50 : 38 }
    var cornerRadius: CGFloat { self == .regular ? 14 : 10 }
    var horizontalPadding: CGFloat { self == .regular ? 18 : 14 }

    var font: Font {
        self == .regular ? .subheadline.weight(.semibold) : .caption.weight(.semibold)
    }
}

struct AuroraButtonStyle: ButtonStyle {
    var kind: AuroraButtonKind = .primary
    var size: AuroraButtonSize = .regular
    var fullWidth: Bool = true
    /// 放在深色 Hero 面内时置 true：次要/危险按钮改用白字 + 半透明白底，
    /// 否则浅色模式下的深品牌色会糊在深色面上。
    var onDarkSurface: Bool = false

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.auroraAccent) private var accent

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: size.cornerRadius, style: .continuous)

        return configuration.label
            .font(size.font)
            .lineLimit(1)
            .minimumScaleFactor(0.82)
            .foregroundStyle(foreground)
            .frame(maxWidth: fullWidth ? CGFloat.infinity : nil)
            .frame(height: size.height)
            .padding(.horizontal, fullWidth ? 12 : size.horizontalPadding)
            .background {
                switch kind {
                case .primary:
                    shape
                        .fill(LinearGradient(colors: [accent, accent.opacity(0.84)], startPoint: .top, endPoint: .bottom))
                case .secondary:
                    shape.fill(onDarkSurface ? Color.white.opacity(0.14) : accent.opacity(0.13))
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
            .animation(.spring(response: 0.28, dampingFraction: 0.72), value: configuration.isPressed)
    }

    private var foreground: Color {
        switch kind {
        case .primary: return .white
        case .secondary, .ghost:
            return onDarkSurface ? Color.white : accent
        case .danger:
            return onDarkSurface ? Color(red: 1.0, green: 0.48, blue: 0.48) : AuroraColor.danger
        }
    }

    private var stroke: Color {
        switch kind {
        case .primary: return .clear
        case .secondary: return .clear
        case .ghost: return onDarkSurface ? Color.white.opacity(0.34) : accent.opacity(0.45)
        case .danger: return onDarkSurface ? Color.white.opacity(0.20) : AuroraColor.danger.opacity(0.32)
        }
    }

    private var shadowColor: Color {
        kind == .primary ? AuroraPalette.cyan.opacity(0.30) : Color.clear
    }
}

// MARK: - Dense List Row (v3)

/// 统一的「标签 — 值」行：行高收到 40pt，值列右对齐，避免 v2 列表卡过高、信息密度低。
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
                .font(.subheadline.monospacedDigit().weight(.medium))
                .foregroundStyle(valueColor)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 4)
        .frame(minHeight: AuroraMetrics.rowHeight)
    }
}

/// 列表行之间的分隔线（比系统 Divider 更克制，深浅模式自动适配）
struct AuroraRowDivider: View {
    var body: some View {
        Rectangle()
            .fill(AuroraColor.separator)
            .frame(height: 1)
    }
}

// MARK: - Empty State (v3)

/// 空态占位：图标徽章 + 标题 + 说明 + 可选操作。
/// 用于「未连接 / 无数据 / 无收藏」等场景，避免出现整屏空白。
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
                    .fill(accent.opacity(0.13))
                    .frame(width: compact ? 48 : 68, height: compact ? 48 : 68)
                Image(systemName: icon)
                    .font(.system(size: compact ? 20 : 26, weight: .semibold))
                    .foregroundStyle(accent)
            }

            VStack(spacing: 6) {
                Text(title)
                    .font(.subheadline.weight(.bold))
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
                    .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact, fullWidth: false))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, compact ? 14 : 26)
        .padding(.horizontal, 20)
    }
}

// MARK: - v5 Fresh Components

struct AuroraHeroCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 26
    var tint: Color? = nil

    @Environment(\.colorScheme) private var scheme
    @Environment(\.auroraAccent) private var accent

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let isDark = scheme == .dark
        let tint = tint ?? accent

        return content
            .background(
                ZStack {
                    shape.fill(AuroraSurface.card(scheme))
                    shape.fill(
                        LinearGradient(
                            colors: [tint.opacity(isDark ? 0.24 : 0.16), tint.opacity(0.0)],
                            startPoint: .topTrailing,
                            endPoint: .center
                        )
                    )
                }
            )
            .overlay(shape.stroke(AuroraColor.cardStroke, lineWidth: 0.5))
            .shadow(color: Color.black.opacity(isDark ? 0 : 0.07), radius: 16, x: 0, y: 6)
    }
}

/// 设置 App 风格的分组容器。行之间请手动放 `AuroraInsetDivider()`。
/// 用法：`AuroraGroupedCard { AuroraNavRow(...); AuroraInsetDivider(); AuroraNavRow(...) }`
struct AuroraGroupedCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0, content: content)
            .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
    }
}

/// 与图标对齐的缩进分隔线（左缩进避开图标列）
struct AuroraInsetDivider: View {
    var leading: CGFloat = 60

    var body: some View {
        AuroraRowDivider()
            .padding(.leading, leading)
    }
}

/// 分组卡片内的导航行：彩色图标 + 标题 / 副标题 + 尾部内容 + 箭头。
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
                AuroraIconBadge(systemImage: systemImage, colors: colors, size: 34)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if let subtitle {
                        Text(subtitle)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                }

                Spacer(minLength: 8)

                trailing()

                if showChevron {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color(.tertiaryLabel))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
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

/// 行按压：仅底色高亮（像系统列表），不缩放。
struct AuroraRowPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? Color(.systemFill) : Color.clear)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// 圆形 / 圆角方块快捷入口（类似主屏幕图标 + 下方标签）。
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
                AuroraIconBadge(systemImage: systemImage, colors: colors, size: 56)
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
        .buttonStyle(AuroraPressStyle(scale: 0.93))
    }
}

/// 数据小格：图标 + 标签 + 数值（Hero 卡片内、列表内通用，自适应深浅）。
struct AuroraMetricChip: View {
    let icon: String
    let label: String
    let value: String
    let tint: Color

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
                .font(.system(.subheadline, design: .rounded).monospacedDigit().weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: - Floating Pill Tab Bar

/// 悬浮胶囊标签栏：毛玻璃底 + 极光描边 + 选中项渐变胶囊。
/// 配合 `TabView(...).toolbar(.hidden, for: .tabBar)` 使用，
/// 既保留原生 TabView 的各标签状态，又获得旗舰级视觉。
struct AuroraTabBar: View {
    @Binding var selection: AppDestination
    let items: [(destination: AppDestination, title: String, icon: String)]

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items, id: \.destination) { item in
                let active = selection == item.destination
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(.easeInOut(duration: 0.18)) {
                        selection = item.destination
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: item.icon)
                            .font(.system(size: 21, weight: active ? .semibold : .regular))
                            .symbolVariant(active ? .fill : .none)
                        Text(item.title)
                            .font(.system(size: 10, weight: .medium))
                            .lineLimit(1)
                    }
                    .foregroundStyle(active ? AuroraFeature.color(for: item.destination) : Color.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(AuroraPressStyle(scale: 0.94))
            }
        }
        .padding(.horizontal, 6)
        .frame(height: 56)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(AuroraColor.cardStroke, lineWidth: 0.5)
        )
        .shadow(color: Color.black.opacity(scheme == .dark ? 0.30 : 0.10), radius: 16, x: 0, y: 6)
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .padding(.bottom, 6)
    }
}

// MARK: - UIKit Appearance

enum AuroraAppearance {
    /// 原生导航栏 / 标签栏：滚动时为系统材质，顶部为透明；强调色为系统蓝。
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

        let tab = UITabBarAppearance()
        tab.configureWithDefaultBackground()

        let normalIcon = UIColor.secondaryLabel
        let activeColor = UIColor.systemBlue

        for layout in [tab.stackedLayoutAppearance, tab.inlineLayoutAppearance, tab.compactInlineLayoutAppearance] {
            layout.normal.iconColor = normalIcon
            layout.normal.titleTextAttributes = [.foregroundColor: normalIcon]
            layout.selected.iconColor = activeColor
            layout.selected.titleTextAttributes = [.foregroundColor: activeColor]
        }

        UITabBar.appearance().standardAppearance = tab
        UITabBar.appearance().scrollEdgeAppearance = tab
    }
}
