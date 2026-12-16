import Foundation

// MARK: - Vehicle Pairing QR (`lightbox://pair?v=2&ticket=...`)

public struct VehiclePairingTicket: Equatable, Sendable {
    public let ticket: String
    public let version: Int

    public init(ticket: String, version: Int = 2) {
        self.ticket = ticket
        self.version = version
    }

    public static func parse(qrString: String) -> VehiclePairingTicket? {
        let trimmed = qrString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let components = URLComponents(string: trimmed),
              components.scheme?.lowercased() == "lightbox",
              components.host?.lowercased() == "pair",
              components.user == nil,
              components.password == nil,
              components.port == nil,
              components.fragment == nil,
              components.path.isEmpty || components.path == "/"
        else {
            return nil
        }

        let items = components.queryItems ?? []
        guard items.count == 2 else { return nil }
        var map: [String: String] = [:]
        for item in items {
            guard let value = item.value, map[item.name] == nil else { return nil }
            map[item.name] = value
        }
        guard map["v"] == "2",
              let ticket = map["ticket"],
              isValidTicket(ticket)
        else {
            return nil
        }
        return VehiclePairingTicket(ticket: ticket, version: 2)
    }

    public static func isValidTicket(_ ticket: String) -> Bool {
        guard (32...256).contains(ticket.count) else { return false }
        return ticket.unicodeScalars.allSatisfy { s in
            (s.value >= 48 && s.value <= 57) ||
            (s.value >= 65 && s.value <= 90) ||
            (s.value >= 97 && s.value <= 122) ||
            s.value == 95 || s.value == 45
        }
    }
}

// MARK: - Mobile v2 API Identity, Account & Bound Vehicle

public struct MobileInstallIdentity: Equatable, Codable, Sendable {
    public let installId: String
    public let installSecret: String
    public let stableDeviceHash: String

    public init(installId: String, installSecret: String, stableDeviceHash: String) {
        self.installId = installId
        self.installSecret = installSecret
        self.stableDeviceHash = stableDeviceHash
    }
}

public struct MobileAccountSession: Equatable, Codable, Sendable {
    public let accessToken: String
    public let accessExpiresAt: Int64
    public let refreshToken: String
    public let refreshExpiresAt: Int64
    public let deviceId: String

    public init(
        accessToken: String,
        accessExpiresAt: Int64,
        refreshToken: String,
        refreshExpiresAt: Int64,
        deviceId: String
    ) {
        self.accessToken = accessToken
        self.accessExpiresAt = accessExpiresAt
        self.refreshToken = refreshToken
        self.refreshExpiresAt = refreshExpiresAt
        self.deviceId = deviceId
    }

    public func isAccessValid(now: Int64 = Int64(Date().timeIntervalSince1970), leeway: Int64 = 60) -> Bool {
        accessExpiresAt > now + leeway
    }

    public func isRefreshValid(now: Int64 = Int64(Date().timeIntervalSince1970)) -> Bool {
        refreshExpiresAt > now
    }

    public static func parse(from dataObject: [String: Any]) throws -> MobileAccountSession {
        guard let accessToken = dataObject["access_token"] as? String, !accessToken.isEmpty,
              let refreshToken = dataObject["refresh_token"] as? String, !refreshToken.isEmpty,
              let device = dataObject["device"] as? [String: Any],
              let deviceId = device["id"] as? String, !deviceId.isEmpty
        else {
            throw MobileAPIError(httpStatus: 200, code: "INVALID_RESPONSE", serverMessage: "登录凭据字段缺失")
        }
        let accessExpiresAt = (dataObject["access_expires_at"] as? NSNumber)?.int64Value ?? 0
        let refreshExpiresAt = (dataObject["refresh_expires_at"] as? NSNumber)?.int64Value ?? 0
        return MobileAccountSession(
            accessToken: accessToken,
            accessExpiresAt: accessExpiresAt,
            refreshToken: refreshToken,
            refreshExpiresAt: refreshExpiresAt,
            deviceId: deviceId
        )
    }
}

public struct BoundVehicle: Equatable, Hashable, Codable, Identifiable, Sendable {
    public var id: String { bindingId }

    public let bindingId: String
    public let vehicleName: String
    public let lightboxVersion: String
    public let lightboxLatestVersion: String
    public let lightboxLatestVersionCode: Int
    public let lightboxLatestNotes: String
    public let lightboxUpdateAvailable: Bool

    public init(
        bindingId: String,
        vehicleName: String,
        lightboxVersion: String = "",
        lightboxLatestVersion: String = "",
        lightboxLatestVersionCode: Int = 0,
        lightboxLatestNotes: String = "",
        lightboxUpdateAvailable: Bool = false
    ) {
        self.bindingId = bindingId
        self.vehicleName = vehicleName
        self.lightboxVersion = lightboxVersion
        self.lightboxLatestVersion = lightboxLatestVersion
        self.lightboxLatestVersionCode = lightboxLatestVersionCode
        self.lightboxLatestNotes = lightboxLatestNotes
        self.lightboxUpdateAvailable = lightboxUpdateAvailable
    }

    public var displayName: String {
        Self.sanitizeVehicleName(vehicleName)
    }

