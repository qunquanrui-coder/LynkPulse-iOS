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
                ? Color(red: 0.96, green: 0.56, blue: 0.22)
                : Color(red: 0.90, green: 0.52, blue: 0.18)
        case .midnightBlack:
            return scheme == .dark
                ? Color(red: 0.85, green: 0.83, blue: 0.78)
                : Color(red: 0.18, green: 0.18, blue: 0.20)
        case .cloudGrey:
            return scheme == .dark
                ? Color(red: 0.68, green: 0.71, blue: 0.75)
                : Color(red: 0.36, green: 0.38, blue: 0.41)
        case .dawnBlue:
            return scheme == .dark
                ? Color(red: 0.45, green: 0.67, blue: 0.82)
                : Color(red: 0.26, green: 0.42, blue: 0.54)
        case .daybreakWhite:
            return scheme == .dark
                ? Color(red: 0.93, green: 0.91, blue: 0.87)
                : Color(red: 0.64, green: 0.61, blue: 0.56)
        }
    }

    static func load(raw: String) -> CarLineArtColor {
        CarLineArtColor(rawValue: raw) ?? .classicOrange
    }
}

// MARK: - 领克 900 侧视线稿矢量图（支持 5 色实时渲染）

struct Lynk900SideLineArtView: View {
    let colorChoice: CarLineArtColor
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let stroke = colorChoice.strokeColor(for: scheme)
        Canvas { context, size in
            let w = size.width
            let h = size.height
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: x * w, y: y * h)
            }

            // 1. Subtle ground baseline
            var ground = Path()
            ground.move(to: pt(0.05, 0.87))
            ground.addLine(to: pt(0.95, 0.87))
            context.stroke(ground, with: .color(stroke.opacity(0.18)), lineWidth: 0.8)

            // 2. Main SUV body silhouette (Lynk & Co 900 full-size flagship proportions)
            var bodyPath = Path()
            // Start front lower lip -> vertical fascia -> sculpted hood
            bodyPath.move(to: pt(0.08, 0.71))
            bodyPath.addQuadCurve(to: pt(0.06, 0.56), control: pt(0.055, 0.64))
            bodyPath.addQuadCurve(to: pt(0.085, 0.44), control: pt(0.062, 0.48))
            bodyPath.addQuadCurve(to: pt(0.28, 0.39), control: pt(0.16, 0.405))
            // A-pillar & floating roofline
            bodyPath.addLine(to: pt(0.415, 0.19))
            bodyPath.addQuadCurve(to: pt(0.47, 0.165), control: pt(0.435, 0.165))
            bodyPath.addLine(to: pt(0.845, 0.175))
            // Roof spoiler & upright tailgate
            bodyPath.addQuadCurve(to: pt(0.895, 0.215), control: pt(0.875, 0.18))
            bodyPath.addLine(to: pt(0.935, 0.44))
            bodyPath.addQuadCurve(to: pt(0.942, 0.63), control: pt(0.95, 0.53))
            bodyPath.addQuadCurve(to: pt(0.905, 0.72), control: pt(0.935, 0.70))
            // Rear wheel arch
            bodyPath.addLine(to: pt(0.845, 0.72))
            bodyPath.addQuadCurve(to: pt(0.755, 0.535), control: pt(0.835, 0.535))
            bodyPath.addQuadCurve(to: pt(0.665, 0.72), control: pt(0.675, 0.535))
            // Side sill
            bodyPath.addLine(to: pt(0.325, 0.72))
            // Front wheel arch
            bodyPath.addQuadCurve(to: pt(0.235, 0.535), control: pt(0.315, 0.535))
            bodyPath.addQuadCurve(to: pt(0.145, 0.72), control: pt(0.155, 0.535))
            bodyPath.addLine(to: pt(0.08, 0.71))

            context.fill(bodyPath, with: .color(stroke.opacity(0.04)))
            context.stroke(bodyPath, with: .color(stroke.opacity(0.88)), style: StrokeStyle(lineWidth: 1.35, lineCap: .round, lineJoin: .round))

            // 3. Greenhouse (side windows + floating D-pillar)
            var windowPath = Path()
            windowPath.move(to: pt(0.34, 0.39))
            windowPath.addLine(to: pt(0.445, 0.225))
            windowPath.addLine(to: pt(0.835, 0.23))
            windowPath.addLine(to: pt(0.885, 0.395))
            windowPath.addLine(to: pt(0.34, 0.39))
            context.stroke(windowPath, with: .color(stroke.opacity(0.62)), style: StrokeStyle(lineWidth: 1.0, lineJoin: .round))

            // B / C / D pillars & side mirror
            var pillars = Path()
            pillars.move(to: pt(0.555, 0.228))
            pillars.addLine(to: pt(0.548, 0.392))
            pillars.move(to: pt(0.725, 0.23))
            pillars.addLine(to: pt(0.732, 0.393))
            // Door shut lines
            pillars.move(to: pt(0.548, 0.392))
            pillars.addLine(to: pt(0.545, 0.70))
            pillars.move(to: pt(0.732, 0.393))
            pillars.addQuadCurve(to: pt(0.68, 0.67), control: pt(0.725, 0.55))
            pillars.move(to: pt(0.355, 0.39))
            pillars.addLine(to: pt(0.345, 0.70))
            context.stroke(pillars, with: .color(stroke.opacity(0.36)), lineWidth: 0.85)

            // Side mirror & flush door handles
            let mirrorRect = CGRect(x: 0.345 * w, y: 0.345 * h, width: 0.042 * w, height: 0.048 * h)
            context.stroke(Path(roundedRect: mirrorRect, cornerRadius: 3), with: .color(stroke.opacity(0.70)), lineWidth: 0.95)

            var accents = Path()
            // Beltline shoulder crease
            accents.move(to: pt(0.085, 0.445))
            accents.addLine(to: pt(0.925, 0.445))
            // Lower body sculpt line
            accents.move(to: pt(0.335, 0.655))
            accents.addLine(to: pt(0.660, 0.655))
            // Flush door handles
            accents.move(to: pt(0.495, 0.475))
            accents.addLine(to: pt(0.530, 0.475))
            accents.move(to: pt(0.665, 0.475))
            accents.addLine(to: pt(0.700, 0.475))
            // Signature front DRL & rear lightbar
            accents.move(to: pt(0.075, 0.47))
            accents.addLine(to: pt(0.145, 0.47))
            accents.move(to: pt(0.880, 0.47))
            accents.addLine(to: pt(0.938, 0.47))
            context.stroke(accents, with: .color(stroke.opacity(0.52)), style: StrokeStyle(lineWidth: 0.9, lineCap: .round))

            // 4. Multi-spoke alloy wheels (front & rear)
            func drawWheel(cx: CGFloat, cy: CGFloat) {
                let rOuter = 0.145 * h
                let rRim = 0.095 * h
                let rHub = 0.030 * h
                let center = pt(cx, cy)

                let outerRect = CGRect(x: center.x - rOuter, y: center.y - rOuter, width: rOuter * 2, height: rOuter * 2)
                let rimRect = CGRect(x: center.x - rRim, y: center.y - rRim, width: rRim * 2, height: rRim * 2)
                let hubRect = CGRect(x: center.x - rHub, y: center.y - rHub, width: rHub * 2, height: rHub * 2)

                context.fill(Path(ellipseIn: outerRect), with: .color(stroke.opacity(0.06)))
                context.stroke(Path(ellipseIn: outerRect), with: .color(stroke.opacity(0.85)), lineWidth: 1.35)
                context.stroke(Path(ellipseIn: rimRect), with: .color(stroke.opacity(0.65)), lineWidth: 0.95)
                context.stroke(Path(ellipseIn: hubRect), with: .color(stroke.opacity(0.72)), lineWidth: 0.9)

                var spokes = Path()
                for idx in 0..<10 {
                    let angle = CGFloat(idx) * (.pi * 2 / 10)
                    spokes.move(to: CGPoint(x: center.x + cos(angle) * rHub, y: center.y + sin(angle) * rHub))
                    spokes.addLine(to: CGPoint(x: center.x + cos(angle) * rRim, y: center.y + sin(angle) * rRim))
                }
                context.stroke(spokes, with: .color(stroke.opacity(0.42)), lineWidth: 0.75)
            }

            drawWheel(cx: 0.235, cy: 0.715)
            drawWheel(cx: 0.755, cy: 0.715)
        }
        .aspectRatio(2.35, contentMode: .fit)
        .accessibilityLabel("领克 900 侧面线图")
    }
}

