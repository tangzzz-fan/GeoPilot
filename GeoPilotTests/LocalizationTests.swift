import XCTest
@testable import GeoPilot

final class LocalizationTests: XCTestCase {
    private let simplifiedChinese = Locale(identifier: "zh-Hans")

    private var simplifiedChineseBundle: Bundle {
        guard let path = Bundle.main.path(forResource: "zh-Hans", ofType: "lproj"),
              let bundle = Bundle(path: path) else {
            fatalError("Missing zh-Hans localization bundle")
        }
        return bundle
    }

    func testStaticInterfaceStringsAreLocalized() {
        let bundle = simplifiedChineseBundle
        XCTAssertEqual(String(localized: "Walking", bundle: bundle, locale: simplifiedChinese), "步行")
        XCTAssertEqual(String(localized: "Ready", bundle: bundle, locale: simplifiedChinese), "就绪")
        XCTAssertEqual(String(localized: "Setup needed", bundle: bundle, locale: simplifiedChinese), "需要配置")
        XCTAssertEqual(String(localized: "Device", bundle: bundle, locale: simplifiedChinese), "设备")
        XCTAssertEqual(String(localized: "Backup & Restore", bundle: bundle, locale: simplifiedChinese), "备份与恢复")
    }

    func testCustomKeysAndInterpolationAreLocalized() {
        let bundle = simplifiedChineseBundle
        XCTAssertEqual(
            String(
                localized: "health.pairing.title",
                defaultValue: "On-device pairing",
                bundle: bundle,
                locale: simplifiedChinese
            ),
            "本机配对"
        )
        XCTAssertEqual(
            String(
                localized: "status.simulating.mode",
                defaultValue: "Simulating · \(String(localized: "Walking", bundle: bundle, locale: simplifiedChinese))",
                bundle: bundle,
                locale: simplifiedChinese
            ),
            "模拟中 · 步行"
        )
        XCTAssertEqual(
            String(
                localized: "error.restore.failed",
                defaultValue: "Failed to restore the real location: \("timeout")",
                bundle: bundle,
                locale: simplifiedChinese
            ),
            "恢复真实位置失败：timeout"
        )
        XCTAssertEqual(
            String(
                localized: "health.discovery.manual",
                defaultValue: "Manual endpoint \("10.7.0.1"):\("49152") enabled; \("2") discovered service(s).",
                bundle: bundle,
                locale: simplifiedChinese
            ),
            "已启用手动端点 10.7.0.1:49152；已发现 2 个服务。"
        )
    }

    func testHealthAndErrorKeysAreLocalized() {
        let bundle = simplifiedChineseBundle
        XCTAssertEqual(
            String(
                localized: "health.session.lost",
                defaultValue: "Simulation is active but the native session is not alive. Automatic recovery will retry.",
                bundle: bundle,
                locale: simplifiedChinese
            ),
            "模拟正在运行，但原生会话已断开。将自动重试恢复。"
        )
        XCTAssertEqual(
            String(
                localized: "The GPX file is too large.",
                bundle: bundle,
                locale: simplifiedChinese
            ),
            "GPX 文件过大。"
        )
    }

    func testCustomKeysFallBackToEnglishDefaults() {
        let english = Locale(identifier: "en")
        XCTAssertEqual(
            String(
                localized: "health.pairing.title",
                defaultValue: "On-device pairing",
                bundle: .main,
                locale: english
            ),
            "On-device pairing"
        )
        XCTAssertEqual(
            String(
                localized: "status.simulating.mode",
                defaultValue: "Simulating · Walking",
                bundle: .main,
                locale: english
            ),
            "Simulating · Walking"
        )
    }

    func testScenarioStringsAreLocalized() {
        let bundle = simplifiedChineseBundle
        XCTAssertEqual(
            String(localized: "Run Scenario", bundle: bundle, locale: simplifiedChinese),
            "运行场景"
        )
        XCTAssertEqual(
            String(localized: "%lld steps", bundle: bundle, locale: simplifiedChinese),
            "%lld 个步骤"
        )
        XCTAssertEqual(
            String(
                localized: "error.scenario.invalidWait",
                defaultValue: "Step \(2) has an invalid wait duration.",
                bundle: bundle,
                locale: simplifiedChinese
            ),
            "第 2 步的等待时长无效。"
        )
        XCTAssertEqual(
            String(
                localized: "error.scenario.unsupportedSchema",
                defaultValue: "Scenario schema version \(2) is not supported by this version of GeoPilot.",
                bundle: bundle,
                locale: simplifiedChinese
            ),
            "此版本的 GeoPilot 不支持场景架构版本 2。"
        )
    }
}
