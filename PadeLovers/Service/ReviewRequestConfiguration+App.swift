import Foundation
import FirebaseCore
import FirebaseAnalytics

// レビュー依頼のアプリ固有設定。共通実装（ReviewRequestCoordinator.swift）は編集せず、ここだけを書き換える。
// 設計: DevDocs/レビュー獲得共通設計.md
extension ReviewRequestConfiguration {
    static func app() -> ReviewRequestConfiguration {
        ReviewRequestConfiguration(
            // App Store ID は公開済みで変わらないため、コードの固定値を使う
            appStoreID: { "1538873089" },
            // このアプリは Remote Config 未導入のため、機能フラグ・頻度はテンプレートの既定値
            // （常に有効・起動2回・成功3回・間隔60日）を使う。
            // App Store スクリーンショットの撮影中は、システムのレビュー依頼が画面に重なるため出さない。
            isSuppressed: { ScreenshotConfiguration.isEnabled },
            logEvent: { name, parameters in
                // Debug ビルドでは Firebase を初期化しないので送らない。
                guard FirebaseApp.app() != nil else { return }
                Analytics.logEvent(name, parameters: parameters)
            }
        )
    }
}
