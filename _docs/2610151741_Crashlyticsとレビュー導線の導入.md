# Crashlytics とレビュー導線（共通設計 v1.0）の導入

## 概要
PadeLovers に Firebase Crashlytics（dSYM アップロードまで）と、全アプリ共通のレビュー依頼 `ReviewRequestCoordinator`（review-template v1.0）を導入した。レビュー依頼は「試合を終えた直後」に出し、設定画面の「アプリレビュー」は必ず App Store の投稿ページを開くようにした。

## 背景
- Crashlytics共通設計で、PadeLovers は「Firebase はあるが Crashlytics が無い」アプリに分類されていた。クラッシュに気づく手段が ASC の件数とレビューしかなかった。
- レビュー獲得共通設計（DevDocs/レビュー獲得共通設計.md）への横展開対象。従来は設定ボタンだけの型で、成功体験での自動依頼は無かった。

## 原因・課題
- 設定ボタンは、初回と30日経過後に `SKStoreReviewController.requestReview(in:)` を呼んでいた。OS が表示を見送ると何も起きず、「押しても無反応」に見える（年表マスター 1.5.0 で特定した不具合と同じ型）。
- PadeLovers は Debug ビルドで `FirebaseApp.configure()` を呼ばない。この状態で `Crashlytics.crashlytics()` に触れると、SDK が未設定の FirebaseApp を参照してしまう。参照実装（SoftTennisLog）は Debug でも Firebase を初期化するため、そのままコピーできなかった。
- Remote Config と AnalyticsManager が無い。テンプレートの設定は、両者がある前提で書かれていた。
- pbxproj がフォルダ同期（`PBXFileSystemSynchronizedRootGroup`）ではないので、ファイルを置くだけではターゲットに入らない。

## 対応内容
| 種別 | 変更 |
|---|---|
| pbxproj | 既存の `firebase-ios-sdk`（10.26.0 で解決済み）に `FirebaseCrashlytics` プロダクトを追加した。ターゲットの最後（SwiftLint の後）に Run Script「Upload Crashlytics Symbols」を追加した。Input Files は共通設計5章の6つ。新規の Swift ファイル3つを `Service` グループと Sources に登録した |
| `Service/CrashReportingManager.swift` | 新規。`configure / setValue / log / record`。`FirebaseApp.app() == nil` なら何もしない。XCTest 中は収集を無効にする |
| `Service/ReviewRequestCoordinator.swift` | テンプレート v1.0 を無編集でコピーした |
| `Service/ReviewRequestConfiguration+App.swift` | 新規。App Store ID `1538873089`、スクショモードで抑止、計測は `Analytics.logEvent`（Firebase 未初期化なら送らない） |
| `AppDelegate.swift` | Firebase 初期化の直後に `CrashReportingManager.shared.configure()` と `ReviewRequestCoordinator.shared.recordLaunch()` |
| `GameDataTableViewController.offerNextMatch()` | 試合終了後に `notifySuccess("game_completed")` |
| `MainSettingViewRepresentable.swift` | 「協力する」を `openWriteReviewPage()` に置き換え、`import StoreKit` と旧ロジックを削除した |
| README | 「障害検知（Crashlytics）」「レビュー依頼」節を追加した |

## 設計判断
- **発火点は試合終了の1か所にした。** このアプリの価値は「自動で組んだ試合を実際にやりきる」ことにある。依頼文にあった「コート予約完了」はこのアプリに存在しない。「最終結果を見る」は、セッション途中でも何度も開ける閲覧画面で、完了の合図にならないので採らなかった。
- **アラートを閉じた後に通知する。** 試合終了後には「試合が終了しました／次の組み合わせ」のアラートが出る。テンプレートは1.5秒後に依頼を出すため、終了の瞬間に呼ぶと、ユーザーが選んでいるアラートの上に依頼が重なる。そこで「あとで」「次の組み合わせ」の各ハンドラと、アラートを出さない分岐（空きコートなし）で呼ぶ形にした。結果入力シートを経由する経路も、`onClosed` から同じ `offerNextMatch()` を通るので、シートを閉じた後になる。
- **Remote Config は今回は導入しない。** 依頼の範囲は Crashlytics とレビュー導線で、Remote Config の追加はパッケージと初期化・取得処理を新たに入れる別の変更になる。テンプレートの既定値（起動2回・成功3回・間隔60日）は設計で承認済みの値なので、固定でも運用上の問題は小さい。参照実装と同じく `isEnabled`（停止スイッチ）は持たない。
- **CrashReportingManager は参照実装に「Firebase 未初期化なら触れない」防御を足した。** 共通設計2章の「DEBUG では収集しない」は、このアプリでは Firebase を初期化しないことで満たされる。そのうえで SDK に触れないことを保証する必要があった（YomiTune 型の考え方）。
- **非致命的エラーの記録（`try?` の置き換え）は今回入れていない。** 共通設計7章の手順4に当たるが、挙動を変える可能性があり、依頼の4項目にも含まれていないため見送った。
- **Run Script は SoftTennisLog と同じ内容にした。** User Script Sandboxing は既定（未設定＝無効）だが、将来有効にしても壊れないよう Input Files を列挙した。

