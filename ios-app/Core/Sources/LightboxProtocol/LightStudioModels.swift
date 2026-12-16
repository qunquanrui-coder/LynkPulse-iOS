import Foundation

// MARK: - LightStudio Canvas & Mode Specifications (Lynk & Co 900)

public enum LightStudioCanvasSpec {
    /// Front interactive grille LED pixel dimensions (width x height)
    public static let frontWidth = 364
    public static let frontHeight = 28
    /// Rear interactive tail LED pixel dimensions (two 123x8 strips = 246x8)
    public static let rearWidth = 246
    public static let rearHeight = 8

    /// Car-compatible H.264 MP4 container dimensions & centered active strip heights
    public static let frontVideoWidth = 1040
    public static let frontVideoHeight = 256
    public static let frontVideoActiveHeight = 80
    public static let rearVideoWidth = 984
    public static let rearVideoHeight = 256
    public static let rearVideoActiveHeight = 32

    /// Supported dynamic clip durations in seconds
    public static let supportedDurations: [Double] = [2.5, 5.0, 10.0, 20.0]
    public static let maxEntryBytes: Int = 31_457_280
    /// Custom font import size limit (10 MB)
    public static let maxCustomFontBytes: Int = 10 * 1024 * 1024
}

public enum LightStudioCustomFontValidation {
    public static let allowedExtensions: Set<String> = ["ttf", "otf"]

    /// Validates filename extension (.ttf / .otf) and size (<= 10 MB). Returns nil if valid.
    public static func validate(filename: String, byteCount: Int) -> String? {
        let ext = (filename as NSString).pathExtension.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard allowedExtensions.contains(ext) else {
            return "仅支持导入 .ttf 或 .otf 格式字体文件。"
        }
        guard byteCount > 0 else {
            return "字体文件内容为空，无法导入。"
        }
        guard byteCount <= LightStudioCanvasSpec.maxCustomFontBytes else {
            return "字体文件超过 10 MB 上限，请选用体积更小的精简字体。"
        }
        return nil
    }

    /// Applies user-selected motion speed multiplier (`0.5x`...`2.5x`) and wraps progress cleanly into `[0, 1)`.
    public static func scaledProgress(_ progress: Double, motionSpeed: Double) -> Double {
        let clampedSpeed = min(2.5, max(0.5, motionSpeed))
        let raw = (progress * clampedSpeed).truncatingRemainder(dividingBy: 1.0)
        return raw < 0 ? raw + 1.0 : raw
    }
}

public enum LightStudioWorkKind: String, CaseIterable, Identifiable, Codable, Sendable {
    case staticImage = "static"
    case dynamicVideo = "dynamic"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .staticImage: return "静态灯语"
        case .dynamicVideo: return "动态灯语"
        }
    }

    public var schemaVersion: Int {
        switch self {
        case .staticImage: return 2
        case .dynamicVideo: return 1
        }
    }
}

public enum LightStudioMotion: String, CaseIterable, Identifiable, Codable, Sendable {
    case still = "still"
    case scrollLeft = "scroll_left"
    case pulse = "pulse"
    case rainbow = "rainbow"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .still: return "静止居中"
        case .scrollLeft: return "左向滚动"
        case .pulse: return "呼吸闪烁"
        case .rainbow: return "霓虹流光"
        }
    }
}

public enum LightStudioVideoEndBehavior: String, CaseIterable, Identifiable, Codable, Sendable {
    case clampLastFrame = "clamp"
    case loopFromStart = "loop"
    case blackOut = "black"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .clampLastFrame: return "定格尾帧"
        case .loopFromStart: return "循环回绕"
        case .blackOut: return "截断黑屏"
        }
    }
}