// MARK: - 领克 900 俯视线稿矢量图（车辆概览胎压中心，支持 5 色实时着色）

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

                // Outer car body (top-down symmetrical flagship SUV)
                let bodyRect = CGRect(x: 0.14 * w, y: 0.04 * h, width: 0.72 * w, height: 0.92 * h)
                let bodyPath = Path(roundedRect: bodyRect, cornerRadius: 0.26 * w, style: .continuous)
                context.fill(bodyPath, with: .color(stroke.opacity(0.04)))
                context.stroke(bodyPath, with: .color(stroke.opacity(0.88)), lineWidth: 1.4)

                // Hood contour lines
                var hood = Path()
                hood.move(to: pt(0.24, 0.08))
                hood.addQuadCurve(to: pt(0.76, 0.08), control: pt(0.50, 0.055))
                hood.move(to: pt(0.26, 0.14))
                hood.addLine(to: pt(0.28, 0.26))
                hood.move(to: pt(0.74, 0.14))
                hood.addLine(to: pt(0.72, 0.26))
                context.stroke(hood, with: .color(stroke.opacity(0.45)), lineWidth: 0.85)

                // Front windshield
                var windshield = Path()
                windshield.move(to: pt(0.22, 0.29))
                windshield.addQuadCurve(to: pt(0.78, 0.29), control: pt(0.50, 0.24))
                windshield.addLine(to: pt(0.73, 0.42))
                windshield.addQuadCurve(to: pt(0.27, 0.42), control: pt(0.50, 0.39))
                windshield.closeSubpath()
                context.stroke(windshield, with: .color(stroke.opacity(0.68)), lineWidth: 1.0)

                // Panoramic roof & side pillars
                let roofRect = CGRect(x: 0.27 * w, y: 0.43 * h, width: 0.46 * w, height: 0.34 * h)
                context.stroke(Path(roundedRect: roofRect, cornerRadius: 6), with: .color(stroke.opacity(0.55)), lineWidth: 0.95)

                // Side mirrors
                let leftMirror = Path(roundedRect: CGRect(x: 0.04 * w, y: 0.27 * h, width: 0.10 * w, height: 0.055 * h), cornerRadius: 3)
                let rightMirror = Path(roundedRect: CGRect(x: 0.86 * w, y: 0.27 * h, width: 0.10 * w, height: 0.055 * h), cornerRadius: 3)
                context.stroke(leftMirror, with: .color(stroke.opacity(0.72)), lineWidth: 1.0)
                context.stroke(rightMirror, with: .color(stroke.opacity(0.72)), lineWidth: 1.0)

                // Rear glass & tailgate line
                var rearGlass = Path()
                rearGlass.move(to: pt(0.27, 0.78))
                rearGlass.addLine(to: pt(0.73, 0.78))
                rearGlass.addLine(to: pt(0.77, 0.88))
                rearGlass.addQuadCurve(to: pt(0.23, 0.88), control: pt(0.50, 0.91))
                rearGlass.closeSubpath()
                context.stroke(rearGlass, with: .color(stroke.opacity(0.62)), lineWidth: 0.95)

                // Full-width rear lightbar accent
                var tailbar = Path()
                tailbar.move(to: pt(0.22, 0.93))
                tailbar.addQuadCurve(to: pt(0.78, 0.93), control: pt(0.50, 0.945))
                context.stroke(tailbar, with: .color(stroke.opacity(0.72)), lineWidth: 1.2)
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
            case .normal: return AuroraColor.success.opacity(0.70)
            case .warning: return AuroraColor.warning
            case .critical: return AuroraColor.danger
            }
        }()
        return RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(color)
            .frame(width: 4, height: 22)
    }
}