    /// Replaces upstream server default `LIGHTBOX` prefixes with `领驭 900` while preserving vehicle suffix (e.g. `L946`).
    public static func sanitizeVehicleName(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "领驭 900" }
        let upper = trimmed.uppercased()
        if upper == "LIGHTBOX" || trimmed == "我的 LIGHTBOX" {
            return "领驭 900"
        }
        // Match patterns like "LIGHTBOX · L946", "LIGHTBOX - L946", "LIGHTBOX L946"
        if let regex = try? NSRegularExpression(pattern: "(?i)^(?:我的\\s*)?LIGHTBOX(?:\\s*MAX)?\\s*([·\\-·•/|\\s]+)?(.*)$") {
            let ns = trimmed as NSString
            let range = NSRange(location: 0, length: ns.length)
            if let match = regex.firstMatch(in: trimmed, options: [], range: range) {
                let suffix = match.range(at: 2).location != NSNotFound
                    ? ns.substring(with: match.range(at: 2)).trimmingCharacters(in: .whitespacesAndNewlines)
                    : ""
                return suffix.isEmpty ? "领驭 900" : "领驭 900 · \(suffix)"
            }
        }
        return trimmed.replacingOccurrences(of: "LIGHTBOX", with: "领驭 900", options: .caseInsensitive)
    }

    public static func parse(from dict: [String: Any], fallbackName: String = "领驭 900") -> BoundVehicle? {
        guard let bindingId = dict["binding_id"] as? String, !bindingId.isEmpty else {
            return nil
        }
        let rawName = (dict["vehicle_name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let vehicleName = (rawName?.isEmpty == false) ? rawName! : fallbackName
        let version = (dict["lightbox_version"] as? String) ?? ""
        let latestVersion = (dict["lightbox_latest_version"] as? String) ?? ""
        let latestCode = (dict["lightbox_latest_version_code"] as? NSNumber)?.intValue ?? 0
        let latestNotes = (dict["lightbox_latest_notes"] as? String) ?? ""
        let updateAvailable = (dict["lightbox_update_available"] as? Bool) ?? false
        return BoundVehicle(
            bindingId: bindingId,
            vehicleName: vehicleName,
            lightboxVersion: version,
            lightboxLatestVersion: latestVersion,
            lightboxLatestVersionCode: latestCode,
            lightboxLatestNotes: latestNotes,
            lightboxUpdateAvailable: updateAvailable
        )
    }
}

public struct MobileAPIError: Error, LocalizedError, Equatable, Sendable {
    public let httpStatus: Int
    public let code: String
    public let serverMessage: String

    public init(httpStatus: Int, code: String, serverMessage: String) {
        self.httpStatus = httpStatus
        self.code = code
        self.serverMessage = serverMessage
    }

    public var errorDescription: String? {
        let trimmed = serverMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        switch httpStatus {
        case 401:
            return "本机安全凭据已失效，请重新扫描车机绑定二维码。"
        case 403:
            if trimmed.contains("远程查看") || trimmed.contains("LIGHTBOX") || !trimmed.isEmpty {
                return trimmed
            }
            return "当前手机无权访问该车辆。"
        case 404:
            return trimmed.isEmpty ? "配对票据或车辆绑定不存在。" : trimmed
        case 409:
            return trimmed.isEmpty ? "二维码已使用，或车辆绑定数量已达上限。" : trimmed
        case 410:
            if trimmed.contains("取消") || trimmed.localizedCaseInsensitiveContains("cancel") {
                return "车机已取消本次配对，请在车机重新生成二维码。"
            }
            return "配对二维码已过期，请在车机刷新后重扫。"
        case 429:
            return trimmed.contains("时长") ? trimmed : "操作过于频繁，请稍后重试。"
        case 503:
            return "车辆安全服务暂时不可用，请稍后重试。"
        default:
            return trimmed.isEmpty ? "服务返回错误（HTTP \(httpStatus), \(code)）。" : trimmed
        }
    }
}

public enum MobileAPIEnvelope {
    public static func unwrapData(from body: Data, httpStatus: Int) throws -> Any {
        guard let root = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else {
            throw MobileAPIError(
                httpStatus: httpStatus,
                code: "INVALID_RESPONSE",
                serverMessage: httpStatus == 503 ? "服务未配置" : "服务返回了无效数据"
            )
        }
        let codeNum = (root["code"] as? NSNumber)?.intValue ?? -1
        if (200..<300).contains(httpStatus), codeNum == 0 {
            return root["data"] ?? NSNull()
        }
        let codeStr: String
        if let s = root["code"] as? String, !s.isEmpty {
            codeStr = s
        } else if let n = root["code"] as? NSNumber {
            codeStr = n.stringValue
        } else {
            codeStr = String(httpStatus)
        }
        let msg = (root["msg"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let detail = (root["detail"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let message = (msg?.isEmpty == false ? msg : detail) ?? ""
        throw MobileAPIError(httpStatus: httpStatus, code: codeStr, serverMessage: message)
    }

    /// `/vehicles` may return a bare array or wrap it as `{vehicles|items|list: [...]}`.
    public static func extractObjectList(_ raw: Any, keys: [String] = ["vehicles", "items", "list", "bindings"]) -> [[String: Any]]? {
        if let list = raw as? [[String: Any]] { return list }
        if let dict = raw as? [String: Any] {
            for key in keys {
                if let list = dict[key] as? [[String: Any]] { return list }
            }
            if dict["binding_id"] != nil { return [dict] }
        }
        return nil
    }

    /// Feedback/receipt ids are numeric in v2 but tolerate string ids from future servers.
    public static func extractIdentifier(_ raw: Any?) -> String? {
        if let n = raw as? NSNumber { return n.stringValue }
        if let s = (raw as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty { return s }
        return nil
    }
}

// MARK: - RTC / Control Session Ticket

public struct RTCSessionTicket: Equatable, Sendable {
    public let wsURL: URL
    public let wsFallbackURL: URL
    public let wsToken: String
    public let expiresAt: Int64
    public let telemetryURL: URL
    public let telemetryFallbackURL: URL
    public let purpose: String
    public let remotePlan: String
    public let quality: Int
    public let dailyLimitSec: Int
    public let dailyUsedSec: Int
    public let dailyRemainingSec: Int
    public let sessionLimitSec: Int

    public static func parse(
        from dataObject: [String: Any],
        bindingId: String,
        requestedPurpose: String,
        requestedQuality: Int
    ) throws -> RTCSessionTicket {
        let wsPath = (dataObject["ws_path"] as? String) ?? "/rtc-v2"
        guard wsPath == "/rtc-v2" else {
            throw MobileAPIError(httpStatus: 200, code: "INVALID_WS_PATH", serverMessage: "服务端返回了非预期的安全会话地址：\(wsPath)")
        }
        guard let wsToken = dataObject["ws_token"] as? String, !wsToken.isEmpty else {
            throw MobileAPIError(httpStatus: 200, code: "MISSING_WS_TOKEN", serverMessage: "服务端未返回安全会话令牌")
        }
        let expiresAt = (dataObject["expires_at"] as? NSNumber)?.int64Value ?? 0
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        let encodedBinding = bindingId.addingPercentEncoding(withAllowedCharacters: allowed) ?? bindingId

        guard let wsURL = URL(string: "wss://api.xuewan.uk\(wsPath)"),
              let wsFallbackURL = URL(string: "wss://119.91.117.52:8444\(wsPath)"),
              let telemetryURL = URL(string: "https://api.xuewan.uk/api/mobile/v2/vehicles/\(encodedBinding)/rtc-telemetry"),
              let telemetryFallbackURL = URL(string: "https://119.91.117.52:8444/api/mobile/v2/vehicles/\(encodedBinding)/rtc-telemetry")
        else {
            throw MobileAPIError(httpStatus: 200, code: "INVALID_URL", serverMessage: "无法构造安全信令地址")
        }

        let purpose = (dataObject["purpose"] as? String) ?? requestedPurpose
        let remotePlan = (dataObject["remote_plan"] as? String) ?? (requestedPurpose == "view" ? "smooth" : "control")
        let quality = (dataObject["quality"] as? NSNumber)?.intValue ?? requestedQuality
        return RTCSessionTicket(
            wsURL: wsURL,
            wsFallbackURL: wsFallbackURL,
            wsToken: wsToken,
            expiresAt: expiresAt,
            telemetryURL: telemetryURL,
            telemetryFallbackURL: telemetryFallbackURL,
            purpose: purpose,
            remotePlan: remotePlan,
            quality: quality,
            dailyLimitSec: (dataObject["daily_limit_sec"] as? NSNumber)?.intValue ?? 0,
            dailyUsedSec: (dataObject["daily_used_sec"] as? NSNumber)?.intValue ?? 0,
            dailyRemainingSec: (dataObject["daily_remaining_sec"] as? NSNumber)?.intValue ?? 0,
            sessionLimitSec: (dataObject["session_limit_sec"] as? NSNumber)?.intValue ?? 0
        )
    }
}

// MARK: - Vehicle Control & Light Show Library (`/rtc-v2` mode=control)

public struct ControlCapabilities: Equatable, Sendable {
    public static let whitelist: [String: Set<String>] = [
        "lights": ["status", "resume", "pause", "stop_all", "apply_builtin"],
        "lights.scene": ["clear", "set_gaze"],
        "lights.library": ["catalog", "play", "stop"],
        "wallpaper": ["status"],
        "dashcam": ["status", "start", "stop"],
        "find_car": ["announce"],
        "vehicle_info": ["status"]
    ]

    public let supported: [String: Set<String>]

    public init(supported: [String: Set<String>] = [:]) {
        self.supported = supported
    }

    public static func isWhitelisted(capability: String, action: String) -> Bool {
        whitelist[capability]?.contains(action) ?? false
    }

    public func supports(capability: String, action: String) -> Bool {
        supported[capability]?.contains(action) ?? false
    }

    public static func parse(from raw: Any?) -> ControlCapabilities {
        var result: [String: Set<String>] = [:]
        func add(_ cap: String, _ act: String) {
            guard isWhitelisted(capability: cap, action: act) else { return }
            result[cap, default: []].insert(act)
        }
        func addDotOrColon(_ entry: String) {
            let trimmed = entry.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let idx = trimmed.lastIndex(where: { $0 == ":" || $0 == "." }) else { return }
            let cap = String(trimmed[..<idx])
            let act = String(trimmed[trimmed.index(after: idx)...])
            add(cap, act)
        }

        if let dict = raw as? [String: Any] {
            for (key, value) in dict where key != "t" {
                if let arr = value as? [String] {
                    for action in arr { add(key, action) }
                } else if let nested = value as? [String: Any] {
                    for (action, enabled) in nested where (enabled as? Bool) == true {
                        add(key, action)
                    }
                } else if let str = value as? String {
                    add(key, str)
                }
            }
        } else if let arr = raw as? [Any] {
            for item in arr {
                if let str = item as? String {
                    addDotOrColon(str)
                } else if let dict = item as? [String: Any] {
                    let cap = (dict["capability"] as? String) ?? (dict["id"] as? String) ?? ""
                    if let actions = dict["actions"] as? [String] {
                        for action in actions { add(cap, action) }
                    }
                }
            }
        } else if let str = raw as? String {
            addDotOrColon(str)
        }

        return ControlCapabilities(supported: result)
    }
}

public struct LightLibraryItem: Identifiable, Equatable, Hashable, Codable, Sendable {
    public let id: String
    public let key: String
    public let label: String
    public let type: String
    public let source: String
    public let isFactory: Bool

    public init(id: String, key: String, label: String, type: String, source: String, isFactory: Bool) {
        self.id = id
        self.key = key
        self.label = label
        self.type = type
        self.source = source
        self.isFactory = isFactory
    }

    public var sourceLabel: String {
        if isFactory || source == "factory" { return "原厂" }
        switch source {
        case "builtin": return "系统自带"
        case "market": return "灯语市场"
        case "ai": return "AI 创作"
        case "import": return "本地导入"
        default: return source
        }
    }

    public var typeLabel: String {
        switch type {
        case "static": return "静态"
        case "dynamic": return "动态"
        case "realtime": return "实时"
        case "blast": return "爆闪"
        case "gaze": return "注视"
        default: return type
        }
    }

    public var isGazeStyle: Bool {
        type == "gaze"
    }

    public static func parseLibrary(from raw: Any?) -> (revision: String, items: [LightLibraryItem]) {
        let dict = raw as? [String: Any]
        let rawItems: [[String: Any]]
        if let d = dict, let arr = (d["items"] ?? d["lightLibrary"]) as? [[String: Any]] {
            rawItems = arr
        } else if let arr = raw as? [[String: Any]] {
            rawItems = arr
        } else {
            return ("", [])
        }

        let validTypes: Set<String> = ["static", "dynamic", "realtime", "blast", "gaze"]
        let validSources: Set<String> = ["builtin", "market", "ai", "import", "factory"]

        var seen: Set<String> = []
        var items: [LightLibraryItem] = []
        for entry in rawItems.prefix(500) {
            let id = (entry["id"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let key = (entry["key"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let rawLabel = (entry["label"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let label = String(rawLabel.prefix(64))
            let type = (entry["type"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let source = (entry["source"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let factory = (entry["factory"] as? Bool) ?? (source == "factory")

            guard (3...160).contains(id.count),
                  (1...96).contains(key.count),
                  !label.isEmpty,
                  validTypes.contains(type),
                  validSources.contains(source),
                  seen.insert(id).inserted
            else {
                continue
            }
            items.append(LightLibraryItem(id: id, key: key, label: label, type: type, source: source, isFactory: factory))
        }
        let revision = String(((dict?["revision"] as? String) ?? "").prefix(32))
        return (revision, items)
    }
}

/// Built-in car light effects announced in `authok.catalog`, applied via `lights.apply_builtin {key}`.
public struct BuiltinLightPreset: Identifiable, Equatable, Hashable, Sendable {
    public var id: String { key }
    public let key: String
    public let label: String

    public init(key: String, label: String) {
        self.key = key
        self.label = label
    }

    private static func isValidKey(_ key: String) -> Bool {
        guard (1...96).contains(key.count) else { return false }
        return key.unicodeScalars.allSatisfy { s in
            CharacterSet.alphanumerics.contains(s) || s == "_" || s == "-" || s == "." || s == ":"
        }
    }

    /// Lenient parser accepting `[{key,label}]`, `{items|builtins|effects: [...]}`, `{key: label}` or `["key"]`.
    public static func parseCatalog(from raw: Any?) -> [BuiltinLightPreset] {
        var result: [BuiltinLightPreset] = []
        var seen: Set<String> = []

        func append(key rawKey: String?, label rawLabel: String?) {
            let key = (rawKey ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard isValidKey(key), seen.insert(key).inserted else { return }
            let label = String(((rawLabel ?? "").trimmingCharacters(in: .whitespacesAndNewlines)).prefix(48))
            result.append(BuiltinLightPreset(key: key, label: label.isEmpty ? key : label))
        }

        func parseArray(_ arr: [Any]) {
            for entry in arr.prefix(200) {
                if let str = entry as? String {
                    append(key: str, label: nil)
                } else if let dict = entry as? [String: Any] {
                    if let enabled = dict["enabled"] as? Bool, !enabled { continue }
                    let key = (dict["key"] as? String) ?? (dict["id"] as? String) ?? (dict["name"] as? String)
                    let label = (dict["label"] as? String) ?? (dict["title"] as? String) ?? (dict["name"] as? String)
                    append(key: key, label: label)
                }
            }
        }

        if let arr = raw as? [Any] {
            parseArray(arr)
        } else if let dict = raw as? [String: Any] {
            if let arr = (dict["items"] ?? dict["builtins"] ?? dict["builtin"] ?? dict["effects"]) as? [Any] {
                parseArray(arr)
            } else {
                for (key, value) in dict.sorted(by: { $0.key < $1.key }) where key != "revision" && key != "t" {
                    if let label = value as? String {
                        append(key: key, label: label)
                    } else if let nested = value as? [String: Any] {
                        append(key: key, label: (nested["label"] as? String) ?? (nested["title"] as? String))
                    }
                }
            }
        }
        return result
    }
}

// MARK: - 10 Light Scene Slots, 24-Item Built-in Whitelist, Nested Gaze & Wallpaper Status

public enum LightDisplaySide: String, CaseIterable, Identifiable, Equatable, Hashable, Sendable {
    case both = "both"
    case front = "front"
    case rear = "rear"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .both: return "前后屏同步"
        case .front: return "仅前屏"
        case .rear: return "仅后屏"
        }
    }
}

public enum LightSceneSlot: String, CaseIterable, Identifiable, Equatable, Hashable, Sendable {
    case base
    case hazard
    case turn
    case pilot
    case park
    case autohold
    case gaze
    case drive
    case reverse
    case emergency

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .base: return "随速 / 基础灯语"
        case .hazard: return "双闪灯语"
        case .turn: return "转向灯语"
        case .pilot: return "智驾灯语"
        case .park: return "驻车灯语"
        case .autohold: return "AUTO HOLD"
        case .gaze: return "注视灯语"
        case .drive: return "行车灯语"
        case .reverse: return "倒车灯语"
        case .emergency: return "紧急灯语"
        }
    }

    public var defaultSubtitle: String {
        switch self {
        case .base: return "日常行驶与基础常驻灯语"
        case .hazard: return "双闪开启时自动响应"
        case .turn: return "打转向灯时自动响应"
        case .pilot: return "跟随 NOA / ICC 智驾状态触发"
        case .park: return "驻车与哨兵场景"
        case .autohold: return "制动保持场景"
        case .gaze: return "仅在 P 挡与 AUTO HOLD 生效，可分别启用"
        case .drive: return "行车时播放配置的灯语"
        case .reverse: return "倒车场景自动响应"
        case .emergency: return "高优先级安全场景"
        }
    }

    public var systemImage: String {
        switch self {
        case .base: return "sun.max"
        case .hazard: return "exclamationmark.triangle"
        case .turn: return "arrow.up.right"
        case .pilot: return "circle.circle"
        case .park: return "p.square"
        case .autohold: return "a.square"
        case .gaze: return "eye.circle"
        case .drive: return "waveform.path"
        case .reverse: return "r.square"
        case .emergency: return "exclamationmark"
        }
    }

    /// Strict 24-item scene-scoped built-in whitelist enforced by the car head unit.
    public var builtinWhitelistKeys: [String] {
        switch self {
        case .base: return ["ecg", "flame", "warp", "pulse", "storm"]
        case .drive: return ["ecg", "flame", "warp", "pulse", "storm"]
        case .turn: return ["turn_meteor", "turn_lightning", "turn_rocket", "turn_glitch"]
        case .hazard: return ["hazard_slow"]
        case .pilot: return ["pilot_lane", "pilot_lidar", "pilot_route"]
        case .park: return ["park_breathe", "park_stars", "park_shield"]
        case .autohold: return ["park_breathe", "park_stars", "park_shield"]
        case .gaze, .reverse, .emergency: return []
        }
    }

    public var supportsBuiltinApply: Bool {
        !builtinWhitelistKeys.isEmpty
    }

    /// Reverse and emergency are not in the built-in apply whitelist and play from the car light library.
    public var usesLibraryPlaybackOnly: Bool {
        self == .reverse || self == .emergency
    }

    public var isGaze: Bool {
        self == .gaze
    }

    public func supportsBuiltinKey(_ key: String) -> Bool {
        builtinWhitelistKeys.contains(key)
    }

    public static func defaultBuiltinLabel(for key: String) -> String {
        switch key {
        case "ecg": return "心跳律动"
        case "flame": return "烈焰流光"
        case "warp": return "星际跃迁"
        case "pulse": return "脉冲星环"
        case "storm": return "雷霆风暴"
        case "turn_meteor": return "流星风暴"
        case "turn_lightning": return "闪电转向"
        case "turn_rocket": return "火箭推进"
        case "turn_glitch": return "故障赛博"
        case "hazard_slow": return "双闪慢闪"
        case "pilot_lane": return "车道领航"
        case "pilot_lidar": return "雷达智驾"
        case "pilot_route": return "路径巡航"
        case "park_breathe": return "呼吸驻车"
        case "park_stars": return "星河驻车"
        case "park_shield": return "守护之盾"
        default: return key
        }
    }
}

public struct GazeStyleOption: Identifiable, Equatable, Hashable, Sendable {
    /// Always stores the bare resource `key` (e.g. `gaze_cat` or `pk_xxx`), never the composite `gaze:source:key` id.
    public let id: String
    public let label: String
    public let sourceTag: String

    public init(id: String, label: String, sourceTag: String = "内置") {
        self.id = id
        self.label = label
        self.sourceTag = sourceTag
    }

    /// Exact 7 built-in gaze styles enforced by the car head-unit whitelist.
    public static let builtinDefaults: [GazeStyleOption] = [
        GazeStyleOption(id: "gaze_blade", label: "锋芒", sourceTag: "原厂内置"),
        GazeStyleOption(id: "gaze_cat", label: "探头小猫", sourceTag: "原厂内置"),
        GazeStyleOption(id: "gaze_fox", label: "雪原灵狐", sourceTag: "原厂内置"),
        GazeStyleOption(id: "gaze_wisp", label: "云朵幽灵", sourceTag: "原厂内置"),
        GazeStyleOption(id: "gaze_ufo", label: "星际访客", sourceTag: "原厂内置"),
        GazeStyleOption(id: "gaze_seal", label: "极地小海豹", sourceTag: "原厂内置"),
        GazeStyleOption(id: "gaze_owl", label: "星瞳猫头鹰", sourceTag: "原厂内置")
    ]

    /// Extracts the bare `key` if a composite `type:source:key` identifier was passed.
    public static func normalizeStyleKey(_ raw: String?) -> String {
        let trimmed = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        let parts = trimmed.split(separator: ":", omittingEmptySubsequences: false)
        if parts.count >= 3 && parts[0] == "gaze" {
            return parts.dropFirst(2).joined(separator: ":")
        }
        return trimmed
    }

    /// Resolves accurate display name for a gaze style key.
    /// Market styles must be looked up from `lightLibrary` first because the car's `gaze.label` falls back to "锋芒" for non-builtin keys.
    public static func resolveDisplayLabel(
        styleKey rawStyle: String?,
        in library: [LightLibraryItem],
        fallbackGazeLabel: String?
    ) -> String? {
        let key = normalizeStyleKey(rawStyle)
        if !key.isEmpty {
            if let catalogMatch = library.first(where: { $0.isGazeStyle && $0.key == key }) {
                return catalogMatch.label
            }
            if let builtinMatch = builtinDefaults.first(where: { $0.id == key }) {
                return builtinMatch.label
            }
            // Non-builtin key not yet in catalog: show key rather than trusting misleading "锋芒" fallback
            let fb = (fallbackGazeLabel ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !fb.isEmpty && fb != "锋芒" {
                return fb
            }
            return key
        }
        let fb = (fallbackGazeLabel ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return fb.isEmpty ? nil : fb
    }

    /// Combines the 7 built-in gaze styles with any installed market/import/AI `type == "gaze"` items from `lightLibrary`.
    public static func mergedOptions(
        from library: [LightLibraryItem],
        currentStyle: String?
    ) -> [GazeStyleOption] {
        var result = builtinDefaults
        var seenKeys = Set(result.map(\.id))

        for item in library where item.isGazeStyle {
            let key = normalizeStyleKey(item.key)
            guard !key.isEmpty, seenKeys.insert(key).inserted else { continue }
            result.append(GazeStyleOption(id: key, label: item.label, sourceTag: item.sourceLabel))
        }

        let currentKey = normalizeStyleKey(currentStyle)
        if !currentKey.isEmpty && seenKeys.insert(currentKey).inserted {
            result.append(GazeStyleOption(id: currentKey, label: "\(currentKey)（当前车机）", sourceTag: "已安装"))
        }
        return result
    }
}

public struct LightSceneSlotState: Equatable, Sendable {
    public let slot: LightSceneSlot
    public let configured: Bool
    public let label: String?
    public let frontLabel: String?
    public let rearLabel: String?

    public init(
        slot: LightSceneSlot,
        configured: Bool,
        label: String?,
        frontLabel: String?,
        rearLabel: String?
    ) {
        self.slot = slot
        self.configured = configured
        self.label = label
        self.frontLabel = frontLabel
        self.rearLabel = rearLabel
    }

    public var displaySummary: String {
        let f = frontLabel?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let r = rearLabel?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let l = label?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !f.isEmpty && !r.isEmpty && f != r {
            return "前屏 · \(f) / 后屏 · \(r)"
        }
        if !l.isEmpty {
            return l
        }
        if !f.isEmpty {
            return "前屏 · \(f)"
        }
        if !r.isEmpty {
            return "后屏 · \(r)"
        }
        return configured ? "已配置" : slot.defaultSubtitle
    }

    public var hasCustomValue: Bool {
        let f = frontLabel?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let r = rearLabel?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let l = label?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return configured || !l.isEmpty || !f.isEmpty || !r.isEmpty
    }
}

public struct LightGazeState: Equatable, Sendable {
    public let configured: Bool
    public let label: String?
    public let park: Bool
    public let autohold: Bool
    public let style: String?

    public static let empty = LightGazeState(configured: false, label: nil, park: false, autohold: false, style: nil)

    public init(configured: Bool, label: String?, park: Bool, autohold: Bool, style: String?) {
        self.configured = configured
        self.label = label
        self.park = park
        self.autohold = autohold
        self.style = style
    }

    public var isEnabled: Bool {
        park || autohold
    }

    public var displaySummary: String {
        formattedSummary(using: [])
    }

    public func formattedSummary(using library: [LightLibraryItem]) -> String {
        let name = GazeStyleOption.resolveDisplayLabel(
            styleKey: style,
            in: library,
            fallbackGazeLabel: label
        )
        var triggers: [String] = []
        if park { triggers.append("P 挡") }
        if autohold { triggers.append("AUTO HOLD") }
        let statusText = triggers.isEmpty ? "未启用" : "\(triggers.joined(separator: " / "))已启用"
        if let name {
            return "\(name) · \(statusText)"
        }
        return configured ? statusText : LightSceneSlot.gaze.defaultSubtitle
    }
}

public struct LightScenesSnapshot: Equatable, Sendable {
    public let configured: Bool
    public let paused: Bool
    public let active: Bool
    public let activeSceneKey: String?
    public let activeLabel: String?
    public let origin: String?
    public let slots: [LightSceneSlot: LightSceneSlotState]
    public let gaze: LightGazeState

    public static let empty = LightScenesSnapshot(
        configured: false,
        paused: false,
        active: false,
        activeSceneKey: nil,
        activeLabel: nil,
        origin: nil,
        slots: [:],
        gaze: .empty
    )

    public func state(for slot: LightSceneSlot) -> LightSceneSlotState {
        slots[slot] ?? LightSceneSlotState(slot: slot, configured: false, label: nil, frontLabel: nil, rearLabel: nil)
    }

    public func subtitle(for slot: LightSceneSlot, library: [LightLibraryItem] = []) -> String {
        if slot == .gaze {
            return gaze.formattedSummary(using: library)
        }
        return state(for: slot).displaySummary
    }

    public var configuredCount: Int {
        var count = 0
        for slot in LightSceneSlot.allCases {
            if slot == .gaze {
                if gaze.configured || gaze.isEnabled { count += 1 }
            } else if state(for: slot).hasCustomValue {
                count += 1
            }
        }
        return count
    }

    public static func parse(from flatState: [String: String]) -> LightScenesSnapshot {
        guard !flatState.isEmpty else { return .empty }
        let lowerMap = Dictionary(
            flatState.map { ($0.key.lowercased(), $0.value.trimmingCharacters(in: .whitespacesAndNewlines)) },
            uniquingKeysWith: { _, new in new }
        )

        func boolVal(_ keys: [String]) -> Bool {
            for k in keys {
                if let raw = lowerMap[k.lowercased()] {
                    let norm = raw.lowercased()
                    if norm == "true" || norm == "1" || norm == "yes" { return true }
                    if norm == "false" || norm == "0" || norm == "no" { return false }
                }
            }
            return false
        }

        func strVal(_ keys: [String]) -> String? {
            for k in keys {
                if let raw = lowerMap[k.lowercased()], !raw.isEmpty, raw != "null", raw != "<null>" {
                    return raw
                }
            }
            return nil
        }

        var parsedSlots: [LightSceneSlot: LightSceneSlotState] = [:]
        for slot in LightSceneSlot.allCases where slot != .gaze {
            let key = slot.rawValue
            let p1 = "lights.scenes.\(key)."
            let p2 = "scenes.\(key)."
            let configured = boolVal(["\(p1)configured", "\(p2)configured"])
            let label = strVal(["\(p1)label", "\(p2)label"])
            let frontLabel = strVal(["\(p1)frontlabel", "\(p2)frontlabel", "\(p1)front_label", "\(p2)front_label"])
            let rearLabel = strVal(["\(p1)rearlabel", "\(p2)rearlabel", "\(p1)rear_label", "\(p2)rear_label"])
            parsedSlots[slot] = LightSceneSlotState(
                slot: slot,
                configured: configured,
                label: label,
                frontLabel: frontLabel,
                rearLabel: rearLabel
            )
        }

        let g1 = "lights.scenes.gaze."
        let g2 = "scenes.gaze."
        let gaze = LightGazeState(
            configured: boolVal(["\(g1)configured", "\(g2)configured"]),
            label: strVal(["\(g1)label", "\(g2)label"]),
            park: boolVal(["\(g1)park", "\(g2)park"]),
            autohold: boolVal(["\(g1)autohold", "\(g2)autohold", "\(g1)auto_hold", "\(g2)auto_hold"]),
            style: strVal(["\(g1)style", "\(g2)style"])
        )

        return LightScenesSnapshot(
            configured: boolVal(["lights.configured", "configured"]),
            paused: boolVal(["lights.paused", "paused"]),
            active: boolVal(["lights.active", "active"]),
            activeSceneKey: strVal(["lights.scene", "scene"]),
            activeLabel: strVal(["lights.label", "label"]),
            origin: strVal(["lights.origin", "origin"]),
            slots: parsedSlots,
            gaze: gaze
        )
    }
}

public struct WallpaperStatusSnapshot: Equatable, Sendable {
    public let selected: String?
    public let enabled: Bool?
    public let active: Bool?
    public let type: String?
    public let authorized: Bool?

    public static let empty = WallpaperStatusSnapshot(
        selected: nil,
        enabled: nil,
        active: nil,
        type: nil,
        authorized: nil
    )

    public var hasData: Bool {
        selected != nil || enabled != nil || active != nil || type != nil || authorized != nil
    }

    public var friendlyType: String {
        guard let t = type?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty else { return "未知" }
        switch t.lowercased() {
        case "video", "mp4", "dynamic": return "动态视频壁纸"
        case "image", "static", "photo": return "静态壁纸"
        case "builtin", "system": return "内置壁纸"
        case "custom", "local", "user": return "自定义壁纸"
        default: return t
        }
    }

    public var summaryText: String {
        guard hasData else { return "暂未同步壁纸状态" }
        if let selected, !selected.isEmpty {
            if active == true { return "\(selected) · 运行中" }
            if enabled == true { return "\(selected) · 已启用" }
            return selected
        }
        if active == true { return "动态壁纸运行中" }
        if enabled == true { return "壁纸服务已启用" }
        if enabled == false { return "壁纸服务未启用" }
        return "已获取车机壁纸信息"
    }

    public static func parse(from flatState: [String: String]) -> WallpaperStatusSnapshot {
        guard !flatState.isEmpty else { return .empty }
        let lowerMap = Dictionary(
            flatState.map { ($0.key.lowercased(), $0.value.trimmingCharacters(in: .whitespacesAndNewlines)) },
            uniquingKeysWith: { _, new in new }
        )

        func strVal(_ keys: [String]) -> String? {
            for k in keys {
                if let raw = lowerMap[k], !raw.isEmpty, raw != "null", raw != "<null>" {
                    return raw
                }
            }
            return nil
        }

        func boolVal(_ keys: [String]) -> Bool? {
            for k in keys {
                if let raw = lowerMap[k]?.lowercased() {
                    if raw == "true" || raw == "1" || raw == "yes" { return true }
                    if raw == "false" || raw == "0" || raw == "no" { return false }
                }
            }
            return nil
        }

        return WallpaperStatusSnapshot(
            selected: strVal(["wallpaper.selected", "wallpaper.name", "wallpaper.label", "wallpaper.current"]),
            enabled: boolVal(["wallpaper.enabled"]),
            active: boolVal(["wallpaper.active", "wallpaper.running"]),
            type: strVal(["wallpaper.type", "wallpaper.kind"]),
            authorized: boolVal(["wallpaper.authorized", "wallpaper.permission"])
        )
    }
}

public enum ControlProtocolCodec {
    /// Finds the light configuration revision required by `apply_builtin` / `lights.scene.*`
    /// regardless of whether the car reported it at top level or nested under `lights.` / `state.`.
    public static func configRevision(in state: [String: String]) -> String? {
        let preferred = ["configRevision", "lights.configRevision", "config_revision", "lights.config_revision"]
        for key in preferred {
            if let value = state[key]?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty {
                return value
            }
        }
        let fallback = state
            .filter { key, value in
                let leaf = key.split(separator: ".").last.map(String.init)?.lowercased() ?? ""
                return (leaf == "configrevision" || leaf == "config_revision")
                    && !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            }
            .sorted { $0.key.count < $1.key.count }
            .first
        return fallback?.value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Translates car control rejections (including parking safety checks) into clear owner-facing text.
    public static func friendlyControlRejection(code: String?, message: String?, label: String) -> String {
        let normalizedCode = (code ?? "").trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let trimmedMsg = (message ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        switch normalizedCode {
        case "VEHICLE_STATE_UNKNOWN":
            return trimmedMsg.isEmpty
                ? "无法取得 2 秒内的真实车速，请确认车机已唤醒就绪后重试。"
                : trimmedMsg
        case "VEHICLE_NOT_PARKED":
            return trimmedMsg.isEmpty
                ? "检测到车辆仍在移动，停稳并挂入 P 挡后才能更换或启动灯语。"
                : trimmedMsg
        case "CONFIRM_REQUIRED":
            return "该清除操作需要二次确认，请重新操作。"
        case "UNSUPPORTED":
            return trimmedMsg.isEmpty
                ? "当前场景或样式不受车机版本支持。"
                : trimmedMsg
        case "EXECUTION_FAILED":
            return trimmedMsg.isEmpty
                ? "配置已写入，但车机灯语服务未能启动，已保持暂停。"
                : trimmedMsg
        case "REVISION_CONFLICT", "STALE_REVISION":
            return "车机灯语配置已更新，正在为您同步最新状态，请稍后再试。"
        default:
            if !trimmedMsg.isEmpty {
                return trimmedMsg
            }
            if !normalizedCode.isEmpty {
                return "\(label)被车机拒绝（\(normalizedCode)）。"
            }
            return "\(label)被车机拒绝（请检查授权、车辆静止及 P 挡状态）。"
        }
    }

    public static func flattenState(_ raw: Any?, maxDepth: Int = 6) -> [String: String] {
        guard let dict = raw as? [String: Any] else { return [:] }
        var output: [String: String] = [:]
        func walk(_ obj: [String: Any], prefix: String, depth: Int) {
            guard depth <= maxDepth else { return }
            for (key, value) in obj {
                if prefix.isEmpty && (key == "t" || key == "lightLibrary") { continue }
                let fullKey = prefix.isEmpty ? key : "\(prefix).\(key)"
                if let nested = value as? [String: Any] {
                    walk(nested, prefix: fullKey, depth: depth + 1)
                } else if let arr = value as? [Any] {
                    output[fullKey] = arr.map { "\($0)" }.joined(separator: ",")
                } else if !(value is NSNull) {
                    output[fullKey] = "\(value)"
                }
            }
        }
        walk(dict, prefix: "", depth: 0)
        return output
    }

    public static func encodeJSON(_ object: [String: Any]) -> String? {
        guard let data = try? JSONSerialization.data(withJSONObject: object, options: []),
              let text = String(data: data, encoding: .utf8)
        else {
            return nil
        }
        return text
    }

    public static func readyMessage(session: String) -> String? {
        encodeJSON(["t": "ready", "session": session])
    }

    public static func controlAuthMessage(session: String) -> String? {
        encodeJSON([
            "t": "auth",
            "session": session,
            "mode": "control",
            "client": [
                "platform": "ios",
                "protocol": 2
            ]
        ])
    }

    public static func controlCommandMessage(
        id: String,
        session: String,
        capability: String,
        action: String,
        args: [String: Any] = [:]
    ) -> String? {
        encodeJSON([
            "t": "control",
            "id": id,
            "session": session,
            "capability": capability,
            "action": action,
            "args": args
        ])
    }

    public static func byeMessage(session: String, reason: String) -> String? {
        encodeJSON(["t": "bye", "session": session, "reason": reason])
    }

    /// Unwraps optional `{"t":"relay","message":{...}}` envelope used by `/rtc-v2`.
    public static func unwrapRelayJSON(_ text: String) -> [String: Any]? {
        guard let data = text.data(using: .utf8),
              var json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        else {
            return nil
        }
        if (json["t"] as? String) == "relay" {
            guard let inner = json["message"] as? [String: Any] else { return nil }
            json = inner
        }
        return json
    }
}

// MARK: - Remote View Signaling Models (`/rtc-v2` mode=view)

public enum RemoteCameraRole: String, CaseIterable, Identifiable, Equatable, Hashable, Sendable {
    case front
    case rear
    case left
    case right
    case cabin1
    case cabin2
    case other

    public var id: String { rawValue }

    public var defaultTitle: String {
        switch self {
        case .front: return "前视"
        case .rear: return "后视"
        case .left: return "左侧"
        case .right: return "右侧"
        case .cabin1: return "车内1"
        case .cabin2: return "车内2"
        case .other: return "其他"
        }
    }

    public var sortOrder: Int {
        switch self {
        case .front: return 0
        case .rear: return 1
        case .left: return 2
        case .right: return 3
        case .cabin1: return 4
        case .cabin2: return 5
        case .other: return 6
        }
    }

    /// Standard Lynk & Co 900 camera IDs used as fallback when car `camlist` has not arrived yet.
    public var fallbackCameraId: String? {
        switch self {
        case .front: return "4"
        case .rear: return "5"
        case .left: return "6"
        case .right: return "7"
        case .cabin1: return "15"
        case .cabin2: return "oms_inner_front"
        case .other: return nil
        }
    }
}

public struct RemoteCameraInfo: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let isAvailable: Bool

    public init(id: String, name: String, isAvailable: Bool) {
        self.id = id
        self.name = name
        self.isAvailable = isAvailable
    }

    public var role: RemoteCameraRole {
        let lowId = id.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let lowName = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch lowId {
        case "4", "10": return .front
        case "5", "11": return .rear
        case "6", "12": return .left
        case "7", "13": return .right
        case "15", "30": return .cabin1
        case "oms_inner_front": return .cabin2
        default: break
        }
        if lowName.contains("车内2") || lowName.contains("内2") || lowId.contains("oms") {
            return .cabin2
        }
        if lowName.contains("车内") || lowName.contains("座舱") || lowName.contains("cabin") || lowName.contains("inner") {
            return .cabin1
        }
        if lowName.contains("前") || lowName.contains("front") || lowId.contains("front") {
            return .front
        }
        if lowName.contains("后") || lowName.contains("rear") || lowName.contains("back") || lowId.contains("rear") || lowId.contains("back") {
            return .rear
        }
        if lowName.contains("左") || lowName.contains("left") || lowId.contains("left") {
            return .left
        }
        if lowName.contains("右") || lowName.contains("right") || lowId.contains("right") {
            return .right
        }
        return .other
    }

    public static func friendlyName(for id: String, rawName: String?, fallbackIndex: Int) -> String {
        if let rawName = rawName?.trimmingCharacters(in: .whitespacesAndNewlines),
           !rawName.isEmpty,
           !rawName.hasPrefix("摄像头") {
            return rawName
        }
        switch id {
        case "4", "10": return "前视"
        case "5", "11": return "后视"
        case "6", "12": return "左侧"
        case "7", "13": return "右侧"
        case "15", "30": return "车内1"
        case "oms_inner_front": return "车内2"
        default: return "摄像头 \(fallbackIndex + 1)"
        }
    }

    /// The second cabin camera's raw frames arrive horizontally flipped and require un-mirroring.
    public static func requiresHorizontalUnmirror(cameraId: String?) -> Bool {
        cameraId == "oms_inner_front"
    }

    public static func extractIdString(_ raw: Any?) -> String? {
        if let s = raw as? String {
            let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        if let n = raw as? NSNumber {
            return n.stringValue
        }
        return nil
    }

    public static func parseCurrentCameraId(from json: [String: Any]) -> String? {
        for key in ["current", "active", "active_id", "activeId", "cam", "cam_id", "camId", "camera_id", "id"] {
            if let value = extractIdString(json[key]) {
                return value
            }
        }
        return nil
    }

    /// Resilient parser accepting `cams` / `cameras` / `list` / `items`, string or numeric IDs, and bool or 0/1 availability.
    public static func parseCamList(from json: [String: Any]) -> [RemoteCameraInfo] {
        let rawArray = (json["cams"] ?? json["cameras"] ?? json["list"] ?? json["items"]) as? [Any]
        guard let rawArray else { return [] }

        var seen: Set<String> = []
        var items: [RemoteCameraInfo] = []
        for (index, element) in rawArray.enumerated() {
            if let entry = element as? [String: Any] {
                let id = extractIdString(entry["id"])
                    ?? extractIdString(entry["cam_id"])
                    ?? extractIdString(entry["camId"])
                    ?? extractIdString(entry["camera_id"])
                guard let id, seen.insert(id).inserted else { continue }
                let rawName = (entry["name"] as? String)
                    ?? (entry["label"] as? String)
                    ?? (entry["title"] as? String)
                let name = friendlyName(for: id, rawName: rawName, fallbackIndex: index)
                let avail: Bool
                if let b = entry["avail"] as? Bool {
                    avail = b
                } else if let b = entry["available"] as? Bool {
                    avail = b
                } else if let b = entry["enabled"] as? Bool {
                    avail = b
                } else if let n = (entry["avail"] ?? entry["available"] ?? entry["enabled"]) as? NSNumber {
                    avail = n.intValue != 0
                } else {
                    avail = true
                }
                items.append(RemoteCameraInfo(id: id, name: name, isAvailable: avail))
            } else if let id = extractIdString(element), seen.insert(id).inserted {
                let name = friendlyName(for: id, rawName: nil, fallbackIndex: index)
                items.append(RemoteCameraInfo(id: id, name: name, isAvailable: true))
            }
        }

        return items.sorted { lhs, rhs in
            if lhs.role.sortOrder != rhs.role.sortOrder {
                return lhs.role.sortOrder < rhs.role.sortOrder
            }
            return lhs.id < rhs.id
        }
    }

    /// Standard fallback list for Lynk & Co 900 when car has not yet pushed `camlist`.
    public static let lynk900FallbackCameras: [RemoteCameraInfo] = [
        RemoteCameraInfo(id: "4", name: "前视", isAvailable: true),
        RemoteCameraInfo(id: "5", name: "后视", isAvailable: true),
        RemoteCameraInfo(id: "6", name: "左侧", isAvailable: true),
        RemoteCameraInfo(id: "7", name: "右侧", isAvailable: true),
        RemoteCameraInfo(id: "15", name: "车内1", isAvailable: true),
        RemoteCameraInfo(id: "oms_inner_front", name: "车内2", isAvailable: true)
    ]
}

public struct RemoteICEServer: Equatable, Sendable {
    public let urls: [String]
    public let username: String?
    public let credential: String?

    public init(urls: [String], username: String? = nil, credential: String? = nil) {
        self.urls = urls
        self.username = username
        self.credential = credential
    }

    public static func parseList(from raw: Any?) -> [RemoteICEServer] {
        guard let arr = raw as? [[String: Any]] else { return [] }
        var servers: [RemoteICEServer] = []
        for entry in arr {
            var urls: [String] = []
            if let urlArray = entry["urls"] as? [String] {
                urls = urlArray.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            } else if let single = entry["urls"] as? String {
                let trimmed = single.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { urls = [trimmed] }
            }
            guard !urls.isEmpty else { continue }
            let username = (entry["username"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let credential = (entry["credential"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            servers.append(RemoteICEServer(
                urls: urls,
                username: username?.isEmpty == true ? nil : username,
                credential: credential?.isEmpty == true ? nil : credential
            ))
        }
        return servers
    }
}

public enum RemoteViewCodec {
    public static func viewAuthMessage(session: String, quality: Int, cabinIntercom: Bool = true) -> String? {
        ControlProtocolCodec.encodeJSON([
            "t": "auth",
            "session": session,
            "mode": "view",
            "quality": quality,
            "cabin_intercom": cabinIntercom
        ])
    }

    public static func answerMessage(session: String, sdp: String) -> String? {
        ControlProtocolCodec.encodeJSON([
            "t": "answer",
            "session": session,
            "sdp": sdp
        ])
    }

    public static func reofferMessage(session: String, sdp: String) -> String? {
        ControlProtocolCodec.encodeJSON([
            "t": "reoffer",
            "session": session,
            "sdp": sdp
        ])
    }

    public static func iceCandidateMessage(session: String, candidate: String, sdpMid: String?, sdpMLineIndex: Int32) -> String? {
        ControlProtocolCodec.encodeJSON([
            "t": "ice",
            "session": session,
            "candidate": candidate,
            "sdpMid": sdpMid ?? "",
            "sdpMLineIndex": Int(sdpMLineIndex)
        ])
    }

    public static func switchCameraMessage(session: String, cameraId: String) -> String? {
        ControlProtocolCodec.encodeJSON([
            "t": "cam",
            "session": session,
            "id": cameraId
        ])
    }

    public static func getCamerasMessage(session: String) -> String? {
        ControlProtocolCodec.encodeJSON([
            "t": "getcams",
            "session": session
        ])
    }
}

// MARK: - Parked Cabin Intercom Protocol (`lb.cabin.pcm16.v1`, 16kHz Mono PCM16)

public enum CabinIntercomSpec {
    public static let channelLabel = "lb.cabin.pcm16.v1"
    public static let sampleRate: Double = 16_000
    public static let channels: Int = 1
    public static let maxFrameBytes: Int = 640
    public static let maxTextBytes: Int = 128
    public static let maxBufferedAmount: UInt64 = 2560
    public static let activeTickIntervalSeconds: TimeInterval = 0.018
    public static let waitingTickIntervalSeconds: TimeInterval = 0.15
    public static let idleTickIntervalSeconds: TimeInterval = 0.5
    public static let pingIntervalSeconds: TimeInterval = 0.8
    public static let heartbeatTimeoutSeconds: TimeInterval = 4.0
    public static let maxTalkDurationSeconds: TimeInterval = 60.0
    public static let maxDownlinkDelaySeconds: TimeInterval = 0.2
    public static let timeoutReason = "驻车状态失效或连接中断"
}

public enum CabinIntercomState: Equatable, Sendable {
    case unavailable
    case idle
    case waiting
    case listening
    case talking
    case ended(String)

    public var isReady: Bool {
        self != .unavailable
    }

    public var isActive: Bool {
        self == .listening || self == .talking
    }

    public var canStartTalking: Bool {
        self == .listening
    }

    public var statusText: String {
        switch self {
        case .unavailable: return "不可用"
        case .idle: return "就绪"
        case .waiting: return "等待车机确认"
        case .listening: return "正在听车内回应"
        case .talking: return "正在向车内说话"
        case .ended(let reason):
            let trimmed = reason.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? CabinIntercomSpec.timeoutReason : trimmed
        }
    }
}

public enum CabinIntercomTextMessage: Equatable, Sendable {
    case start
    case ok
    case ping
    case talk
    case listen
    case end(String)

    public var encodedString: String {
        switch self {
        case .start: return "start"
        case .ok: return "ok"
        case .ping: return "ping"
        case .talk: return "talk"
        case .listen: return "listen"
        case .end(let reason):
            let prefix = "end:"
            var safeReason = reason.trimmingCharacters(in: .whitespacesAndNewlines)
            if safeReason.isEmpty { safeReason = CabinIntercomSpec.timeoutReason }
            var full = prefix + safeReason
            while full.utf8.count > CabinIntercomSpec.maxTextBytes && !safeReason.isEmpty {
                safeReason.removeLast()
                full = prefix + safeReason
            }
            return full
        }
    }

    public var encodedUTF8Data: Data {
        Data(encodedString.utf8)
    }

    /// Parses an incoming UTF-8 control text message, dropping anything exceeding 128 UTF-8 bytes.
    public static func parse(_ raw: String) -> CabinIntercomTextMessage? {
        guard raw.utf8.count <= CabinIntercomSpec.maxTextBytes else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        switch trimmed {
        case "start": return .start
        case "ok": return .ok
        case "ping": return .ping
        case "talk": return .talk
        case "listen": return .listen
        default:
            if trimmed.hasPrefix("end:") {
                let reason = String(trimmed.dropFirst(4)).trimmingCharacters(in: .whitespacesAndNewlines)
                return .end(reason)
            }
            return nil
        }
    }
}

public enum CabinIntercomAudioCodec {
    /// Validates an incoming PCM16 downlink frame per protocol rules:
    /// active listening state only, 0 < bytes <= 640, even byte count, and delay < 200ms.
    public static func isValidDownlinkFrame(
        byteCount: Int,
        receivedAt: Date,
        now: Date,
        state: CabinIntercomState
    ) -> Bool {
        guard state == .listening else { return false }
        guard byteCount > 0, byteCount <= CabinIntercomSpec.maxFrameBytes, byteCount % 2 == 0 else {
            return false
        }
        let delay = now.timeIntervalSince(receivedAt)
        return delay < CabinIntercomSpec.maxDownlinkDelaySeconds
    }

    /// Backpressure guard for uplink PCM16 sending.
    public static func canSendUplinkFrame(
        bufferedAmount: UInt64,
        isChannelOpen: Bool,
        state: CabinIntercomState
    ) -> Bool {
        isChannelOpen && state == .talking && bufferedAmount < CabinIntercomSpec.maxBufferedAmount
    }

    /// Splits accumulated PCM16 little-endian bytes into fixed 640-byte (20ms) frames, keeping trailing remainder.
    public static func extractUplinkFrames(
        from accumulator: inout Data,
        frameBytes: Int = CabinIntercomSpec.maxFrameBytes
    ) -> [Data] {
        guard frameBytes > 0, accumulator.count >= frameBytes else { return [] }
        var frames: [Data] = []
        var offset = 0
        while offset + frameBytes <= accumulator.count {
            let start = accumulator.startIndex.advanced(by: offset)
            let end = start.advanced(by: frameBytes)
            frames.append(Data(accumulator[start..<end]))
            offset += frameBytes
        }
        if offset > 0 {
            let remainderStart = accumulator.startIndex.advanced(by: offset)
            accumulator = Data(accumulator[remainderStart..<accumulator.endIndex])
        }
        return frames
    }

    /// Converts 16-bit little-endian signed PCM bytes into normalized Float32 samples (-1.0...1.0)
    /// for safe playback on iOS `AVAudioPlayerNode` / `AVAudioEngine` standard float graphs.
    public static func pcm16LittleEndianToFloat32(_ data: Data) -> [Float] {
        let sampleCount = data.count / 2
        guard sampleCount > 0 else { return [] }
        var out = [Float](repeating: 0, count: sampleCount)
        data.withUnsafeBytes { rawBuf in
            guard let base = rawBuf.baseAddress else { return }
            let bytes = base.assumingMemoryBound(to: UInt8.self)
            for i in 0..<sampleCount {
                let lo = UInt16(bytes[i * 2])
                let hi = UInt16(bytes[i * 2 + 1])
                let sample = Int16(bitPattern: lo | (hi << 8))
                out[i] = max(-1.0, min(1.0, Float(sample) / 32768.0))
            }
        }
        return out
    }
}

public struct CabinIntercomStateMachine: Equatable, Sendable {
    public enum Action: Equatable, Sendable {
        case sendText(CabinIntercomTextMessage)
        case startAudioCapture
        case stopAudioCapture
        case stopAudioPlayback
    }

    public private(set) var state: CabinIntercomState = .unavailable
    public private(set) var deadline: Date?
    public private(set) var lastPingSentAt: Date?
    public private(set) var talkStartedAt: Date?

    public init() {}

    public var recommendedLoopIntervalSeconds: TimeInterval {
        switch state {
        case .listening, .talking:
            return CabinIntercomSpec.activeTickIntervalSeconds
        case .waiting:
            return CabinIntercomSpec.waitingTickIntervalSeconds
        case .unavailable, .idle, .ended:
            return CabinIntercomSpec.idleTickIntervalSeconds
        }
    }

    public func talkRemainingSeconds(now: Date) -> Int {
        guard state == .talking, let started = talkStartedAt else {
            return Int(CabinIntercomSpec.maxTalkDurationSeconds)
        }
        let elapsed = max(0, now.timeIntervalSince(started))
        return max(0, Int(ceil(CabinIntercomSpec.maxTalkDurationSeconds - elapsed)))
    }

    public mutating func onChannelOpen(now: Date) -> [Action] {
        state = .waiting
        deadline = now.addingTimeInterval(CabinIntercomSpec.heartbeatTimeoutSeconds)
        lastPingSentAt = nil
        talkStartedAt = nil
        return [.sendText(.start)]
    }

    /// Re-initiates handshake if the DataChannel is still open after a previous `.ended` or `.idle` state.
    public mutating func restartHandshake(now: Date) -> [Action] {
        guard state == .idle || isEnded else { return [] }
        return onChannelOpen(now: now)
    }

    private var isEnded: Bool {
        if case .ended = state { return true }
        return false
    }

    public mutating func onReceiveText(_ raw: String, now: Date) -> [Action] {
        guard let msg = CabinIntercomTextMessage.parse(raw) else { return [] }
        switch msg {
        case .ok:
            guard state == .waiting else { return [] }
            state = .listening
            deadline = now.addingTimeInterval(CabinIntercomSpec.heartbeatTimeoutSeconds)
            lastPingSentAt = nil
            return []

        case .ping:
            guard state == .listening || state == .talking else { return [] }
            deadline = now.addingTimeInterval(CabinIntercomSpec.heartbeatTimeoutSeconds)
            return []

        case .end(let reason):
            let resolved = reason.isEmpty ? "车机已结束对讲" : reason
            state = .ended(resolved)
            deadline = nil
            lastPingSentAt = nil
            talkStartedAt = nil
            // Never echo `end:` back when the car initiated termination.
            return [.stopAudioCapture, .stopAudioPlayback]

        case .start, .talk, .listen:
            return []
        }
    }

    public mutating func setTalking(_ talking: Bool, now: Date) -> [Action] {
        if talking {
            guard state == .listening else { return [] }
            state = .talking
            talkStartedAt = now
            return [.stopAudioPlayback, .sendText(.talk), .startAudioCapture]
        } else {
            guard state == .talking else { return [] }
            state = .listening
            talkStartedAt = nil
            return [.stopAudioCapture, .sendText(.listen)]
        }
    }

    public mutating func tick(now: Date) -> [Action] {
        var actions: [Action] = []

        if state == .waiting || state == .listening || state == .talking {
            if let deadline, now >= deadline {
                state = .ended(CabinIntercomSpec.timeoutReason)
                self.deadline = nil
                self.lastPingSentAt = nil
                self.talkStartedAt = nil
                return [.stopAudioCapture, .stopAudioPlayback, .sendText(.end(CabinIntercomSpec.timeoutReason))]
            }
        }

        if state == .talking, let started = talkStartedAt,
           now.timeIntervalSince(started) >= CabinIntercomSpec.maxTalkDurationSeconds {
            actions.append(contentsOf: setTalking(false, now: now))
        }

        if state == .listening || state == .talking {
            let shouldPing: Bool
            if let last = lastPingSentAt {
                shouldPing = now.timeIntervalSince(last) >= CabinIntercomSpec.pingIntervalSeconds
            } else {
                shouldPing = true
            }
            if shouldPing {
                lastPingSentAt = now
                actions.append(.sendText(.ping))
            }
        }

        return actions
    }

    public mutating func localEnd(reason: String = CabinIntercomSpec.timeoutReason) -> [Action] {
        let shouldSendEnd = (state == .waiting || state == .listening || state == .talking)
        state = .ended(reason)
        deadline = nil
        lastPingSentAt = nil
        talkStartedAt = nil
        var actions: [Action] = [.stopAudioCapture, .stopAudioPlayback]
        if shouldSendEnd {
            actions.append(.sendText(.end(reason)))
        }
        return actions
    }

    public mutating func onChannelClosed() -> [Action] {
        state = .unavailable
        deadline = nil
        lastPingSentAt = nil
        talkStartedAt = nil
        return [.stopAudioCapture, .stopAudioPlayback]
    }
}