public enum LightStudioVideoTimeline {
    /// Shared timeline sampler used by BOTH LightStudio live preview and MP4 export.
    /// Returns `nil` when `.blackOut` is selected and `start + elapsed` exceeds `sourceDuration`.
    public static func sampleTime(
        start: Double,
        elapsed: Double,
        sourceDuration: Double,
        endBehavior: LightStudioVideoEndBehavior
    ) -> Double? {
        let dur = max(0.05, sourceDuration)
        let safeStart = min(max(0, start), max(0, dur - 0.05))
        let raw = safeStart + max(0, elapsed)
        if raw < dur {
            return raw
        }
        switch endBehavior {
        case .clampLastFrame:
            return max(0, dur - 0.05)
        case .loopFromStart:
            return raw.truncatingRemainder(dividingBy: dur)
        case .blackOut:
            return nil
        }
    }
}

public struct LightStudioReceiveEndpoint: Equatable, Hashable, Sendable {
    public let baseURL: String
    public let host: String
    public let port: Int
    public let token: String
    public let supportsStatic: Bool
    public let supportsSingleSide: Bool

    public init(
        host: String,
        port: Int,
        token: String,
        supportsStatic: Bool = true,
        supportsSingleSide: Bool = false
    ) {
        self.host = host
        self.port = port
        self.baseURL = "http://\(host):\(port)"
        self.token = token
        self.supportsStatic = supportsStatic
        self.supportsSingleSide = supportsSingleSide
    }

    public var statusURL: URL? {
        URL(string: "\(baseURL)/status?token=\(token)")
    }

    public var uploadURL: URL? {
        URL(string: "\(baseURL)/upload?token=\(token)&name=edited-light.zip")
    }

    /// Parses the official car "接收手机剪辑" QR code:
    /// `http://<private-ipv4>:<1024..65535>/?kind=video-light-pair&v=1&token=<32 lowercase hex>[&static=1][&single_side=1]`
    public static func parse(qrString: String) -> LightStudioReceiveEndpoint? {
        let trimmed = qrString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let components = URLComponents(string: trimmed),
              components.scheme?.lowercased() == "http",
              components.user == nil,
              components.password == nil,
              components.fragment == nil,
              components.path == "/",
              let host = components.host,
              DashcamLanEndpoint.isValidPrivateIPv4(host),
              let port = components.port,
              (1024...65535).contains(port)
        else {
            return nil
        }

        var queryMap: [String: String] = [:]
        for item in components.queryItems ?? [] {
            guard let val = item.value, queryMap[item.name] == nil else {
                return nil
            }
            queryMap[item.name] = val
        }

        guard queryMap["kind"] == "video-light-pair",
              queryMap["v"] == "1",
              let token = queryMap["token"],
              isValidToken(token)
        else {
            return nil
        }

        return LightStudioReceiveEndpoint(
            host: host,
            port: port,
            token: token.lowercased(),
            supportsStatic: queryMap["static"] == "1",
            supportsSingleSide: queryMap["single_side"] == "1"
        )
    }

    public static func isValidToken(_ token: String) -> Bool {
        guard token.count == 32 else { return false }
        return token.unicodeScalars.allSatisfy { s in
            (s.value >= 48 && s.value <= 57)
                || (s.value >= 97 && s.value <= 102)
                || (s.value >= 65 && s.value <= 70)
        }
    }

    public static func isValidWorkName(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...20).contains(trimmed.count) else { return false }
        let forbidden: Set<String> = ["我的灯语", "未命名", "默认名称"]
        return !forbidden.contains(trimmed)
    }
}

public struct LightStudioManifest: Equatable, Sendable {
    public let kind: LightStudioWorkKind
    public let name: String
    public let seconds: Double
    public let frontSha256: String
    public let rearSha256: String
    public let singleSide: Bool

    public init(
        kind: LightStudioWorkKind,
        name: String,
        seconds: Double,
        frontSha256: String,
        rearSha256: String,
        singleSide: Bool
    ) {
        self.kind = kind
        self.name = name
        self.seconds = seconds
        self.frontSha256 = frontSha256
        self.rearSha256 = rearSha256
        self.singleSide = singleSide
    }

    public func encodeJSON() throws -> Data {
        var obj: [String: Any] = [
            "schema": kind.schemaVersion,
            "name": name.trimmingCharacters(in: .whitespacesAndNewlines),
            "seconds": kind == .staticImage ? 2.5 : seconds,
            "front_sha": frontSha256.lowercased(),
            "rear_sha": rearSha256.lowercased(),
            "single_side": singleSide
        ]
        if kind == .staticImage {
            obj["kind"] = "static"
        }
        return try JSONSerialization.data(withJSONObject: obj, options: [.sortedKeys])
    }
}

