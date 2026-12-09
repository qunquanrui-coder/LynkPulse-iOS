import XCTest
@testable import LightboxProtocol

final class MetricValueFormattingTests: XCTestCase {
    func testSplitsCommonTelemetryValues() {
        XCTAssertEqual(MetricValueFormatting.split("95%"), MetricValueParts(number: "95", unit: "%", detail: nil))
        XCTAssertEqual(MetricValueFormatting.split("882 km"), MetricValueParts(number: "882", unit: "km", detail: nil))
        XCTAssertEqual(MetricValueFormatting.split("13.5°C"), MetricValueParts(number: "13.5", unit: "°C", detail: nil))
        XCTAssertEqual(MetricValueFormatting.split("-4.5°C"), MetricValueParts(number: "-4.5", unit: "°C", detail: nil))
        XCTAssertEqual(MetricValueFormatting.split("13.88 V"), MetricValueParts(number: "13.88", unit: "V", detail: nil))
        XCTAssertEqual(MetricValueFormatting.split("1 L/100km"), MetricValueParts(number: "1", unit: "L/100km", detail: nil))
        XCTAssertEqual(MetricValueFormatting.split("20176.1 km"), MetricValueParts(number: "20176.1", unit: "km", detail: nil))
        XCTAssertEqual(MetricValueFormatting.split("1,024 MB"), MetricValueParts(number: "1,024", unit: "MB", detail: nil))
        XCTAssertEqual(MetricValueFormatting.split("42"), MetricValueParts(number: "42", unit: "", detail: nil))
    }

    func testSplitsTirePressureWithBarDetail() {
        XCTAssertEqual(
            MetricValueFormatting.split("280 kPa (2.80 bar)"),
            MetricValueParts(number: "280", unit: "kPa", detail: "2.80 bar")
        )
    }

    func testUnparsableValuesReturnNil() {
        XCTAssertNil(MetricValueFormatting.split("--"))
        XCTAssertNil(MetricValueFormatting.split(""))
        XCTAssertNil(MetricValueFormatting.split("高 2"))
        XCTAssertNil(MetricValueFormatting.split("26.1°C / --"))
        XCTAssertNil(MetricValueFormatting.split("P 挡"))
        XCTAssertNil(MetricValueFormatting.split("2026-12-07"))
        XCTAssertNil(MetricValueFormatting.split("13:08"))
    }
}
