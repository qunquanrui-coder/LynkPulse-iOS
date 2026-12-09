import SwiftUI
import UIKit

// MARK: - 领克 900 车辆线图 5 色定制（与原厂车漆一致）

enum CarLineArtColor: String, CaseIterable, Identifiable, Sendable {
    case classicOrange = "classic_orange"
    case midnightBlack = "midnight_black"
    case cloudGrey = "cloud_grey"
    case dawnBlue = "dawn_blue"
    case daybreakWhite = "daybreak_white"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .classicOrange: return "经典橙"
        case .midnightBlack: return "极夜黑"
        case .cloudGrey: return "云晞灰"
        case .dawnBlue: return "晨晖蓝"
        case .daybreakWhite: return "拂晓白"
        }
    }

    var swatchColor: Color {
        switch self {
        case .classicOrange: return Color(red: 0.953, green: 0.467, blue: 0.082)
        case .midnightBlack: return Color(red: 0.145, green: 0.149, blue: 0.161)
        case .cloudGrey: return Color(red: 0.290, green: 0.306, blue: 0.329)
        case .dawnBlue: return Color(red: 0.251, green: 0.388, blue: 0.494)
        case .daybreakWhite: return Color(red: 0.914, green: 0.906, blue: 0.886)
        }
    }

    func strokeColor(for scheme: ColorScheme) -> Color {
        switch self {
        case .classicOrange:
            return scheme == .dark
                ? Color(red: 0.97, green: 0.57, blue: 0.22)
                : Color(red: 0.89, green: 0.49, blue: 0.15)
        case .midnightBlack:
            return scheme == .dark
                ? Color(red: 0.86, green: 0.84, blue: 0.79)
                : Color(red: 0.19, green: 0.19, blue: 0.21)
        case .cloudGrey:
            return scheme == .dark
                ? Color(red: 0.70, green: 0.73, blue: 0.77)
                : Color(red: 0.35, green: 0.37, blue: 0.41)
        case .dawnBlue:
            return scheme == .dark
                ? Color(red: 0.46, green: 0.68, blue: 0.84)
                : Color(red: 0.24, green: 0.41, blue: 0.54)
        case .daybreakWhite:
            return scheme == .dark
                ? Color(red: 0.94, green: 0.92, blue: 0.88)
                : Color(red: 0.60, green: 0.57, blue: 0.52)
        }
    }

    static func load(raw: String) -> CarLineArtColor {
        CarLineArtColor(rawValue: raw) ?? .classicOrange
    }
}

// MARK: - 领克 900 动态矢量线图状态

enum CarLineArtMotionState: Equatable, Sendable {
    /// 车辆在线：破晓之光日行灯 + 前脸交互灯带流光 + 贯穿尾灯柔和呼吸 + 车身流金扫光
    case online
    /// 充电中：森绿能量流光沿下裙边与前脸灯带脉冲流动
    case charging
    /// 等待唤醒 / 缓存待机：轻柔微呼吸 + 周期性车顶流金扫光
    case standby
    /// 离线：纯净线稿 + 极轻周期性车顶轮廓微光
    case offline
}

// MARK: - 领克 900 3/4 透视工业钢笔线稿（高清透明模板 + 5 色车漆自适应 + 精准矢量动态灯效与流金扫光）

struct Lynk900SideLineArtView: View {
    let colorChoice: CarLineArtColor
    var state: CarLineArtMotionState = .standby
    var animated: Bool = true

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    @State private var revealProgress: CGFloat = 1.0

    private static let heroAspect: CGFloat = 1148.0 / 540.0

    private var shouldAnimate: Bool {
        animated && !reduceMotion && scenePhase == .active
    }

