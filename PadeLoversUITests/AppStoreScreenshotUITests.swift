//
//  AppStoreScreenshotUITests.swift
//  PadeLoversUITests
//

import XCTest

/// App Storeスクリーンショットを撮るUIテスト。
/// AppStoreAssets/Screenshots/manifest.json の shots と同じID・順序で撮影する。
/// 撮影は Scripts/AppStoreScreenshots/capture_app_store_screenshots.sh から実行する。
final class AppStoreScreenshotUITests: XCTestCase {
    private let scenarios: [(id: String, order: Int)] = [
        ("matches", 1),
        ("start", 2),
        ("setup", 3),
        ("swap", 4),
        ("standings", 5),
        ("rotation", 6)
    ]

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testAppStoreScreenshots() throws {
        let environment = ProcessInfo.processInfo.environment
        let language = environment["SCREENSHOT_LANGUAGE"] ?? "ja"
        let locale = environment["SCREENSHOT_LOCALE"] ?? "ja_JP"
        // 調査時に1枚だけ撮り直せるようにする
        let only = environment["SCREENSHOT_ONLY"].flatMap { $0.isEmpty ? nil : $0 }

        for scenario in scenarios where only == nil || only == scenario.id {
            let app = XCUIApplication()
            app.launchArguments = [
                "--ui-testing",
                "--screenshot-mode",
                "--screenshot-scenario", scenario.id,
                "-AppleLanguages", "(\(language))",
                "-AppleLocale", locale
            ]
            NSLog("screenshot: launching \(scenario.id)")
            app.launch()

            // 要素タイプを限定して待つ。.any で探すとツリー全体の評価で止まることがある。
            let ready = app.otherElements["screenshot.ready.\(scenario.id)"]
            XCTAssertTrue(ready.waitForExistence(timeout: 30), "撮影準備が完了しませんでした: \(scenario.id)")
            NSLog("screenshot: ready \(scenario.id)")

            let screenshot = try stableScreenshot(name: scenario.id)
            let attachment = XCTAttachment(screenshot: screenshot)
            attachment.name = String(format: "%02d-%@", scenario.order, scenario.id)
            attachment.lifetime = .keepAlways
            add(attachment)

            app.terminate()
        }
    }

    /// 通知バナーなど数秒で消える表示を写さないため、間隔を空けて撮った2枚が
    /// バイト単位で一致したときだけ採用する。撮影モードの画面は固定データなので、
    /// 2枚の差は一時的な重なりと判断できる。
    private func stableScreenshot(name: String, attempts: Int = 6, gap: TimeInterval = 7) throws -> XCUIScreenshot {
        var previous = XCUIScreen.main.screenshot()
        for attempt in 1...attempts {
            Thread.sleep(forTimeInterval: gap)
            let current = XCUIScreen.main.screenshot()
            if current.pngRepresentation == previous.pngRepresentation { return current }
            NSLog("screenshot: \(name) changed between frames (attempt \(attempt)), retrying")
            previous = current
        }
        throw UnstableScreenshotError(name: name)
    }
}

/// 撮り直しても画面が安定しなかったときにテストを失敗させる。
private struct UnstableScreenshotError: Error, CustomStringConvertible {
    let name: String
    var description: String { "安定したスクリーンショットを撮れませんでした: \(name)" }
}
