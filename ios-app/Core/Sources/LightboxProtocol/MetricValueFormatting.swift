import Foundation

/// 把车机原始数值字符串（如 "95%"、"882 km"、"13.5°C"、"280 kPa (2.80 bar)"）拆分为
/// 「主数字 + 单位 + 括号补充说明」，供 UI 以「大数字 + 小单位」的层级排版显示。
/// 无法识别的格式（如 "--"、"高 2"、"26.1°C / --"）返回 nil，调用方应原样显示。
struct MetricValueParts: Equatable {
    let number: String
    let unit: String
    let detail: String?
}

enum MetricValueFormatting {
    private static let pattern: NSRegularExpression = {
        // 数字：可带正负号、千分位逗号与小数
        // 单位：不含空白与括号的连续字符（允许 %、°C、km、L/100km、kWh）
        // 补充：可选的括号内容
        let regex = #"^\s*([+-]?\d{1,3}(?:,\d{3})*(?:\.\d+)?|[+-]?\d+(?:\.\d+)?)\s*([^\d\s()+\-.,:/][^\s()]*)?\s*(?:\(([^()]+)\))?\s*$"#
        return try! NSRegularExpression(pattern: regex)
    }()

    static func split(_ raw: String) -> MetricValueParts? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let range = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
        guard let match = pattern.firstMatch(in: trimmed, range: range),
              let numberRange = Range(match.range(at: 1), in: trimmed) else {
            return nil
        }
        let number = String(trimmed[numberRange])
        var unit = ""
        if let unitRange = Range(match.range(at: 2), in: trimmed) {
            unit = String(trimmed[unitRange])
        }
        var detail: String? = nil
        if let detailRange = Range(match.range(at: 3), in: trimmed) {
            let d = trimmed[detailRange].trimmingCharacters(in: .whitespaces)
            detail = d.isEmpty ? nil : d
        }
        return MetricValueParts(number: number, unit: unit, detail: detail)
    }
}