    var body: some View {
        let stroke = colorChoice.strokeColor(for: scheme)
        let isDark = scheme == .dark

        ZStack {
            // 1. 高清透明模板工业钢笔线稿（随 5 色车漆与深浅双模自动着色，零脏影）
            Image("Lynk900Hero34")
                .renderingMode(.template)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .foregroundStyle(stroke)

            // 2. 动态矢量灯效层 + 严格裁切在钢笔线条内的流金扫光
            if shouldAnimate {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
                    let now = timeline.date.timeIntervalSinceReferenceDate
                    let shimmerCycle: Double = state == .offline ? 5.6 : 4.8
                    let shimmerDuration: Double = 1.4
                    let cyclePos = now.truncatingRemainder(dividingBy: shimmerCycle)
                    let shimmerPos: CGFloat? = cyclePos < shimmerDuration
                        ? CGFloat(cyclePos / shimmerDuration)
                        : nil

                    ZStack {
                        // 车身线条内流金扫光（仅照亮真实钢笔线条，绝不溢出脏阴影）
                        if let p = shimmerPos {
                            let eased = p * p * (3 - 2 * p)
                            let bandCenter = -0.25 + eased * 1.50
                            let shimmerColor: Color = (state == .charging)
                                ? (isDark ? Color(red: 0.30, green: 0.86, blue: 0.54) : Color(red: 0.15, green: 0.58, blue: 0.36))
                                : (isDark ? Color(red: 0.96, green: 0.84, blue: 0.54) : Color(red: 0.84, green: 0.58, blue: 0.18))
                            let envelope = sin(Double(p) * .pi) * (state == .offline ? 0.45 : 0.78)

                            Image("Lynk900Hero34")
                                .renderingMode(.template)
                                .resizable()
                                .interpolation(.high)
                                .scaledToFit()
                                .foregroundStyle(shimmerColor.opacity(envelope))
                                .mask {
                                    GeometryReader { geo in
                                        let w = geo.size.width
                                        LinearGradient(
                                            colors: [.clear, .white, .clear],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                        .frame(width: max(28, w * 0.24))
                                        .offset(x: bandCenter * w - max(28, w * 0.24) / 2)
                                    }
                                }
                        }

                        // 精准对齐的破晓之光日行灯 / 前脸交互像素灯幕 / 尾灯 / 充电光束
                        heroDynamicLightsCanvas(now: now, isDark: isDark)
                    }
                }
            }
        }
        .aspectRatio(Self.heroAspect, contentMode: .fit)
        .mask {
            GeometryReader { geo in
                let w = max(1, geo.size.width)
                let edge = w * 0.14
                HStack(spacing: 0) {
                    Rectangle()
                        .frame(width: max(0, w * revealProgress))
                    if revealProgress < 0.999 {
                        LinearGradient(colors: [.white, .clear], startPoint: .leading, endPoint: .trailing)
                            .frame(width: edge)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .onAppear {
            triggerReveal()
        }
        .onChange(of: colorChoice) { _ in
            triggerReveal()
        }
        .accessibilityLabel("领克 900 工业钢笔线图")
    }

    private func triggerReveal() {
        guard shouldAnimate else {
            revealProgress = 1.0
            return
        }
        revealProgress = 0.0
        withAnimation(.easeOut(duration: 0.70)) {
            revealProgress = 1.0
        }
    }

    private func heroDynamicLightsCanvas(now: TimeInterval, isDark: Bool) -> some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            guard w > 1, h > 1 else { return }

            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: x * w, y: y * h)
            }

            let breath = 0.5 + 0.5 * sin(now * 2.1)

            let drlIntensity: Double
            let tailIntensity: Double
            let drlColor: Color
            switch state {
            case .online:
                drlIntensity = 0.48 + 0.45 * breath
                tailIntensity = 0.42 + 0.36 * breath
                drlColor = isDark
                    ? Color(red: 1.0, green: 0.96, blue: 0.84)
                    : Color(red: 0.88, green: 0.62, blue: 0.20)
            case .charging:
                drlIntensity = 0.52 + 0.44 * breath
                tailIntensity = 0.22 + 0.18 * breath
                drlColor = isDark
                    ? Color(red: 0.30, green: 0.86, blue: 0.54)
                    : Color(red: 0.14, green: 0.60, blue: 0.36)
            case .standby:
                drlIntensity = 0.20 + 0.24 * breath
                tailIntensity = 0.18 + 0.18 * breath
                drlColor = isDark
                    ? Color(red: 0.94, green: 0.82, blue: 0.56)
                    : Color(red: 0.82, green: 0.58, blue: 0.20)
            case .offline:
                drlIntensity = 0.0
                tailIntensity = 0.0
                drlColor = Color.clear
            }

            // 破晓之光双竖日行灯（精准贴合 3/4 线稿前大灯）
            if drlIntensity > 0.01 {
                var outerClaw = Path()
                outerClaw.move(to: pt(0.215, 0.478))
                outerClaw.addLine(to: pt(0.233, 0.422))
                outerClaw.addLine(to: pt(0.295, 0.405))

                var innerClaw = Path()
                innerClaw.move(to: pt(0.273, 0.472))
                innerClaw.addLine(to: pt(0.296, 0.414))
                innerClaw.addLine(to: pt(0.360, 0.388))

                for claw in [outerClaw, innerClaw] {
                    context.stroke(claw, with: .color(drlColor.opacity(0.20 * drlIntensity)), style: StrokeStyle(lineWidth: 5.0, lineCap: .round, lineJoin: .round))
                    context.stroke(claw, with: .color(drlColor.opacity(0.48 * drlIntensity)), style: StrokeStyle(lineWidth: 2.3, lineCap: .round, lineJoin: .round))
                    context.stroke(claw, with: .color(Color.white.opacity((isDark ? 0.92 : 0.72) * drlIntensity)), style: StrokeStyle(lineWidth: 1.0, lineCap: .round, lineJoin: .round))
                }

                // 前脸贯穿交互像素灯幕
                var frontBand = Path()
                frontBand.move(to: pt(0.038, 0.525))
                frontBand.addLine(to: pt(0.175, 0.548))
                frontBand.addLine(to: pt(0.273, 0.538))

                if state == .online || state == .charging {
                    let sweep = CGFloat(0.5 + 0.5 * sin(now * 2.6))
                    let segStart = max(0, sweep - 0.22)
                    let segEnd = min(1, sweep + 0.22)
                    let bandSeg = frontBand.trimmedPath(from: segStart, to: segEnd)
                    context.stroke(bandSeg, with: .color(drlColor.opacity(0.28 * drlIntensity)), style: StrokeStyle(lineWidth: 4.6, lineCap: .round))
                    context.stroke(bandSeg, with: .color(drlColor.opacity(0.82 * drlIntensity)), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                } else {
                    context.stroke(frontBand, with: .color(drlColor.opacity(0.28 * drlIntensity)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                }
            }

            // 车尾贯穿式晶体尾灯微红呼吸
            if tailIntensity > 0.01 {
                var tailPath = Path()
                tailPath.move(to: pt(0.941, 0.354))
                tailPath.addLine(to: pt(0.964, 0.357))

                let tailColor = isDark
                    ? Color(red: 0.96, green: 0.32, blue: 0.28)
                    : Color(red: 0.86, green: 0.22, blue: 0.20)
                context.stroke(tailPath, with: .color(tailColor.opacity(0.22 * tailIntensity)), style: StrokeStyle(lineWidth: 4.8, lineCap: .round))
                context.stroke(tailPath, with: .color(tailColor.opacity(0.62 * tailIntensity)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                context.stroke(tailPath, with: .color(tailColor.opacity(0.92 * tailIntensity)), style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
            }

            // 充电状态：下裙边森绿能量流动光束
            if state == .charging {
                var rockerPath = Path()
                rockerPath.move(to: pt(0.480, 0.770))
                rockerPath.addLine(to: pt(0.798, 0.715))
                let t = CGFloat((now.truncatingRemainder(dividingBy: 2.0)) / 2.0)
                let cStart = max(0, t - 0.22)
                let cEnd = min(1, t + 0.22)
                if cEnd > cStart {
                    let seg = rockerPath.trimmedPath(from: cStart, to: cEnd)
                    context.stroke(seg, with: .color(drlColor.opacity(0.28)), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                    context.stroke(seg, with: .color(drlColor.opacity(0.85)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - 领克 900 俯视工业钢笔线稿（车辆概览胎压中心，高清透明模板 + 5 色车漆自适应 + 四轮实时胎压灯条）

struct Lynk900TopDownLineArtView: View {
    let colorChoice: CarLineArtColor
    let flSeverity: TelemetryAlertSeverity
    let frSeverity: TelemetryAlertSeverity
    let rlSeverity: TelemetryAlertSeverity
    let rrSeverity: TelemetryAlertSeverity

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let stroke = colorChoice.strokeColor(for: scheme)
        ZStack {
            Image("Lynk900TopDownLineArt")
                .renderingMode(.template)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .foregroundStyle(stroke)
                .frame(width: 96, height: 194)

            // 四轮实时胎压状态指示灯条（紧贴前后轮拱外侧）
            VStack(spacing: 84) {
                HStack(spacing: 90) {
                    wheelBar(flSeverity)
                    wheelBar(frSeverity)
                }
                HStack(spacing: 90) {
                    wheelBar(rlSeverity)
                    wheelBar(rrSeverity)
                }
            }
        }
        .frame(width: 112, height: 198)
        .accessibilityLabel("领克 900 四轮胎压俯视线图")
    }

    private func wheelBar(_ sev: TelemetryAlertSeverity) -> some View {
        let color: Color = {
            switch sev {
            case .normal: return AuroraColor.success.opacity(0.76)
            case .warning: return AuroraColor.warning
            case .critical: return AuroraColor.danger
            }
        }()
        return RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(color)
            .frame(width: 4.5, height: 24)
            .shadow(color: sev == .normal ? Color.clear : color.opacity(0.45), radius: 4)
    }
}