// MARK: - v2.3 LightStudio Quick Direct Parameters & Pixel Tone Helpers

public enum LightStudioFitMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case fit = "fit"
    case crop = "crop"
    case stretch = "stretch"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .fit: return "完整显示"
        case .crop: return "居中裁剪"
        case .stretch: return "拉伸铺满"
        }
    }
}

public enum LightStudioQuickTarget: String, CaseIterable, Identifiable, Codable, Sendable {
    case both = "both"
    case front = "front"
    case rear = "rear"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .both: return "前后整套"
        case .front: return "仅前灯"
        case .rear: return "仅后灯"
        }
    }
}

public enum LightStudioQuickKind: String, CaseIterable, Identifiable, Codable, Sendable {
    case auto = "auto"
    case staticImage = "static"
    case dynamicVideo = "dynamic"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .auto: return "自动识别"
        case .staticImage: return "静态灯语"
        case .dynamicVideo: return "动态灯语"
        }
    }
}

public enum LightStudioQuickRearLayout: String, CaseIterable, Identifiable, Codable, Sendable {
    case copy = "copy"
    case inner = "inner"
    case mirror = "mirror"
    case full = "full"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .copy: return "左右相同"
        case .inner: return "靠车标"
        case .mirror: return "左右镜像"
        case .full: return "整条设计"
        }
    }
}

public enum LightStudioQuickTail: String, CaseIterable, Identifiable, Codable, Sendable {
    case loop = "loop"
    case freeze = "freeze"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .loop: return "循环补足"
        case .freeze: return "末帧定格"
        }
    }
}

public enum LightStudioQuickLimits {
    public static let maxImageBytes: Int = 20 * 1024 * 1024
    public static let maxVideoBytes: Int = 100 * 1024 * 1024
    public static let minBrightness: Double = 0.25
    public static let maxBrightness: Double = 1.0
    public static let defaultBrightness: Double = 0.85
    public static let minBlackThreshold: Int = 0
    public static let maxBlackThreshold: Int = 48
    public static let defaultBlackThreshold: Int = 16
    public static let maxVideoStartSeconds: Double = 600.0
}

public struct LightStudioQuickOptions: Equatable, Sendable {
    public let version: Int
    public let name: String
    public let kind: LightStudioQuickKind
    public let target: LightStudioQuickTarget
    public let fit: LightStudioFitMode
    public let rear: LightStudioQuickRearLayout
    public let seconds: Double
    public let brightness: Double
    public let start: Double
    public let tail: LightStudioQuickTail
    public let black: Int

    public init(
        version: Int = 1,
        name: String,
        kind: LightStudioQuickKind = .auto,
        target: LightStudioQuickTarget = .both,
        fit: LightStudioFitMode = .fit,
        rear: LightStudioQuickRearLayout = .copy,
        seconds: Double = 5.0,
        brightness: Double = LightStudioQuickLimits.defaultBrightness,
        start: Double = 0.0,
        tail: LightStudioQuickTail = .loop,
        black: Int = LightStudioQuickLimits.defaultBlackThreshold
    ) {
        self.version = version
        self.name = name
        self.kind = kind
        self.target = target
        self.fit = fit
        self.rear = rear
        self.seconds = seconds
        self.brightness = brightness
        self.start = start
        self.tail = tail
        self.black = black
    }

