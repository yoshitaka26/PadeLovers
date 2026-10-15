// review-template: v1.0
//
// 正本: DevDocs/templates/ReviewRequestCoordinator.swift
// 設計: DevDocs/レビュー獲得共通設計.md
//
// このファイルはアプリ側で編集しない（版番号で全アプリの差分を監査するため）。
// アプリ固有の値（App Store ID・計測・Remote Config・スクショモード）は
// `ReviewRequestConfiguration+App.swift` の `static func app()` に書く。

import StoreKit
import UIKit

/// レビュー依頼の頻度・計測・停止スイッチをアプリごとに差し込むための設定。
/// 値はクロージャで受け取り、Remote Config の取得後の値を毎回読み直せるようにしている。
struct ReviewRequestConfiguration {
    /// App Store の数字ID。空文字のときは投稿ページを開けないので、システムの依頼で代替する。
    var appStoreID: () -> String
    /// Remote Config `review_prompt_enabled`。審査指摘や不具合のときに全体を止める。
    var isEnabled: () -> Bool = { true }
    /// Remote Config `review_min_launch_count`。初回セッションでの依頼を避ける。
    var minimumLaunchCount: () -> Int = { 2 }
    /// Remote Config `review_min_success_count`。価値を1回体験しただけでは依頼しない。
    var minimumSuccessCount: () -> Int = { 3 }
    /// Remote Config `review_min_interval_days`。OS の年3回上限と同じペースに揃える。
    var minimumIntervalDays: () -> Int = { 60 }
    /// 過去365日の依頼上限。OS の表示上限と同じ値にする。
    var maximumRequestsPerYear: Int = 3
    /// 結果画面などアプリ側の「やりきった」表示を読んでから重ねるための遅延。
    var presentationDelay: Duration = .milliseconds(1500)
    /// スクショ撮影モードなど、依頼を一切出してはいけない状態なら true。
    var isSuppressed: () -> Bool = { false }
    /// 計測の差し込み口。イベント名とパラメータはテンプレート側で固定する。
    var logEvent: (_ name: String, _ parameters: [String: Any]) -> Void = { _, _ in }
}

/// レビュー依頼を「いつ・どこで出すか」の判定をこの1か所に集約する。
///
/// 呼び出し側は「成功した」という事実だけを `notifySuccess(_:)` で伝え、
/// 出す/出さないの判断はこのクラスが持つ。画面ごとに条件を書くと、片方を直したときに
/// もう片方と矛盾するため（世界遺産マスター 1.18.0 までの反省）。
@MainActor
final class ReviewRequestCoordinator {
    static let shared = ReviewRequestCoordinator()

    private enum Keys {
        static let launchCount = "review.launchCount"
        static let successCount = "review.successCount"
        static let requestedDates = "review.requestedDates"
    }

    private let configuration: ReviewRequestConfiguration
    private let defaults: UserDefaults
    /// 遅延表示の予約中フラグ。1つの出来事で年3回の枠を2つ消費しないよう、予約は常に1つに限る。
    private var isPresentationScheduled = false
    /// プロセス内で起動回数を二重に数えないためのフラグ。
    private var hasRecordedLaunch = false

    init(configuration: ReviewRequestConfiguration = .app(), defaults: UserDefaults = .standard) {
        self.configuration = configuration
        self.defaults = defaults
    }

    // MARK: - 呼び出し口

    /// 起動時に1回呼ぶ。同じプロセス内で複数回呼ばれても1回として数える。
    func recordLaunch() {
        guard !hasRecordedLaunch else { return }
        hasRecordedLaunch = true
        defaults.set(defaults.integer(forKey: Keys.launchCount) + 1, forKey: Keys.launchCount)
    }

    /// 成功体験の直後に呼ぶ。`source` は GA4 で発火元を分解するためのスネークケース文字列。
    ///
    /// アプリ固有の追加条件（正答率が閾値以上など）は、呼び出し側で満たしたときだけ呼ぶこと。
    /// 不満のピーク（不正解の連続直後など）で呼ぶと、低評価を自ら集めにいくことになる。
    func notifySuccess(_ source: String) {
        defaults.set(defaults.integer(forKey: Keys.successCount) + 1, forKey: Keys.successCount)
        guard !isPresentationScheduled, isEligible(at: Date()) else { return }

        isPresentationScheduled = true
        Task {
            try? await Task.sleep(for: configuration.presentationDelay)
            isPresentationScheduled = false
            // 遅延中に状態が変わっている可能性があるため、直前にもう一度判定する。
            guard isEligible(at: Date()) else { return }
            requestSystemReview(source: source)
        }
    }

    /// 設定画面の「レビューを書く」。ユーザー自身が押した操作なので、必ず投稿ページを開く。
    ///
    /// `AppStore.requestReview(in:)` は OS が表示を見送ると何も起きず「押しても無反応」に見える
    /// （年表マスター 1.5.0 で特定した不具合）。そのためここではシステムの依頼を使わない。
    func openWriteReviewPage(source: String = "settings") {
        let id = configuration.appStoreID()
        guard !id.isEmpty,
              let url = URL(string: "https://apps.apple.com/app/id\(id)?action=write-review") else {
            // ID が未設定のときは、せめてシステムの依頼を出す（無反応よりはよい）。
            requestSystemReview(source: source)
            return
        }
        UIApplication.shared.open(url)
        configuration.logEvent("review_write_page_opened", ["source": source])
    }

    // MARK: - 判定

    /// 依頼してよいかどうか。
    ///
    /// `AppStore.requestReview(in:)` は実際に表示されたかを返さないため、ここで数えているのは
    /// 「依頼した回数」である。上限は表示回数の制御ではなく、依頼を無駄撃ちしないための自己制限。
    private func isEligible(at date: Date) -> Bool {
        guard configuration.isEnabled(), !configuration.isSuppressed() else { return false }
        guard defaults.integer(forKey: Keys.launchCount) >= configuration.minimumLaunchCount(),
              defaults.integer(forKey: Keys.successCount) >= configuration.minimumSuccessCount() else {
            return false
        }

        let requestedDates = self.requestedDates
        if let latest = requestedDates.max() {
            let interval = TimeInterval(configuration.minimumIntervalDays()) * 24 * 60 * 60
            guard date.timeIntervalSince(latest) >= interval else { return false }
        }

        let oneYearAgo = date.addingTimeInterval(-365 * 24 * 60 * 60)
        return requestedDates.filter { $0 > oneYearAgo }.count < configuration.maximumRequestsPerYear
    }

    // MARK: - 実行

    private func requestSystemReview(source: String) {
        guard let scene = UIApplication.shared.connectedScenes
            .first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene else { return }

        AppStore.requestReview(in: scene)
        // 1年より古い記録は判定に使わないので、保存時に捨てて肥大化を防ぐ。
        let oneYearAgo = Date().addingTimeInterval(-365 * 24 * 60 * 60)
        requestedDates = requestedDates.filter { $0 > oneYearAgo } + [Date()]
        configuration.logEvent("review_prompt_requested", ["source": source])
    }

    private var requestedDates: [Date] {
        get { (defaults.array(forKey: Keys.requestedDates) as? [Double] ?? []).map(Date.init(timeIntervalSince1970:)) }
        set { defaults.set(newValue.map(\.timeIntervalSince1970), forKey: Keys.requestedDates) }
    }
}
