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

// MARK: - 领克 900 侧视动态矢量线稿（纯 SwiftUI Canvas 矢量路径，含入场手绘描边、破晓之光呼吸、尾灯微光与车身流金扫光）

struct Lynk900SideLineArtView: View {
    let colorChoice: CarLineArtColor
    var state: CarLineArtMotionState = .standby
    var animated: Bool = true

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    @State private var drawStartTime: TimeInterval = Date.timeIntervalSinceReferenceDate

    private var shouldAnimate: Bool {
        animated && !reduceMotion && scenePhase == .active
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !shouldAnimate)) { timeline in
            let now = timeline.date.timeIntervalSinceReferenceDate
            let drawProgress: CGFloat = {
                guard shouldAnimate else { return 1.0 }
                let elapsed = max(0, now - drawStartTime)
                let raw = min(1.0, elapsed / 0.85)
                let eased = 1.0 - pow(1.0 - raw, 3.0)
                return CGFloat(eased)
            }()

            drawCanvas(now: now, drawProgress: drawProgress)
        }
        .aspectRatio(2.38, contentMode: .fit)
        .onAppear {
            drawStartTime = Date.timeIntervalSinceReferenceDate
        }
        .onChange(of: colorChoice) { _ in
            drawStartTime = Date.timeIntervalSinceReferenceDate
        }
        .accessibilityLabel("领克 900 侧面矢量线图")
    }

    private func drawCanvas(now: TimeInterval, drawProgress: CGFloat) -> some View {
        let stroke = colorChoice.strokeColor(for: scheme)
        let isDark = scheme == .dark

        return Canvas { context, size in
            let w = size.width
            let h = size.height
            guard w > 1, h > 1 else { return }

            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: x * w, y: y * h)
            }

            let strokeScale = max(0.85, min(1.35, w / 220.0))
            let detailAlpha = Double(max(0, min(1, (drawProgress - 0.30) / 0.70)))

            // 1. 紧贴轮胎底部的极细地平线 + 仅限两轮接地点的克制微影（彻底消除车底发黄模糊阴影）
            let groundY: CGFloat = 0.861
            var ground = Path()
            ground.move(to: pt(0.05, groundY))
            ground.addLine(to: pt(0.95, groundY))
            context.stroke(
                ground,
                with: .linearGradient(
                    Gradient(colors: [
                        stroke.opacity(0),
                        stroke.opacity(0.18 * detailAlpha),
                        stroke.opacity(0.18 * detailAlpha),
                        stroke.opacity(0)
                    ]),
                    startPoint: pt(0.05, groundY),
                    endPoint: pt(0.95, groundY)
                ),
                lineWidth: 0.75
            )

            // 左右轮胎正下方的极窄接地接触线
            for tireX in [CGFloat(0.235), CGFloat(0.755)] {
                let contactRect = CGRect(
                    x: (tireX - 0.068) * w,
                    y: (groundY - 0.005) * h,
                    width: 0.136 * w,
                    height: 0.011 * h
                )
                context.fill(
                    Path(ellipseIn: contactRect),
                    with: .color(stroke.opacity(0.13 * detailAlpha))
                )
            }

            // 2. Sculpted flagship SUV outer silhouette
            var bodyPath = Path()
            bodyPath.move(to: pt(0.075, 0.715))
            bodyPath.addQuadCurve(to: pt(0.052, 0.585), control: pt(0.048, 0.66))
            bodyPath.addQuadCurve(to: pt(0.078, 0.445), control: pt(0.052, 0.49))
            bodyPath.addQuadCurve(to: pt(0.285, 0.388), control: pt(0.155, 0.402))
            bodyPath.addQuadCurve(to: pt(0.425, 0.185), control: pt(0.358, 0.275))
            bodyPath.addQuadCurve(to: pt(0.485, 0.162), control: pt(0.450, 0.163))
            bodyPath.addLine(to: pt(0.838, 0.172))
            bodyPath.addQuadCurve(to: pt(0.902, 0.205), control: pt(0.876, 0.175))
            bodyPath.addLine(to: pt(0.885, 0.232))
            bodyPath.addQuadCurve(to: pt(0.938, 0.435), control: pt(0.916, 0.325))
            bodyPath.addQuadCurve(to: pt(0.946, 0.625), control: pt(0.952, 0.525))
            bodyPath.addQuadCurve(to: pt(0.905, 0.718), control: pt(0.942, 0.698))
            bodyPath.addLine(to: pt(0.848, 0.718))
            bodyPath.addQuadCurve(to: pt(0.755, 0.525), control: pt(0.838, 0.525))
            bodyPath.addQuadCurve(to: pt(0.662, 0.718), control: pt(0.672, 0.525))
            bodyPath.addLine(to: pt(0.328, 0.718))
            bodyPath.addQuadCurve(to: pt(0.235, 0.525), control: pt(0.318, 0.525))
            bodyPath.addQuadCurve(to: pt(0.142, 0.718), control: pt(0.152, 0.525))
            bodyPath.addLine(to: pt(0.075, 0.715))

            context.fill(bodyPath, with: .color(stroke.opacity(0.025 * detailAlpha)))
            let tracedBody = drawProgress >= 0.999 ? bodyPath : bodyPath.trimmedPath(from: 0, to: drawProgress)
            context.stroke(
                tracedBody,
                with: .color(stroke.opacity(0.90)),
                style: StrokeStyle(lineWidth: 1.28 * strokeScale, lineCap: .round, lineJoin: .round)
            )

            // 入场手绘描边时，笔尖沿轮廓亮起一颗细微流金光点
            if drawProgress > 0.02 && drawProgress < 0.995, let tip = tracedBody.currentPoint {
                let goldGlow = Color(red: 0.86, green: 0.65, blue: 0.30)
                let outer = CGRect(x: tip.x - 4.5, y: tip.y - 4.5, width: 9, height: 9)
                let inner = CGRect(x: tip.x - 1.8, y: tip.y - 1.8, width: 3.6, height: 3.6)
                context.fill(Path(ellipseIn: outer), with: .color(goldGlow.opacity(0.32)))
                context.fill(Path(ellipseIn: inner), with: .color(goldGlow.opacity(0.95)))
            }

            // 3. Flush panoramic greenhouse & roof rail
            var roofRail = Path()
            roofRail.move(to: pt(0.475, 0.150))
            roofRail.addLine(to: pt(0.815, 0.158))
            context.stroke(roofRail, with: .color(stroke.opacity(0.42 * detailAlpha)), style: StrokeStyle(lineWidth: 0.9, lineCap: .round))

            var windowPath = Path()
            windowPath.move(to: pt(0.335, 0.388))
            windowPath.addQuadCurve(to: pt(0.448, 0.215), control: pt(0.392, 0.292))
            windowPath.addLine(to: pt(0.838, 0.222))
            windowPath.addLine(to: pt(0.892, 0.392))
            windowPath.addLine(to: pt(0.335, 0.388))
            context.fill(windowPath, with: .color(stroke.opacity(0.025 * detailAlpha)))
            context.stroke(windowPath, with: .color(stroke.opacity(0.66 * detailAlpha)), style: StrokeStyle(lineWidth: 1.0, lineJoin: .round))

            // Flush B / C pillars, door shut lines & Lynk 900 front-door vertical gill garnish
            var details = Path()
            details.move(to: pt(0.548, 0.218))
            details.addLine(to: pt(0.542, 0.389))
            details.move(to: pt(0.722, 0.220))
            details.addLine(to: pt(0.728, 0.391))
            details.move(to: pt(0.542, 0.389))
            details.addLine(to: pt(0.538, 0.695))
            details.move(to: pt(0.728, 0.391))
            details.addQuadCurve(to: pt(0.678, 0.665), control: pt(0.720, 0.545))
            details.move(to: pt(0.352, 0.388))
            details.addLine(to: pt(0.344, 0.695))
            details.move(to: pt(0.368, 0.445))
            details.addLine(to: pt(0.364, 0.645))
            context.stroke(details, with: .color(stroke.opacity(0.36 * detailAlpha)), lineWidth: 0.85)

            // Flag-mounted sleek side mirror
            let mirrorRect = CGRect(x: 0.345 * w, y: 0.346 * h, width: 0.040 * w, height: 0.042 * h)
            context.stroke(Path(roundedRect: mirrorRect, cornerRadius: 3), with: .color(stroke.opacity(0.72 * detailAlpha)), lineWidth: 0.95)

            // 4. Signature "破晓之光" DRL + Interactive Light Band + Rear Crystal Tail-Lamp + Beltline
            var drlPath = Path()
            drlPath.move(to: pt(0.105, 0.422))
            drlPath.addQuadCurve(to: pt(0.175, 0.402), control: pt(0.132, 0.405))

            var frontBandPath = Path()
            frontBandPath.move(to: pt(0.068, 0.478))
            frontBandPath.addLine(to: pt(0.148, 0.476))

            var tailLampPath = Path()
            tailLampPath.move(to: pt(0.872, 0.468))
            tailLampPath.addLine(to: pt(0.940, 0.468))

            var beltlinePath = Path()
            beltlinePath.move(to: pt(0.150, 0.442))
            beltlinePath.addLine(to: pt(0.922, 0.440))

            var rockerTrimPath = Path()
            rockerTrimPath.move(to: pt(0.340, 0.658))
            rockerTrimPath.addLine(to: pt(0.652, 0.658))

            var doorHandles = Path()
            doorHandles.move(to: pt(0.486, 0.472))
            doorHandles.addLine(to: pt(0.522, 0.472))
            doorHandles.move(to: pt(0.658, 0.472))
            doorHandles.addLine(to: pt(0.694, 0.472))

            context.stroke(drlPath, with: .color(stroke.opacity(0.82 * detailAlpha)), style: StrokeStyle(lineWidth: 1.15, lineCap: .round))
            context.stroke(frontBandPath, with: .color(stroke.opacity(0.82 * detailAlpha)), style: StrokeStyle(lineWidth: 1.15, lineCap: .round))
            context.stroke(tailLampPath, with: .color(stroke.opacity(0.82 * detailAlpha)), style: StrokeStyle(lineWidth: 1.15, lineCap: .round))
            context.stroke(beltlinePath, with: .color(stroke.opacity(0.44 * detailAlpha)), style: StrokeStyle(lineWidth: 0.85, lineCap: .round))
            context.stroke(rockerTrimPath, with: .color(stroke.opacity(0.44 * detailAlpha)), style: StrokeStyle(lineWidth: 0.85, lineCap: .round))
            context.stroke(doorHandles, with: .color(stroke.opacity(0.46 * detailAlpha)), style: StrokeStyle(lineWidth: 0.85, lineCap: .round))

            // 4b. 动态矢量光效层（严格限制在矢量路径上，零脏影）
            if shouldAnimate && drawProgress > 0.82 {
                let glowAlpha = Double(min(1, (drawProgress - 0.82) / 0.18))
                let breath = 0.5 + 0.5 * sin(now * 2.1) // 0...1 平滑呼吸

                let drlIntensity: Double
                let tailIntensity: Double
                let drlColor: Color
                switch state {
                case .online:
                    drlIntensity = 0.50 + 0.45 * breath
                    tailIntensity = 0.42 + 0.38 * breath
                    drlColor = isDark
                        ? Color(red: 1.0, green: 0.96, blue: 0.84)
                        : Color(red: 0.86, green: 0.62, blue: 0.22)
                case .charging:
                    drlIntensity = 0.52 + 0.45 * breath
                    tailIntensity = 0.25 + 0.20 * breath
                    drlColor = isDark
                        ? Color(red: 0.30, green: 0.84, blue: 0.54)
                        : Color(red: 0.15, green: 0.58, blue: 0.36)
                case .standby:
                    drlIntensity = 0.22 + 0.26 * breath
                    tailIntensity = 0.18 + 0.20 * breath
                    drlColor = isDark
                        ? Color(red: 0.94, green: 0.82, blue: 0.56)
                        : Color(red: 0.80, green: 0.56, blue: 0.20)
                case .offline:
                    drlIntensity = 0.0
                    tailIntensity = 0.0
                    drlColor = Color.clear
                }

                // 破晓之光日行灯多pass矢量柔光
                if drlIntensity > 0.01 {
                    let a = drlIntensity * glowAlpha
                    context.stroke(drlPath, with: .color(drlColor.opacity(0.18 * a)), style: StrokeStyle(lineWidth: 5.2, lineCap: .round))
                    context.stroke(drlPath, with: .color(drlColor.opacity(0.45 * a)), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                    context.stroke(drlPath, with: .color(Color.white.opacity((isDark ? 0.92 : 0.72) * a)), style: StrokeStyle(lineWidth: 1.1, lineCap: .round))

                    // 前脸交互灯带流光扫描点（在线 / 充电时启用）
                    if state == .online || state == .charging {
                        let sweep = CGFloat(0.5 + 0.5 * sin(now * 2.8))
                        let segStart = max(0, sweep - 0.24)
                        let segEnd = min(1, sweep + 0.24)
                        let bandSeg = frontBandPath.trimmedPath(from: segStart, to: segEnd)
                        context.stroke(bandSeg, with: .color(drlColor.opacity(0.32 * a)), style: StrokeStyle(lineWidth: 4.4, lineCap: .round))
                        context.stroke(bandSeg, with: .color(drlColor.opacity(0.85 * a)), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                    } else {
                        context.stroke(frontBandPath, with: .color(drlColor.opacity(0.32 * a)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                    }
                }

                // 贯穿式晶体尾灯微红柔光呼吸
                if tailIntensity > 0.01 {
                    let tailColor = isDark
                        ? Color(red: 0.96, green: 0.32, blue: 0.28)
                        : Color(red: 0.84, green: 0.22, blue: 0.20)
                    let a = tailIntensity * glowAlpha
                    context.stroke(tailLampPath, with: .color(tailColor.opacity(0.18 * a)), style: StrokeStyle(lineWidth: 4.8, lineCap: .round))
                    context.stroke(tailLampPath, with: .color(tailColor.opacity(0.55 * a)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                    context.stroke(tailLampPath, with: .color(tailColor.opacity(0.92 * a)), style: StrokeStyle(lineWidth: 1.15, lineCap: .round))
                }

                // 充电状态：下裙边森绿能量流动光束
                if state == .charging {
                    let chargePeriod = 2.0
                    let t = CGFloat((now.truncatingRemainder(dividingBy: chargePeriod)) / chargePeriod)
                    let cStart = max(0, t - 0.22)
                    let cEnd = min(1, t + 0.22)
                    if cEnd > cStart {
                        let pulseSeg = rockerTrimPath.trimmedPath(from: cStart, to: cEnd)
                        context.stroke(pulseSeg, with: .color(drlColor.opacity(0.28 * glowAlpha)), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                        context.stroke(pulseSeg, with: .color(drlColor.opacity(0.85 * glowAlpha)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                    }
                }

                // 车身车顶弧线 + 腰线流金扫光（每 4.8s 优雅掠过一次，严格裁剪在矢量路径内）
                let shimmerCycle: Double = state == .offline ? 5.6 : 4.8
                let shimmerDuration: Double = 1.45
                let cyclePos = now.truncatingRemainder(dividingBy: shimmerCycle)
                if cyclePos < shimmerDuration {
                    let p = CGFloat(cyclePos / shimmerDuration)
                    let easedP = p * p * (3 - 2 * p)
                    let sStart = max(0, easedP * 1.24 - 0.22)
                    let sEnd = min(1, easedP * 1.24)
                    if sEnd > sStart {
                        var roofSweep = Path()
                        roofSweep.move(to: pt(0.285, 0.388))
                        roofSweep.addQuadCurve(to: pt(0.425, 0.185), control: pt(0.358, 0.275))
                        roofSweep.addQuadCurve(to: pt(0.485, 0.162), control: pt(0.450, 0.163))
                        roofSweep.addLine(to: pt(0.838, 0.172))
                        roofSweep.addQuadCurve(to: pt(0.902, 0.205), control: pt(0.876, 0.175))

                        let shimmerTint: Color = (state == .charging)
                            ? drlColor
                            : (isDark ? Color(red: 0.95, green: 0.82, blue: 0.52) : Color(red: 0.80, green: 0.56, blue: 0.20))
                        let fadeEnvelope = Double(sin(Double(p) * .pi)) * glowAlpha * (state == .offline ? 0.55 : 0.85)

                        let roofSeg = roofSweep.trimmedPath(from: sStart, to: sEnd)
                        context.stroke(roofSeg, with: .color(shimmerTint.opacity(0.26 * fadeEnvelope)), style: StrokeStyle(lineWidth: 4.0, lineCap: .round))
                        context.stroke(roofSeg, with: .color(shimmerTint.opacity(0.82 * fadeEnvelope)), style: StrokeStyle(lineWidth: 1.5 * strokeScale, lineCap: .round))

                        let beltSeg = beltlinePath.trimmedPath(from: sStart, to: sEnd)
                        context.stroke(beltSeg, with: .color(shimmerTint.opacity(0.50 * fadeEnvelope)), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
                    }
                }
            }

            // 5. 21-inch Multi-Spoke Turbine Alloy Wheels + Brake Caliper Detail
            func drawWheel(cx: CGFloat, cy: CGFloat) {
                let rTire = 0.146 * h
                let rRim = 0.102 * h
                let rDisc = 0.068 * h
                let rHub = 0.026 * h
                let center = pt(cx, cy)

                let tireRect = CGRect(x: center.x - rTire, y: center.y - rTire, width: rTire * 2, height: rTire * 2)
                let rimRect = CGRect(x: center.x - rRim, y: center.y - rRim, width: rRim * 2, height: rRim * 2)
                let discRect = CGRect(x: center.x - rDisc, y: center.y - rDisc, width: rDisc * 2, height: rDisc * 2)
                let hubRect = CGRect(x: center.x - rHub, y: center.y - rHub, width: rHub * 2, height: rHub * 2)

                context.fill(Path(ellipseIn: tireRect), with: .color(stroke.opacity(0.04 * detailAlpha)))
                context.stroke(Path(ellipseIn: tireRect), with: .color(stroke.opacity(0.88 * detailAlpha)), lineWidth: 1.32 * strokeScale)
                context.stroke(Path(ellipseIn: rimRect), with: .color(stroke.opacity(0.70 * detailAlpha)), lineWidth: 0.95)
                context.stroke(Path(ellipseIn: discRect), with: .color(stroke.opacity(0.24 * detailAlpha)), lineWidth: 0.7)
                context.stroke(Path(ellipseIn: hubRect), with: .color(stroke.opacity(0.75 * detailAlpha)), lineWidth: 0.9)

                var spokes = Path()
                for idx in 0..<10 {
                    let angle = CGFloat(idx) * (.pi * 2 / 10)
                    let twist = angle + 0.10
                    spokes.move(to: CGPoint(x: center.x + cos(angle) * rHub, y: center.y + sin(angle) * rHub))
                    spokes.addLine(to: CGPoint(x: center.x + cos(twist) * rRim, y: center.y + sin(twist) * rRim))
                }
                context.stroke(spokes, with: .color(stroke.opacity(0.45 * detailAlpha)), lineWidth: 0.75)
            }

            drawWheel(cx: 0.235, cy: 0.715)
            drawWheel(cx: 0.755, cy: 0.715)
        }
    }
}

// MARK: - 领克 900 俯视工业线稿（车辆概览胎压中心，含破晓之光日行灯与双天幕）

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
            Canvas { context, size in
                let w = size.width
                let h = size.height
                func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                    CGPoint(x: x * w, y: y * h)
                }

                // Outer sculpted SUV body
                let bodyRect = CGRect(x: 0.14 * w, y: 0.035 * h, width: 0.72 * w, height: 0.93 * h)
                let bodyPath = Path(roundedRect: bodyRect, cornerRadius: 0.25 * w, style: .continuous)
                context.fill(bodyPath, with: .color(stroke.opacity(0.045)))
                context.stroke(bodyPath, with: .color(stroke.opacity(0.88)), lineWidth: 1.4)

                // Signature front "破晓之光" longitudinal DRL claws + hood power lines
                var drl = Path()
                drl.move(to: pt(0.24, 0.068))
                drl.addQuadCurve(to: pt(0.25, 0.175), control: pt(0.22, 0.12))
                drl.move(to: pt(0.76, 0.068))
                drl.addQuadCurve(to: pt(0.75, 0.175), control: pt(0.78, 0.12))
                context.stroke(drl, with: .color(stroke.opacity(0.78)), style: StrokeStyle(lineWidth: 1.15, lineCap: .round))

                var hood = Path()
                hood.move(to: pt(0.26, 0.065))
                hood.addQuadCurve(to: pt(0.74, 0.065), control: pt(0.50, 0.042))
                hood.move(to: pt(0.31, 0.115))
                hood.addLine(to: pt(0.30, 0.255))
                hood.move(to: pt(0.69, 0.115))
                hood.addLine(to: pt(0.70, 0.255))
                context.stroke(hood, with: .color(stroke.opacity(0.38)), lineWidth: 0.8)

                // Front wraparound windshield
                var windshield = Path()
                windshield.move(to: pt(0.215, 0.285))
                windshield.addQuadCurve(to: pt(0.785, 0.285), control: pt(0.50, 0.232))
                windshield.addLine(to: pt(0.735, 0.415))
                windshield.addQuadCurve(to: pt(0.265, 0.415), control: pt(0.50, 0.388))
                windshield.closeSubpath()
                context.fill(windshield, with: .color(stroke.opacity(0.03)))
                context.stroke(windshield, with: .color(stroke.opacity(0.68)), lineWidth: 1.0)

                // Dual panoramic sunroof panels (front + rear executive sky roof)
                let frontRoof = CGRect(x: 0.275 * w, y: 0.432 * h, width: 0.45 * w, height: 0.145 * h)
                let rearRoof = CGRect(x: 0.275 * w, y: 0.595 * h, width: 0.45 * w, height: 0.170 * h)
                context.stroke(Path(roundedRect: frontRoof, cornerRadius: 5), with: .color(stroke.opacity(0.52)), lineWidth: 0.9)
                context.stroke(Path(roundedRect: rearRoof, cornerRadius: 5), with: .color(stroke.opacity(0.52)), lineWidth: 0.9)

                // Side mirrors
                let leftMirror = Path(roundedRect: CGRect(x: 0.045 * w, y: 0.272 * h, width: 0.095 * w, height: 0.050 * h), cornerRadius: 3)
                let rightMirror = Path(roundedRect: CGRect(x: 0.860 * w, y: 0.272 * h, width: 0.095 * w, height: 0.050 * h), cornerRadius: 3)
                context.stroke(leftMirror, with: .color(stroke.opacity(0.72)), lineWidth: 0.95)
                context.stroke(rightMirror, with: .color(stroke.opacity(0.72)), lineWidth: 0.95)

                // Rear glass & tailgate
                var rearGlass = Path()
                rearGlass.move(to: pt(0.27, 0.785))
                rearGlass.addLine(to: pt(0.73, 0.785))
                rearGlass.addLine(to: pt(0.77, 0.885))
                rearGlass.addQuadCurve(to: pt(0.23, 0.885), control: pt(0.50, 0.912))
                rearGlass.closeSubpath()
                context.stroke(rearGlass, with: .color(stroke.opacity(0.62)), lineWidth: 0.95)

                // Full-width rear interactive crystal lightbar
                var tailbar = Path()
                tailbar.move(to: pt(0.22, 0.935))
                tailbar.addQuadCurve(to: pt(0.78, 0.935), control: pt(0.50, 0.952))
                context.stroke(tailbar, with: .color(stroke.opacity(0.80)), style: StrokeStyle(lineWidth: 1.25, lineCap: .round))
            }
            .frame(width: 96, height: 186)

            // Four subtle wheel status bars on corners
            VStack(spacing: 82) {
                HStack(spacing: 86) {
                    wheelBar(flSeverity)
                    wheelBar(frSeverity)
                }
                HStack(spacing: 86) {
                    wheelBar(rlSeverity)
                    wheelBar(rrSeverity)
                }
            }
        }
        .frame(width: 112, height: 192)
        .accessibilityLabel("领克 900 四轮胎压俯视线图")
    }

    private func wheelBar(_ sev: TelemetryAlertSeverity) -> some View {
        let color: Color = {
            switch sev {
            case .normal: return AuroraColor.success.opacity(0.72)
            case .warning: return AuroraColor.warning
            case .critical: return AuroraColor.danger
            }
        }()
        return RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(color)
            .frame(width: 4, height: 22)
    }
}
