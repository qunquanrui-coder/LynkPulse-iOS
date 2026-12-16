import Foundation

enum OfficialCarPackageKind: String, CaseIterable, Identifiable, Sendable {
    case lightboxMax = "lightbox"
    case lightboxRear = "lightbox-rear"
    case lightboxWallpaper = "lightbox-wallpaper"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .lightboxMax: return "车机主程序（中控屏）"
        case .lightboxRear: return "后排吸顶屏版本"
        case .lightboxWallpaper: return "车机动态壁纸组件"
        }
    }

    var subtitle: String {
        switch self {
        case .lightboxMax: return "默认安装到中控空间（user 12），安装后可自动补开悬浮窗权限"
        case .lightboxRear: return "适用于领克 900 后排娱乐屏（自动识别 user 100 / 10 / 0）"
        case .lightboxWallpaper: return "配合中控车机端使用的动态壁纸服务（user 12）"
        }
    }

    var expectedPackageName: String {
        switch self {
        case .lightboxMax: return "uk.xuewan.lightbox"
        case .lightboxRear: return "uk.xuewan.lightbox.rear"
        case .lightboxWallpaper: return "uk.xuewan.lightbox.wallpaper"
        }
    }

    var apiPath: String {
        "/api/ota/installer/\(rawValue)"
    }

    var defaultTargetUserId: Int {
        switch self {
        case .lightboxMax, .lightboxWallpaper: return 12
        case .lightboxRear: return 100
        }
    }
}

struct OTAPackageMetadata: Equatable, Sendable {
    enum ParseError: LocalizedError, Equatable {
        case invalidJSON
        case packageNameMismatch(expected: String, actual: String)
        case invalidPayloadURL
        case invalidSize
        case invalidSHA256

        var errorDescription: String? {
            switch self {
            case .invalidJSON: return "官方接口返回的 JSON 格式异常。"
            case .packageNameMismatch(let expected, let actual): return "包名不匹配：预期 \(expected)，实际 \(actual)。"
            case .invalidPayloadURL: return "官方接口未返回有效的 HTTPS 下载地址。"
            case .invalidSize: return "安装包大小字段无效。"
            case .invalidSHA256: return "安装包 SHA-256 字段格式无效。"
            }
        }
    }

    let kind: OfficialCarPackageKind
    let packageName: String
    let versionName: String
    let versionCode: Int
    let payloadURL: URL
    let size: Int64
    let sha256: String
    let expiresIn: Int

    static func parse(data: Data, kind: OfficialCarPackageKind) throws -> OTAPackageMetadata {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ParseError.invalidJSON
        }
        let pkg = (json["packageName"] as? String)
            ?? (json["package_name"] as? String)
            ?? kind.expectedPackageName
        guard pkg == kind.expectedPackageName else {
            throw ParseError.packageNameMismatch(expected: kind.expectedPackageName, actual: pkg)
        }
        let versionName = (json["versionName"] as? String)
            ?? (json["version"] as? String)
            ?? "最新版"
        let versionCode = (json["versionCode"] as? Int)
            ?? (json["version_code"] as? Int)
            ?? 0
        guard let urlString = (json["payloadUrl"] as? String) ?? (json["payload_url"] as? String),
              let url = URL(string: urlString),
              url.scheme?.lowercased() == "https",
              url.host != nil else {
            throw ParseError.invalidPayloadURL
        }
        let size: Int64
        if let n = json["size"] as? NSNumber {
            size = n.int64Value
        } else {
            throw ParseError.invalidSize
        }
        guard size > 0 else {
            throw ParseError.invalidSize
        }
        guard let rawSha = json["sha256"] as? String else {
            throw ParseError.invalidSHA256
        }
        let normalizedSha = rawSha.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let hexSet = CharacterSet(charactersIn: "0123456789abcdef")
        guard normalizedSha.count == 64,
              normalizedSha.unicodeScalars.allSatisfy({ hexSet.contains($0) }) else {
            throw ParseError.invalidSHA256
        }
        let expiresIn = (json["expiresIn"] as? Int) ?? 3600
        return OTAPackageMetadata(
            kind: kind,
            packageName: pkg,
            versionName: versionName,
            versionCode: versionCode,
            payloadURL: url,
            size: size,
            sha256: normalizedSha,
            expiresIn: expiresIn
        )
    }
}