    public func validate(isVideo: Bool, byteCount: Int) -> String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...20).contains(trimmed.count) else {
            return "请输入 1~20 字的作品名称。"
        }
        guard byteCount > 0 else {
            return "所选素材内容为空，请重新选择。"
        }
        if isVideo {
            if kind == .staticImage {
                return "视频素材请选择「自动识别」或「动态灯语」。"
            }
            if byteCount > LightStudioQuickLimits.maxVideoBytes {
                return "视频文件超过 100 MB 上限，请先裁剪或压缩后再传。"
            }
        } else if byteCount > LightStudioQuickLimits.maxImageBytes {
            return "图片文件超过 20 MB 上限，请换用更小的 JPG/PNG/WebP 图片。"
        }
        guard LightStudioCanvasSpec.supportedDurations.contains(seconds) else {
            return "动态时长仅支持 2.5 / 5 / 10 / 20 秒。"
        }
        guard brightness >= LightStudioQuickLimits.minBrightness && brightness <= LightStudioQuickLimits.maxBrightness else {
            return "亮度范围需在 25%~100% 之间。"
        }
        guard start.isFinite && start >= 0 && start <= LightStudioQuickLimits.maxVideoStartSeconds else {
            return "视频起点需在 0~600 秒之间。"
        }
        guard (LightStudioQuickLimits.minBlackThreshold...LightStudioQuickLimits.maxBlackThreshold).contains(black) else {
            return "黑底净化范围需在 0~48 之间。"
        }
        return nil
    }

    public func encodedJSONString() throws -> String {
        let clampedBrightness = min(LightStudioQuickLimits.maxBrightness, max(LightStudioQuickLimits.minBrightness, brightness))
        let clampedStart = min(LightStudioQuickLimits.maxVideoStartSeconds, max(0.0, start))
        let clampedBlack = min(LightStudioQuickLimits.maxBlackThreshold, max(LightStudioQuickLimits.minBlackThreshold, black))
        let posix = Locale(identifier: "en_US_POSIX")
        let brightnessDec = NSDecimalNumber(string: String(format: "%.2f", locale: posix, clampedBrightness), locale: posix)
        let startDec = NSDecimalNumber(string: String(format: "%.1f", locale: posix, clampedStart), locale: posix)
        let secondsStr = abs(seconds - 2.5) < 0.01 ? "2.5" : String(Int(seconds.rounded()))
        let secondsDec = NSDecimalNumber(string: secondsStr, locale: posix)
        let obj: [String: Any] = [
            "version": version,
            "name": name.trimmingCharacters(in: .whitespacesAndNewlines),
            "kind": kind.rawValue,
            "target": target.rawValue,
            "fit": fit.rawValue,
            "rear": rear.rawValue,
            "seconds": secondsDec,
            "brightness": brightnessDec,
            "start": startDec,
            "tail": tail.rawValue,
            "black": clampedBlack
        ]
        let data = try JSONSerialization.data(withJSONObject: obj, options: [.sortedKeys])
        return String(data: data, encoding: .utf8) ?? "{}"
    }
}

/// Private-LAN endpoint for head-unit Quick Light Direct upload (`POST /upload?token=...&name=...&options=...` + `GET /status?token=...`).
public struct LightStudioQuickEndpoint: Equatable, Hashable, Sendable {
    public let baseURL: String
    public let host: String
    public let port: Int
    public let token: String

    public init(host: String, port: Int, token: String) {
        self.host = host
        self.port = port
        self.baseURL = "http://\(host):\(port)"
        self.token = token
    }

    public var statusURL: URL? {
        URL(string: "\(baseURL)/status?token=\(token)")
    }

    public func uploadURL(filename: String, optionsJSON: String) -> URL? {
        let safeName = Self.sanitizeFilename(filename)
        let encName = Self.encodeURIComponent(safeName)
        let encOptions = Self.encodeURIComponent(optionsJSON)
        return URL(string: "\(baseURL)/upload?token=\(token)&name=\(encName)&options=\(encOptions)")
    }

    public static func sanitizeFilename(_ raw: String, fallback: String = "media.bin") -> String {
        let cleaned = raw.unicodeScalars.filter { scalar in
            let v = scalar.value
            return v >= 0x20 && v != 0x7F && scalar != "\"" && scalar != "\\" && scalar != "/" && scalar != ";"
        }
        let result = String(String.UnicodeScalarView(cleaned)).trimmingCharacters(in: .whitespacesAndNewlines)
        return result.isEmpty ? fallback : String(result.prefix(120))
    }

    private static func encodeURIComponent(_ value: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }

