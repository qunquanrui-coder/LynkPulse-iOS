import SwiftUI
import UIKit

// MARK: - 领驭 900 · 统一图标注册表（v2.2 暖沙流金双模定制 + SF Symbol 回退）
//
// 规则：
//   1. 核心 16 项功能入口（size >= 34 的 AuroraGlyphTile）自动渲染双模拉丝流金定制资产，
//      深浅色由 Assets.xcassets (Any / Dark) 原生无感切换。
//   2. 小尺寸、导航栏与辅助图标统一使用线性 SF Symbol；选中态/状态结果使用 .fill。
//   3. 运行时检测：若某 SF Symbol 在当前系统不存在，自动回退到 iOS 16 兼容符号。

enum AuroraSymbol: String, CaseIterable {
    // 主导航
    case home, vehicle, connect, profile
    // 核心功能
    case remote, dashcam, lights, lightStudio, wallpaper
    case rearClock, quickLight, fuelPrice, carUpdate
    case installer, market, apps, findCar, tools, toolsMenu
    // 操作
    case close, scan, share, alertThreshold, cleanCache, uninstall, deleteCache
    case refresh, download, edit, copy, export, externalLink, calendar
    case play, stop, search, folder, wifi, shieldCheck, key, cpu, grid
    // 状态 / 链路
    case offline, phone, secureService, diagnostics, version
    case warning, success, info, locked, videoOff, boltOff

    /// 16 枚「暖沙流金」拉丝微立体双模定制图标资产名（仅用于大尺寸功能卡片入口）
    var customAssetName: String? {
        switch self {
        case .remote: return "AuroraIcon_remote"
        case .installer: return "AuroraIcon_installer"
        case .lights: return "AuroraIcon_lights"
        case .dashcam: return "AuroraIcon_dashcam"
        case .wallpaper: return "AuroraIcon_wallpaper"
        case .lightStudio: return "AuroraIcon_lightStudio"
        case .findCar: return "AuroraIcon_findCar"
        case .market: return "AuroraIcon_market"
        case .scan: return "AuroraIcon_scan"
        case .tools: return "AuroraIcon_tools"
        case .vehicle: return "AuroraIcon_vehicle"
        case .diagnostics: return "AuroraIcon_diagnostics"
        case .rearClock: return "AuroraIcon_rearClock"
        case .quickLight: return "AuroraIcon_quickLight"
        case .fuelPrice: return "AuroraIcon_fuelPrice"
        case .carUpdate: return "AuroraIcon_carUpdate"
        default: return nil
        }
    }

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
        case .rearClock: return ("clock.badge.checkmark", "clock.badge.checkmark.fill", "clock")
        case .quickLight: return ("bolt.horizontal.circle", "bolt.horizontal.circle.fill", "bolt.fill")
        case .fuelPrice: return ("fuelpump", "fuelpump.fill", "fuelpump")
        case .carUpdate: return ("arrow.up.circle", "arrow.up.circle.fill", "arrow.up.circle")
        case .installer: return ("square.and.arrow.down.on.square", "square.and.arrow.down.on.square.fill", "arrow.down.square")
        case .market: return ("bag", "bag.fill", "bag")
        case .apps: return ("square.grid.2x2", "square.grid.2x2.fill", "square.grid.2x2")
        case .findCar: return ("location.viewfinder", "location.viewfinder", "location")
        case .tools: return ("wrench.adjustable", "wrench.adjustable.fill", "wrench.and.screwdriver")
        case .toolsMenu: return ("circle.grid.2x2", "circle.grid.2x2.fill", "square.grid.2x2")
        case .close: return ("xmark", "xmark", "xmark")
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
        case .calendar: return ("calendar", "calendar", "calendar")
        case .play: return ("play", "play.fill", "play.fill")
        case .stop: return ("stop", "stop.fill", "stop.fill")
        case .search: return ("magnifyingglass", "magnifyingglass", "magnifyingglass")
        case .folder: return ("folder", "folder.fill", "folder")
        case .wifi: return ("wifi", "wifi", "wifi")
        case .shieldCheck: return ("checkmark.shield", "checkmark.shield.fill", "checkmark.shield")
        case .key: return ("key", "key.fill", "key")
        case .cpu: return ("cpu", "cpu.fill", "cpu")
        case .grid: return ("circle.grid.3x3", "circle.grid.3x3.fill", "circle.grid.3x3")
        case .offline: return ("wifi.slash", "wifi.slash", "wifi.slash")
        case .phone: return ("iphone", "iphone", "iphone")
        case .secureService: return ("lock.shield", "lock.shield.fill", "lock.shield")
        case .diagnostics: return ("doc.text.magnifyingglass", "doc.text.magnifyingglass", "doc.text")
        case .version: return ("checkmark.seal", "checkmark.seal.fill", "checkmark.seal")
        case .warning: return ("exclamationmark.triangle", "exclamationmark.triangle.fill", "exclamationmark.triangle")
        case .success: return ("checkmark.circle", "checkmark.circle.fill", "checkmark.circle")
        case .info: return ("info.circle", "info.circle.fill", "info.circle")
        case .locked: return ("lock", "lock.fill", "lock")
        case .videoOff: return ("video.slash", "video.slash.fill", "video.slash")
        case .boltOff: return ("bolt.slash", "bolt.slash.fill", "bolt.slash")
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
