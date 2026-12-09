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

// MARK: - 领克 900 侧视工业手绘线稿（含破晓之光日行灯、悬浮车顶、门板饰条与多辐轮毂）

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

            // 1. Soft elliptical ground contact shadow + horizon baseline
            let shadowRect = CGRect(x: 0.08 * w, y: 0.845 * h, width: 0.84 * w, height: 0.045 * h)
            context.fill(Path(ellipseIn: shadowRect), with: .color(stroke.opacity(0.07)))

            var ground = Path()
            ground.move(to: pt(0.04, 0.868))
            ground.addLine(to: pt(0.96, 0.868))
            context.stroke(ground, with: .color(stroke.opacity(0.16)), lineWidth: 0.75)

            // 2. Sculpted flagship SUV outer silhouette
            var bodyPath = Path()
            // Front splitter -> upright fascia -> clamshell hood
            bodyPath.move(to: pt(0.075, 0.715))
            bodyPath.addQuadCurve(to: pt(0.052, 0.585), control: pt(0.048, 0.66))
            bodyPath.addQuadCurve(to: pt(0.078, 0.445), control: pt(0.052, 0.49))
            bodyPath.addQuadCurve(to: pt(0.285, 0.388), control: pt(0.155, 0.402))
            // Sleek A-pillar & long horizontal roof with subtle rear taper
            bodyPath.addQuadCurve(to: pt(0.425, 0.185), control: pt(0.358, 0.275))
            bodyPath.addQuadCurve(to: pt(0.485, 0.162), control: pt(0.450, 0.163))
            bodyPath.addLine(to: pt(0.838, 0.172))
            // Integrated roof spoiler & clean split tailgate
            bodyPath.addQuadCurve(to: pt(0.902, 0.205), control: pt(0.876, 0.175))
            bodyPath.addLine(to: pt(0.885, 0.232))
            bodyPath.addQuadCurve(to: pt(0.938, 0.435), control: pt(0.916, 0.325))
            bodyPath.addQuadCurve(to: pt(0.946, 0.625), control: pt(0.952, 0.525))
            bodyPath.addQuadCurve(to: pt(0.905, 0.718), control: pt(0.942, 0.698))
            // Rear wheel arch
            bodyPath.addLine(to: pt(0.848, 0.718))
            bodyPath.addQuadCurve(to: pt(0.755, 0.525), control: pt(0.838, 0.525))
            bodyPath.addQuadCurve(to: pt(0.662, 0.718), control: pt(0.672, 0.525))
            // Lower rocker sill
            bodyPath.addLine(to: pt(0.328, 0.718))
            // Front wheel arch
            bodyPath.addQuadCurve(to: pt(0.235, 0.525), control: pt(0.318, 0.525))
            bodyPath.addQuadCurve(to: pt(0.142, 0.718), control: pt(0.152, 0.525))
            bodyPath.addLine(to: pt(0.075, 0.715))

            let strokeScale = max(0.85, min(1.4, w / 220.0))
            context.fill(bodyPath, with: .color(stroke.opacity(0.045)))
            context.stroke(bodyPath, with: .color(stroke.opacity(0.90)), style: StrokeStyle(lineWidth: 1.30 * strokeScale, lineCap: .round, lineJoin: .round))

            // 3. Flush panoramic greenhouse & roof rail
            var roofRail = Path()
            roofRail.move(to: pt(0.475, 0.150))
            roofRail.addLine(to: pt(0.815, 0.158))
            context.stroke(roofRail, with: .color(stroke.opacity(0.42)), style: StrokeStyle(lineWidth: 0.9, lineCap: .round))

            var windowPath = Path()
            windowPath.move(to: pt(0.335, 0.388))
            windowPath.addQuadCurve(to: pt(0.448, 0.215), control: pt(0.392, 0.292))
            windowPath.addLine(to: pt(0.838, 0.222))
            windowPath.addLine(to: pt(0.892, 0.392))
            windowPath.addLine(to: pt(0.335, 0.388))
            context.fill(windowPath, with: .color(stroke.opacity(0.03)))
            context.stroke(windowPath, with: .color(stroke.opacity(0.66)), style: StrokeStyle(lineWidth: 1.0, lineJoin: .round))

            // Flush B / C pillars, door shut lines & Lynk 900 front-door vertical gill garnish
            var details = Path()
            details.move(to: pt(0.548, 0.218))
            details.addLine(to: pt(0.542, 0.389))
            details.move(to: pt(0.722, 0.220))
            details.addLine(to: pt(0.728, 0.391))
            // Door shut lines
            details.move(to: pt(0.542, 0.389))
            details.addLine(to: pt(0.538, 0.695))
            details.move(to: pt(0.728, 0.391))
            details.addQuadCurve(to: pt(0.678, 0.665), control: pt(0.720, 0.545))
            details.move(to: pt(0.352, 0.388))
            details.addLine(to: pt(0.344, 0.695))
            // Signature Lynk & Co 900 vertical front-door tech garnish
            details.move(to: pt(0.368, 0.445))
            details.addLine(to: pt(0.364, 0.645))
            context.stroke(details, with: .color(stroke.opacity(0.38)), lineWidth: 0.85)

            // Flag-mounted sleek side mirror
            let mirrorRect = CGRect(x: 0.345 * w, y: 0.346 * h, width: 0.040 * w, height: 0.042 * h)
            context.stroke(Path(roundedRect: mirrorRect, cornerRadius: 3), with: .color(stroke.opacity(0.72)), lineWidth: 0.95)

            // 4. Signature "破晓之光" DRL + Interactive Light Band + Shoulder Crease
            var lightAccents = Path()
            // Dawn-light vertical h-shaped DRL on front fender
            lightAccents.move(to: pt(0.105, 0.422))
            lightAccents.addQuadCurve(to: pt(0.175, 0.402), control: pt(0.132, 0.405))
            // Front interactive pixel light band
            lightAccents.move(to: pt(0.068, 0.478))
            lightAccents.addLine(to: pt(0.148, 0.476))
            // Rear wrap-around crystal tail-lamp bar
            lightAccents.move(to: pt(0.872, 0.468))
            lightAccents.addLine(to: pt(0.940, 0.468))
            context.stroke(lightAccents, with: .color(stroke.opacity(0.82)), style: StrokeStyle(lineWidth: 1.15, lineCap: .round))

            var bodyCreases = Path()
            // Continuous taut beltline
            bodyCreases.move(to: pt(0.150, 0.442))
            bodyCreases.addLine(to: pt(0.922, 0.440))
            // Sculpted lower rocker trim
            bodyCreases.move(to: pt(0.340, 0.658))
            bodyCreases.addLine(to: pt(0.652, 0.658))
            // Retractable flush door handles
            bodyCreases.move(to: pt(0.486, 0.472))
            bodyCreases.addLine(to: pt(0.522, 0.472))
            bodyCreases.move(to: pt(0.658, 0.472))
            bodyCreases.addLine(to: pt(0.694, 0.472))
            context.stroke(bodyCreases, with: .color(stroke.opacity(0.46)), style: StrokeStyle(lineWidth: 0.85, lineCap: .round))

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

                context.fill(Path(ellipseIn: tireRect), with: .color(stroke.opacity(0.055)))
                context.stroke(Path(ellipseIn: tireRect), with: .color(stroke.opacity(0.88)), lineWidth: 1.35)
                context.stroke(Path(ellipseIn: rimRect), with: .color(stroke.opacity(0.70)), lineWidth: 0.95)
                context.stroke(Path(ellipseIn: discRect), with: .color(stroke.opacity(0.24)), lineWidth: 0.7)
                context.stroke(Path(ellipseIn: hubRect), with: .color(stroke.opacity(0.75)), lineWidth: 0.9)

                var spokes = Path()
                for idx in 0..<10 {
                    let angle = CGFloat(idx) * (.pi * 2 / 10)
                    let twist = angle + 0.10
                    spokes.move(to: CGPoint(x: center.x + cos(angle) * rHub, y: center.y + sin(angle) * rHub))
                    spokes.addLine(to: CGPoint(x: center.x + cos(twist) * rRim, y: center.y + sin(twist) * rRim))
                }
                context.stroke(spokes, with: .color(stroke.opacity(0.45)), lineWidth: 0.75)
            }

            drawWheel(cx: 0.235, cy: 0.715)
            drawWheel(cx: 0.755, cy: 0.715)
        }
        .aspectRatio(2.38, contentMode: .fit)
        .accessibilityLabel("领克 900 侧面线图")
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