    public static func parse(qrString: String) -> LightStudioQuickEndpoint? {
        let trimmed = qrString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let components = URLComponents(string: trimmed),
              components.scheme?.lowercased() == "http",
              components.user == nil,
              components.password == nil,
              components.fragment == nil,
              let host = components.host,
              DashcamLanEndpoint.isValidPrivateIPv4(host),
              let port = components.port,
              (1024...65535).contains(port)
        else {
            return nil
        }
        var queryMap: [String: String] = [:]
        for item in components.queryItems ?? [] {
            guard let val = item.value, queryMap[item.name] == nil else { return nil }
            queryMap[item.name] = val
        }
        // Reject local-pack ZIP receiver QR codes so they are not misrouted to Quick Direct upload.
        if queryMap["kind"] == "video-light-pair" {
            return nil
        }
        guard let token = queryMap["token"], LightStudioReceiveEndpoint.isValidToken(token) else {
            return nil
        }
        return LightStudioQuickEndpoint(host: host, port: port, token: token.lowercased())
    }
}

/// Pure brightness & black-level purification helper shared between live preview and unit tests.
public enum LightStudioPixelTone {
    /// Applies black-level floor (`0...48`) and brightness scaling (`0.25...1.0`) to an 8-bit RGB pixel.
    public static func purify(r: UInt8, g: UInt8, b: UInt8, brightness: Double, blackThreshold: Int) -> (r: UInt8, g: UInt8, b: UInt8) {
        let luma = 0.2126 * Double(r) + 0.7152 * Double(g) + 0.0722 * Double(b)
        let threshold = Double(min(LightStudioQuickLimits.maxBlackThreshold, max(0, blackThreshold)))
        if luma <= threshold {
            return (0, 0, 0)
        }
        let scale = min(LightStudioQuickLimits.maxBrightness, max(LightStudioQuickLimits.minBrightness, brightness))
        let nr = UInt8(min(255, max(0, Int((Double(r) * scale).rounded()))))
        let ng = UInt8(min(255, max(0, Int((Double(g) * scale).rounded()))))
        let nb = UInt8(min(255, max(0, Int((Double(b) * scale).rounded()))))
        return (nr, ng, nb)
    }
}

// MARK: - v2.3 Rear Clock Screensaver Upload Protocol (2:1 1280x640, Photo/GIF/Animated WebP/Muted MP4)

public enum RearClockMediaKind: String, Equatable, Sendable {
    case staticPhoto
    case animatedGIF
    case animatedWebP
    case videoMP4

    public var isDynamic: Bool {
        self != .staticPhoto
    }

    public var title: String {
        switch self {
        case .staticPhoto: return "静态照片"
        case .animatedGIF: return "GIF 动图"
        case .animatedWebP: return "动态 WebP"
        case .videoMP4: return "静音 MP4"
        }
    }
}

public enum RearClockMediaSpec {
    public static let canvasWidth: Double = 1280.0
    public static let canvasHeight: Double = 640.0
    public static let maxDynamicBytes: Int = 24 * 1024 * 1024
    public static let maxVideoSeconds: Double = 60.0
    public static let minZoom: Double = 1.0
    public static let maxZoom: Double = 3.0

    /// Detects photo vs animated GIF / animated WebP / MP4 matching head-unit header rules.
    /// Explicitly distinguishes ISO BMFF HEIC/HEIF/AVIF still photos (`ftypheic`/`ftypmif1`/...) from MP4 videos.
    public static func detectMediaKind(headerBytes: Data, filename: String) -> RearClockMediaKind {
        let lowerName = filename.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let bytes = [UInt8](headerBytes.prefix(32))
        if bytes.count >= 3, bytes[0] == 0x47, bytes[1] == 0x49, bytes[2] == 0x46 {
            return .animatedGIF
        }
        if bytes.count >= 21,
           bytes[0] == 0x52, bytes[1] == 0x49, bytes[2] == 0x46, bytes[3] == 0x46,
           bytes[8] == 0x57, bytes[9] == 0x45, bytes[10] == 0x42, bytes[11] == 0x50,
           bytes[12] == 0x56, bytes[13] == 0x50, bytes[14] == 0x38, bytes[15] == 0x58,
           (bytes[20] & 0x02) != 0 {
            return .animatedWebP
        }
        if bytes.count >= 12,
           bytes[4] == 0x66, bytes[5] == 0x74, bytes[6] == 0x79, bytes[7] == 0x70 {
            let brand = String(decoding: bytes[8..<12], as: UTF8.self).lowercased()
            let stillBrands: Set<String> = ["heic", "heix", "hevc", "hevx", "heim", "heis", "mif1", "msf1", "avif", "avis"]
            if stillBrands.contains(brand) {
                return .staticPhoto
            }
            let mp4Brands: Set<String> = ["isom", "iso2", "iso3", "iso4", "iso5", "iso6", "mp41", "mp42", "avc1", "m4v ", "dash", "msnv"]
            if mp4Brands.contains(brand) {
                return .videoMP4
            }
        }
        if lowerName.hasSuffix(".mp4") {
            return .videoMP4
        }
        return .staticPhoto
    }