struct AndroidUserProfile: Identifiable, Equatable, Hashable, Sendable {
    let id: Int
    let name: String
    let isRunning: Bool

    var displayLabel: String {
        let spaceTag: String
        switch id {
        case 0: spaceTag = "系统主空间"
        case 10: spaceTag = "后排屏"
        case 12: spaceTag = "中控屏"
        case 13: spaceTag = "副驾屏"
        case 100: spaceTag = "后排娱乐屏"
        default: spaceTag = name.isEmpty ? "用户空间" : name
        }
        return "user \(id) · \(spaceTag)\(isRunning ? " (运行中)" : "")"
    }

    /// Resolves the best rear-screen user space from live `pm list users` output without hardcoding a single ID.
    static func resolveRearTargetUserId(from users: [AndroidUserProfile]) -> Int {
        let ids = Set(users.map(\.id))
        if ids.contains(100) { return 100 }
        if ids.contains(10) { return 10 }
        if ids.contains(0) { return 0 }
        return OfficialCarPackageKind.lightboxRear.defaultTargetUserId
    }
}

enum ADBUserProfileParser {
    /// Parses lines like `UserInfo{12:Owner:13} running` from `pm list users`.
    static func parse(_ output: String) -> [AndroidUserProfile] {
        var results: [AndroidUserProfile] = []
        var seen = Set<Int>()
        for rawLine in output.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard let openBrace = line.firstIndex(of: "{"),
                  let closeBrace = line.firstIndex(of: "}"),
                  openBrace < closeBrace else {
                continue
            }
            let inner = line[line.index(after: openBrace)..<closeBrace]
            let parts = inner.split(separator: ":", omittingEmptySubsequences: false)
            guard parts.count >= 2, let userId = Int(parts[0]), !seen.contains(userId) else {
                continue
            }
            seen.insert(userId)
            let name = String(parts[1])
            let trailing = line[line.index(after: closeBrace)...].lowercased()
            let running = trailing.contains("running")
            results.append(AndroidUserProfile(id: userId, name: name, isRunning: running))
        }
        return results.sorted { $0.id < $1.id }
    }
}

enum CarVersionComparator {
    /// Strips leading `v`/`V`, whitespace, and trailing parenthesized build info like `(126)`.
    static func normalize(_ raw: String?) -> String? {
        guard let raw else { return nil }
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty, s != "最新版" else { return nil }
        if let parenIdx = s.firstIndex(of: "(") {
            s = String(s[..<parenIdx]).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        while s.hasPrefix("v") || s.hasPrefix("V") {
            s.removeFirst()
        }
        s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return s.isEmpty ? nil : s
    }

    /// Formats a clean display label with a single leading `v`, never `vv5.0.1`.
    static func displayTag(_ raw: String?) -> String? {
        guard let clean = normalize(raw) else { return nil }
        return "v\(clean)"
    }

    /// Compares two normalized version strings numerically (e.g., `5.0.1` > `4.10.2`).
    /// Returns `< 0` if `lhs < rhs`, `0` if equal, `> 0` if `lhs > rhs`.
    static func compareSemantic(_ lhs: String, _ rhs: String) -> Int? {
        let a = lhs.split(separator: ".").compactMap { Int($0) }
        let b = rhs.split(separator: ".").compactMap { Int($0) }
        guard !a.isEmpty, !b.isEmpty else { return nil }
        let count = max(a.count, b.count)
        for idx in 0..<count {
            let av = idx < a.count ? a[idx] : 0
            let bv = idx < b.count ? b[idx] : 0
            if av != bv {
                return av < bv ? -1 : 1
            }
        }
        return 0
    }

    /// Determines whether `latest` is strictly newer than `installed`.
    /// Prefers numeric `versionCode` when both are positive; otherwise compares semantic version segments.
    static func isUpdateAvailable(
        installed: String?,
        installedCode: Int? = nil,
        latest: String?,
        latestCode: Int? = nil,
        cloudUpdateHint: Bool = false
    ) -> Bool {
        if let ic = installedCode, let lc = latestCode, ic > 0, lc > 0 {
            return lc > ic
        }
        if let normInstalled = normalize(installed), let normLatest = normalize(latest) {
            if let cmp = compareSemantic(normInstalled, normLatest) {
                return cmp < 0
            }
            return normInstalled != normLatest
        }
        return cloudUpdateHint
    }
}
