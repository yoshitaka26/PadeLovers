import Foundation

/// 使い方は目的ごとに整理し、画面表示と検索で同じ説明を使う。
enum HelpTopic: String, CaseIterable, Identifiable {
    case start, swap, fixedPairs, finish, courts, resume, scores, results, rotation
    var id: String { rawValue }

    enum Context: Hashable {
        case general, setup, matches, records
        var topics: [HelpTopic] {
            switch self {
            case .general: [.start, .resume, .rotation]
            case .setup: [.fixedPairs, .courts, .start]
            case .matches: [.swap, .finish, .fixedPairs]
            case .records: [.scores, .results, .resume]
            }
        }
    }

    struct Content {
        let title: String
        let subtitle: String
        let symbol: String
        let screenshot: String
        let steps: [String]
        let notes: [String]
        let keywords: String
    }

    var content: Content {
        switch self {
        case .start:
            Content(
                title: String(localized: "試合を始める"),
                subtitle: String(localized: "人数だけでも、名簿からでも"),
                symbol: "play.fill",
                screenshot: "start",
                steps: [
                    String(localized: "ホームの「新しく試合を始める」を開きます。"),
                    String(localized: "参加者とコート数を選びます。1面につき4人必要です。"),
                    String(localized: "画面の下にある「組み合わせを作る」をタップします。")
                ],
                notes: [
                    String(localized: "作成した試合は保存され、あとから再開できます。")
                ],
                keywords: "開始 スタート 人数 名簿 参加 組合せ 組み合わせ start roster players"
            )
        case .swap:
            Content(
                title: String(localized: "選手を交代する"),
                subtitle: String(localized: "待機中の選手と交代・位置を入れ替え"),
                symbol: "arrow.left.arrow.right",
                screenshot: "swap",
                steps: [
                    String(localized: "「試合組合せ」で、操作したい選手名をタップします。"),
                    String(localized: "待機中の選手、または入れ替える相手を選びます。"),
                    String(localized: "確認が表示されたら内容を確認し、試合画面で変更を確かめます。")
                ],
                notes: [
                    String(localized: "試合画面の選手名から、名前の変更や入れ替えができます。待機中の選手はコート一覧の下で確認できます。")
                ],
                keywords: "交代 入替 入れ替え 名前 変更 待機 swap replace name"
            )
        case .fixedPairs:
            Content(
                title: String(localized: "固定ペアを設定する"),
                subtitle: String(localized: "登録・一時停止・再開"),
                symbol: "person.2.fill",
                screenshot: "setup",
                steps: [
                    String(localized: "「試合設定」の「固定ペアを追加・編集」を開きます。"),
                    String(localized: "一緒に組みたい2人を選んで登録します。"),
                    String(localized: "固定を休むときは「試合設定」でペアのスイッチをオフにします。")
                ],
                notes: [
                    String(localized: "固定ペアは試合設定から登録・一時停止できます。変更は次の組み合わせから反映され、進行中の試合は変わりません。"),
                    String(localized: "2人とも組み合わせ候補にいるときだけ固定します。片方が休憩中・別コートで試合中なら、その回はもう片方を通常の候補として扱います。")
                ],
                keywords: "固定 ペア 停止 解除 再開 fixed pair pause"
            )
        case .finish:
            Content(
                title: String(localized: "終了して次の試合へ"),
                subtitle: String(localized: "次の組み合わせ・取消の違い"),
                symbol: "checkmark.circle",
                screenshot: "matches",
                steps: [
                    String(localized: "終わったコートの「試合終了」をタップします。"),
                    String(localized: "結果の記録がオンなら、勝敗やスコアを入力します。"),
                    String(localized: "「次の組み合わせ」を選び、空いているコートに試合を作ります。")
                ],
                notes: [
                    String(localized: "試合終了で試合回数と履歴に加算します。実施しなかった試合は「交代・組み直し」から取り消します。")
                ],
                keywords: "終了 次 取消 キャンセル 作り直す finish next cancel"
            )
        case .courts:
            Content(
                title: String(localized: "コート・参加者を変える"),
                subtitle: String(localized: "使うコートや休憩する人を変更"),
                symbol: "sportscourt",
                screenshot: "setup",
                steps: [
                    String(localized: "「試合設定」を開きます。"),
                    String(localized: "使うコートと参加する選手のスイッチを切り替えます。"),
                    String(localized: "進行中のコートをオフにする場合は、先に試合を終了または取り消します。")
                ],
                notes: [
                    String(localized: "使用するコートは1面以上必要です。進行中の試合があるコートをオフにするには、「試合組合せ」で先に試合を終了するか、取り消してください。")
                ],
                keywords: "コート 人数 休憩 参加 courts players rest"
            )
        case .resume:
            Content(
                title: String(localized: "保存した試合を再開する"),
                subtitle: String(localized: "ホームに戻っても続きから"),
                symbol: "arrow.counterclockwise",
                screenshot: "home",
                steps: [
                    String(localized: "試合画面の右上にあるホームボタンをタップします。"),
                    String(localized: "「保存して戻る」を選びます。"),
                    String(localized: "ホームの「続きから」、または「保存した試合を選ぶ」から再開します。")
                ],
                notes: [
                    String(localized: "作成した試合は保存され、あとから再開できます。")
                ],
                keywords: "保存 再開 続き 戻る resume save home"
            )
        case .scores:
            Content(
                title: String(localized: "結果・スコアを入力する"),
                subtitle: String(localized: "後から入力・まとめて記録・修正"),
                symbol: "square.and.pencil",
                screenshot: "records",
                steps: [
                    String(localized: "「試合設定」で「試合結果を記録」をオンにします。"),
                    String(localized: "「記録」タブで、入力したい試合をタップします。"),
                    String(localized: "勝敗またはゲーム数を記録します。複数セットならセットを追加します。")
                ],
                notes: [
                    String(localized: "「試合結果を記録」がオンのとき、勝敗・スコアを入力し、最終結果を確認できます。オフでは試合数・時間・試合回数の変更のみ表示します。保存済みの結果は保持されます。"),
                    String(localized: "勝敗だけでも、ゲーム数を入力しても記録できます。複数セット行った場合は、スコア入力でセットを追加します。入力済みの試合もタップして修正できます。"),
                    String(localized: "「未入力をまとめて記録」で順に入力できます。途中で閉じても保存済みの結果は残ります。")
                ],
                keywords: "結果 スコア 勝敗 未入力 セット 修正 score record results"
            )
        case .results:
            Content(
                title: String(localized: "順位・時間を見て共有する"),
                subtitle: String(localized: "選手の記録・最終結果・PDF"),
                symbol: "trophy",
                screenshot: "standings",
                steps: [
                    String(localized: "「記録」タブの「選手の記録」で、試合数や時間を確認します。"),
                    String(localized: "結果の記録がオンなら、「最終結果を見る」で順位を確認できます。"),
                    String(localized: "最終結果の右上の「PDF」から保存・共有できます。")
                ],
                notes: [
                    String(localized: "順位は勝利数順で、同じ勝利数なら同順位です。未入力は勝敗に含めず、記録のない選手には順位を付けません。"),
                    String(localized: "プレイ時間は組み合わせ作成から終了までの記録時間です。途中交代した場合は、終了時の選手に試合全体の時間を計上します。過去に時間が残っていない試合は集計に含みません。"),
                    String(localized: "普段は「選手の記録」で試合数・時間を確認し、選手をタップして試合回数を変更できます。「最終結果を見る」で順位と全員の成績を表示し、PDFを保存・共有できます。")
                ],
                keywords: "順位 時間 共有 PDF 回数 補正 成績 ranking time share"
            )
        case .rotation:
            Content(
                title: String(localized: "乱数表を使う"),
                subtitle: String(localized: "番号だけで進行・続きから再開"),
                symbol: "tablecells",
                screenshot: "rotation",
                steps: [
                    String(localized: "ホームの「乱数表を使う」を開き、人数を選びます。"),
                    String(localized: "「対戦表を作成」で表を作り、各自の番号を決めます。"),
                    String(localized: "「次の試合」で進めます。開き直すと同じ対戦表の続きに戻れます。")
                ],
                notes: [
                    String(localized: "人数・対戦順・現在の試合は自動で保存されます。ホームに戻ったりアプリを閉じたりしても、次に開くと続きから使えます。「対戦表を作成」で作り直したときだけ、保存済みの表を置き換えます。")
                ],
                keywords: "乱数 対戦表 番号 続き rotation number table"
            )
        }
    }

    var screenshotAssetName: String {
        let language = Bundle.main.preferredLocalizations.first == "en" ? "en" : "ja"
        return "help-\(content.screenshot)-\(language)"
    }

    func matches(_ query: String) -> Bool {
        let terms = query.split(whereSeparator: \.isWhitespace)
        let value = content
        let text = ([value.title, value.subtitle, value.keywords] + value.steps + value.notes).joined(separator: " ")
        return terms.allSatisfy { text.localizedStandardContains(String($0)) }
    }
}