    public static func validate(kind: RearClockMediaKind, byteCount: Int, videoDurationSeconds: Double? = nil) -> String? {
        guard byteCount > 0 else {
            return "所选文件内容为空，请重新选择。"
        }
        if kind.isDynamic && byteCount > maxDynamicBytes {
            return "动态文件超过 24 MB 上限（支持 GIF / 动态 WebP / 静音 MP4 ≤ 24 MB）。"
        }
        if kind == .videoMP4, let duration = videoDurationSeconds, duration > maxVideoSeconds {
            return "视频超过 60 秒上限，请裁剪至 60 秒以内后再上传。"
        }
        return nil
    }

    /// Formats normalized crop query `zoom,panX,panY` matching rear-screen 1280x640 framing.
    public static func cropOptionsString(
        zoom: Double,
        offsetX: Double,
        offsetY: Double,
        scaledWidth: Double,
        scaledHeight: Double
    ) -> String {
        let clampedZoom = min(maxZoom, max(minZoom, zoom))
        let spaceX = canvasWidth - scaledWidth
        let spaceY = canvasHeight - scaledHeight
        let panX = spaceX < -0.01 ? min(1.0, max(0.0, offsetX / spaceX)) : 0.5
        let panY = spaceY < -0.01 ? min(1.0, max(0.0, offsetY / spaceY)) : 0.5
        return String(format: "%.3f,%.4f,%.4f", locale: Locale(identifier: "en_US_POSIX"), clampedZoom, panX, panY)
    }
}

public struct RearClockUploadEndpoint: Equatable, Hashable, Sendable {
    public let baseURL: String
    public let host: String
    public let port: Int
    public let queryString: String

    public init(host: String, port: Int, queryString: String) {
        self.host = host
        self.port = port
        self.baseURL = "http://\(host):\(port)"
        self.queryString = queryString
    }

    public var statusURL: URL? {
        URL(string: "\(baseURL)/status\(queryString)")
    }

    public func uploadURL(dynamicCropOptions: String?) -> URL? {
        guard let dynamicCropOptions, !dynamicCropOptions.isEmpty else {
            return URL(string: "\(baseURL)/upload\(queryString)")
        }
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        let encoded = dynamicCropOptions.addingPercentEncoding(withAllowedCharacters: allowed) ?? dynamicCropOptions
        let separator = queryString.contains("?") ? "&" : "?"
        return URL(string: "\(baseURL)/upload\(queryString)\(separator)options=\(encoded)")
    }

    public static func parse(qrString: String) -> RearClockUploadEndpoint? {
        let trimmed = qrString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let components = URLComponents(string: trimmed),
              components.scheme?.lowercased() == "http",
              components.user == nil,
              components.password == nil,
              components.fragment == nil,
              let host = components.host,
              DashcamLanEndpoint.isValidPrivateIPv4(host),
              let port = components.port,
              (1024...65535).contains(port)
        else {
            return nil
        }
        if (components.queryItems ?? []).contains(where: { $0.name == "kind" && $0.value == "video-light-pair" }) {
            return nil
        }
        let rawQuery = components.percentEncodedQuery.map { $0.isEmpty ? "" : "?\($0)" } ?? ""
        return RearClockUploadEndpoint(host: host, port: port, queryString: rawQuery)
    }
}