## 技術的ポイント
- `Crashlytics.crashlytics()` は `FirebaseApp.configure()` より前、または未設定のまま呼ぶと SDK 内部で失敗する。Firebase の初期化をビルド構成で切り替えているアプリでは、管理クラス側で `FirebaseApp.app() != nil` を確かめる必要がある。
- Debug 構成は `DEBUG_INFORMATION_FORMAT = dwarf` なので、Debug ビルドでは dSYM が作られず、Run Script はアップロードを行わない。dSYM のアップロードを確かめられるのは Release（アーカイブ）だけ。
- 旧 UserDefaults キー（`isReviewRequested` / `reviewRequestedDate`）は、skill の方針どおり放置した。`UserDefaultsUtil` のプロパティは、どこからも参照されなくなった。
- GA4 の登録スクリプトは、pyenv の Python 3.10.4 だと `unknown url type: https` で落ちる（SSL 無しでビルドされている）。`/usr/bin/python3` で実行する必要がある。

## 影響範囲
- 試合画面（試合終了後のアラート）、設定画面のレビュー行、起動処理。
- 保存データ（Core Data・既存 UserDefaults）は変更していない。新規の UserDefaults キーは `review.launchCount` / `review.successCount` / `review.requestedDates`。
- Release ビルドに Crashlytics SDK と Run Script が加わる。アーカイブ時に dSYM のアップロードが走る。

## 確認内容
- `plutil -lint` で pbxproj の構文を確認した。
- Debug のシミュレータビルド（`generic/platform=iOS Simulator`）: 成功。
- Release のシミュレータビルド: 成功。Run Script のログに「Validation succeeded. Symbol uploading will proceed in the background.」が出て、Input Files の解決とスクリプトの実行に問題がないことを確かめた（シミュレータ向けなので、実際のアップロード先への到達は未確認）。
- 単体テスト `PadeLoversTests`: 44件すべて成功（iPhone 16e、iOS 26.4）。iPhone 17 Pro では、他のセッションがシミュレータを停止させ続けたため、テスト開始前に「signal term」で落ちた。同じ Debug ビルドを iPhone 16e で `simctl launch` し、起動後10秒プロセスが生きていることも確かめた。
- `review_audit.py`: PadeLovers が「✅ 導入済み」になった（評価件数7、平均4.86）。
- GA4 カスタムディメンション `source` の登録は **未実施**。`pade-lovers`（プロパティ 372847485）で HTTP 403 になった。サービスアカウント `portfolio-analytics-reader@worldheritage-d7a38.iam.gserviceaccount.com` に、GA4 管理画面のプロパティのアクセス管理で「編集者」を付ける必要がある。
- 未確認: 実機・シミュレータでのレビュー依頼の表示、投稿ページが開くこと、Firebase コンソールへのレポート到達と dSYM 欠落警告の有無（次の TestFlight で確認する）。

## 今後の改善案
- **ASC の「Appのプライバシー」に「クラッシュデータ（収集する・紐付けない・トラッキングなし）」を追加する（手作業。次の提出前に必須）。** プライバシーポリシーへの Crashlytics の追記も必要。
- GA4 の権限付与後に `--dimension source` を登録する。
- 保存処理の `try?`（`NSManagedObject+Extensions.save()` など）のうち、データを失いうる箇所を `record` に置き換える。
- Remote Config を導入するなら、レビュー頻度の3キーを `ReviewRequestConfiguration+App.swift` に配線する。
- `UserDefaultsUtil` の未使用プロパティ（`isReviewRequested` / `reviewRequestedDate`）の整理。
