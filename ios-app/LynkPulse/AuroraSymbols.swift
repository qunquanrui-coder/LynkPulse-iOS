import SwiftUI
import UIKit

// MARK: - 领驭 900 · 统一图标注册表
//
// 规则：
//   1. 默认线性（outline）图标；仅选中态、状态结果、播放类实心按钮使用 .fill。
//   2. 一个功能只对应一个符号，所有页面统一从这里读取。
//   3. 运行时检测：若某符号在当前系统不存在，自动回退到兼容符号，保证 iOS 16 不出现空白图标。

enum AuroraSymbol: String, CaseIterable {
    // 主导航
    case home, vehicle, connect, profile
    // 功能
    case remote, dashcam, lights, lightStudio, wallpaper
    case installer, market, apps, findCar, tools, toolsMenu
    // 操作
    case scan, share, alertThreshold, cleanCache, uninstall, deleteCache
    case refresh, download, edit, copy, export, externalLink
    // 状态 / 链路
    case offline, phone, secureService, diagnostics, version
    case warning, success, info, locked

    private var spec: (outline: String, filled: String, fallback: String) {
        switch self {
        case .home: return ("house", "house.fill", "house")
        case .vehicle: return ("car.side", "car.side.fill", "car")
        case .connect: return ("point.3.connected.trianglepath.dotted", "point.3.connected.trianglepath.dotted", "arrow.left.arrow.right")
        case .profile: return ("person.crop.circle", "person.crop.circle.fill", "person.circle")
        case .remote: return ("web.camera", "web.camera.fill", "video")
        case .dashcam: return ("record.circle", "record.circle.fill", "record.circle")
        case .lights: return ("light.beacon.max", "light.beacon.max.fill", "lightbulb")
        case .lightStudio: return ("wand.and.rays", "wand.and.rays", "wand.and.stars")
        case .wallpaper: return ("photo.stack", "photo.stack.fill", "photo.on.rectangle")
        case .installer: return ("square.and.arrow.down.on.square", "square.and.arrow.down.on.square.fill", "arrow.down.square")
        case .market: return ("bag", "bag.fill", "bag")
        case .apps: return ("square.grid.2x2", "square.grid.2x2.fill", "square.grid.2x2")
        case .findCar: return ("location.viewfinder", "location.viewfinder", "location")
        case .tools: return ("wrench.adjustable", "wrench.adjustable.fill", "wrench.and.screwdriver")
        case .toolsMenu: return ("circle.grid.2x2", "circle.grid.2x2.fill", "square.grid.2x2")
        case .scan: return ("qrcode.viewfinder", "qrcode.viewfinder", "qrcode")
        case .share: return ("square.and.arrow.up", "square.and.arrow.up.fill", "square.and.arrow.up")
        case .alertThreshold: return ("bell.badge", "bell.badge.fill", "bell")
        case .cleanCache: return ("bubbles.and.sparkles", "bubbles.and.sparkles.fill", "sparkles")
        case .uninstall: return ("trash", "trash.fill", "trash")
        case .deleteCache: return ("trash", "trash.fill", "trash")
        case .refresh: return ("arrow.clockwise", "arrow.clockwise", "arrow.clockwise")
        case .download: return ("icloud.and.arrow.down", "icloud.and.arrow.down.fill", "arrow.down.circle")
        case .edit: return ("square.and.pencil", "square.and.pencil", "pencil")
        case .copy: return ("doc.on.doc", "doc.on.doc.fill", "doc.on.doc")
        case .export: return ("square.and.arrow.up.on.square", "square.and.arrow.up.on.square.fill", "square.and.arrow.up")
        case .externalLink: return ("arrow.up.right", "arrow.up.right", "arrow.up.right")
        case .offline: return ("wifi.slash", "wifi.slash", "wifi.slash")
        case .phone: return ("iphone", "iphone", "iphone")
        case .secureService: return ("lock.shield", "lock.shield.fill", "lock.shield")
        case .diagnostics: return ("doc.text.magnifyingglass", "doc.text.magnifyingglass", "doc.text")
        case .version: return ("checkmark.seal", "checkmark.seal.fill", "checkmark.seal")
        case .warning: return ("exclamationmark.triangle", "exclamationmark.triangle.fill", "exclamationmark.triangle")
        case .success: return ("checkmark.circle", "checkmark.circle.fill", "checkmark.circle")
        case .info: return ("info.circle", "info.circle.fill", "info.circle")
        case .locked: return ("lock", "lock.fill", "lock")
        }
    }

    /// 线性（默认）符号名
    var outline: String { Self.resolve(spec.outline, fallback: spec.fallback) }

    /// 实心（选中 / 状态）符号名
    var filled: String { Self.resolve(spec.filled, fallback: outline) }

    func name(selected: Bool = false) -> String {
        selected ? filled : outline
    }

    // MARK: Availability cache

    private static var cache: [String: String] = [:]
    private static let lock = NSLock()

    private static func resolve(_ name: String, fallback: String) -> String {
        lock.lock()
        defer { lock.unlock() }
        if let hit = cache[name] { return hit }
        let resolved = UIImage(systemName: name) != nil ? name : fallback
        cache[name] = resolved
        return resolved
    }
}

// MARK: - SwiftUI helpers

extension Image {
    /// 统一入口：`Image(aurora: .remote)` / `Image(aurora: .home, selected: true)`
    init(aurora symbol: AuroraSymbol, selected: Bool = false) {
        self.init(systemName: symbol.name(selected: selected))
    }
}

extension Label where Title == Text, Icon == Image {
    init(_ title: String, aurora symbol: AuroraSymbol, selected: Bool = false) {
        self.init {
            Text(title)
        } icon: {
            Image(aurora: symbol, selected: selected)
        }
    }
}

// MARK: - Destination mapping

extension AppDestination {
    var symbol: AuroraSymbol {
        switch self {
        case .dashboard: return .home
        case .vehicleInfo: return .vehicle
        case .connect: return .connect
        case .profile: return .profile
        case .remote: return .remote
        case .lightShow: return .lights
        case .installer: return .installer
        case .dashcam: return .dashcam
        case .wallpaper: return .wallpaper
        case .carMarket: return .market
        case .carApps: return .apps
        case .lightStudio: return .lightStudio
        case .tools: return .tools
        }
    }
}