// MARK: - Pure-Swift Standard ZIP Archive Builder (Store Mode + IEEE CRC-32)

public enum MinimalZipArchive {
    public struct Entry: Sendable {
        public let filename: String
        public let data: Data

        public init(filename: String, data: Data) {
            self.filename = filename
            self.data = data
        }
    }

    public static func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in data {
            crc ^= UInt32(byte)
            for _ in 0..<8 {
                if (crc & 1) != 0 {
                    crc = (crc >> 1) ^ 0xEDB8_8320
                } else {
                    crc >>= 1
                }
            }
        }
        return ~crc
    }

    /// Creates a standard ZIP file compatible with Android `java.util.zip.ZipFile`.
    public static func build(entries: [Entry]) -> Data {
        var archive = Data()
        var centralDirectory = Data()

        for entry in entries {
            let nameData = Data(entry.filename.utf8)
            let checksum = crc32(entry.data)
            let size = UInt32(entry.data.count)
            let localHeaderOffset = UInt32(archive.count)

            // Local file header (30 bytes + filename)
            archive.appendLE(UInt32(0x0403_4B50)) // signature
            archive.appendLE(UInt16(20))          // version needed (2.0)
            archive.appendLE(UInt16(0x0800))      // UTF-8 filename flag
            archive.appendLE(UInt16(0))           // compression method: store (0)
            archive.appendLE(UInt16(0))           // mod time
            archive.appendLE(UInt16(0x5821))      // mod date
            archive.appendLE(checksum)            // crc-32
            archive.appendLE(size)                // compressed size
            archive.appendLE(size)                // uncompressed size
            archive.appendLE(UInt16(nameData.count))
            archive.appendLE(UInt16(0))           // extra field length
            archive.append(nameData)
            archive.append(entry.data)

            // Central directory header (46 bytes + filename)
            centralDirectory.appendLE(UInt32(0x0201_4B50)) // signature
            centralDirectory.appendLE(UInt16(20))          // version made by
            centralDirectory.appendLE(UInt16(20))          // version needed
            centralDirectory.appendLE(UInt16(0x0800))      // UTF-8 flag
            centralDirectory.appendLE(UInt16(0))           // method: store
            centralDirectory.appendLE(UInt16(0))           // mod time
            centralDirectory.appendLE(UInt16(0x5821))      // mod date
            centralDirectory.appendLE(checksum)
            centralDirectory.appendLE(size)
            centralDirectory.appendLE(size)
            centralDirectory.appendLE(UInt16(nameData.count))
            centralDirectory.appendLE(UInt16(0))           // extra len
            centralDirectory.appendLE(UInt16(0))           // comment len
            centralDirectory.appendLE(UInt16(0))           // disk number
            centralDirectory.appendLE(UInt16(0))           // internal attrs
            centralDirectory.appendLE(UInt32(0))           // external attrs
            centralDirectory.appendLE(localHeaderOffset)
            centralDirectory.append(nameData)
        }

        let cdOffset = UInt32(archive.count)
        let cdSize = UInt32(centralDirectory.count)
        archive.append(centralDirectory)

        // End of central directory record (22 bytes)
        archive.appendLE(UInt32(0x0605_4B50))
        archive.appendLE(UInt16(0))                  // disk number
        archive.appendLE(UInt16(0))                  // cd start disk
        archive.appendLE(UInt16(entries.count))      // entries on disk
        archive.appendLE(UInt16(entries.count))      // total entries
        archive.appendLE(cdSize)
        archive.appendLE(cdOffset)
        archive.appendLE(UInt16(0))                  // comment length

        return archive
    }
}

private extension Data {
    mutating func appendLE(_ value: UInt16) {
        var v = value.littleEndian
        Swift.withUnsafeBytes(of: &v) { append(contentsOf: $0) }
    }

    mutating func appendLE(_ value: UInt32) {
        var v = value.littleEndian
        Swift.withUnsafeBytes(of: &v) { append(contentsOf: $0) }
    }
}
