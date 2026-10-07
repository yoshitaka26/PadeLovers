//
//  ScreenshotConfiguration.swift
//  PadeLovers
//

import UIKit

/// App Storeスクリーンショット撮影時だけ使う起動設定。
/// Debugビルドで `--screenshot-mode` を付けて起動したときだけ有効になり、Releaseでは常に無効。
/// 撮影中は専用のUserDefaults suiteとCore Dataストアを使い、実際の利用データには触れない。
enum ScreenshotConfiguration {
    /// manifest.json の shots[].route と一致させる。
    enum Scenario: String {
        case matches, start, setup, swap, standings, rotation
    }

    private enum Argument {
        static let enabled = "--screenshot-mode"
        static let scenario = "--screenshot-scenario"
    }

    #if DEBUG
    static let isEnabled = ProcessInfo.processInfo.arguments.contains(Argument.enabled)
    #else
    static let isEnabled = false
    #endif

    static let scenario: Scenario? = {
        guard isEnabled else { return nil }
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: Argument.scenario), arguments.indices.contains(index + 1) else { return nil }
        return Scenario(rawValue: arguments[index + 1])
    }()

    private static let suiteName = "com.yoshitaka.PadeLovers.screenshot"

    /// 撮影中は起動ごとに空にした専用suite、通常は標準のUserDefaults。
    static let userDefaults: UserDefaults = {
        guard isEnabled, let suite = UserDefaults(suiteName: suiteName) else { return .standard }
        suite.removePersistentDomain(forName: suiteName)
        return suite
    }()

    /// 撮影中だけ使うCore Dataストア。通常時は nil を返し、既存のストアを使う。
    static var storeURL: URL? {
        guard isEnabled else { return nil }
        return storeDirectory.appendingPathComponent("PadeLovers")
    }

    private static var storeDirectory: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ScreenshotMode", isDirectory: true)
    }

    /// 撮影用に作ったセッションのID。撮影モード以外では nil。
    private(set) static var sessionID: String?

    /// Core Dataや画面を使う前に呼ぶ。前回の撮影データを消してから固定データを作り直す。
    static func prepareDeterministicState() {
        guard isEnabled, sessionID == nil else { return }
        try? FileManager.default.removeItem(at: storeDirectory)
        try? FileManager.default.createDirectory(at: storeDirectory, withIntermediateDirectories: true)
        _ = userDefaults
        // 旧バージョンの名簿移行を走らせない
        UserDefaultsUtil.shared.playerDataMigratedToCoreData = true
        // 画面遷移のアニメーション途中を撮らない
        UIView.setAnimationsEnabled(false)
        sessionID = ScreenshotFixture.seed()
    }

    /// 起動直後に開く画面。HomeView の NavigationStack に渡す。
    static var initialPath: [HomeView.Screen] {
        guard let scenario, let sessionID, let id = UUID(uuidString: sessionID) else { return [] }
        switch scenario {
        case .matches, .swap, .standings:
            return [.gameStartDefault(padelID: id, showGames: true)]
        case .setup:
            return [.gameStartDefault(padelID: id, showGames: false)]
        case .start:
            return [.gameStart]
        case .rotation:
            return [.randomNumber]
        }
    }

    /// 撮影対象の画面が表示を終えたことをUIテストへ伝える。
    /// 識別子だけを持つ透明なビューをウィンドウに置き、画面の見た目は変えない。
    static func markReady(_ target: Scenario, delay: TimeInterval = 1.0) {
        guard scenario == target else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            guard let window = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .flatMap(\.windows)
                .first(where: \.isKeyWindow) else { return }
            let identifier = "screenshot.ready.\(target.rawValue)"
            guard !window.subviews.contains(where: { $0.accessibilityIdentifier == identifier }) else { return }
            let marker = UIView(frame: CGRect(x: 0, y: 0, width: 1, height: 1))
            marker.backgroundColor = .clear
            marker.isUserInteractionEnabled = false
            marker.isAccessibilityElement = true
            marker.accessibilityIdentifier = identifier
            window.addSubview(marker)
        }
    }
}

/// 撮影用の固定データ。実際の保存処理を通して作り、画面は本番と同じコードで表示する。
private enum ScreenshotFixture {
    private static var isJapanese: Bool { Bundle.main.preferredLocalizations.first == "ja" }

    private static var names: [String] {
        isJapanese
            ? ["健太", "美咲", "翔太", "さくら", "大輔", "結衣", "拓海", "葵", "蓮", "陽菜", "悠真", "真央"]
            : ["Alex", "Sam", "Jordan", "Taylor", "Chris", "Jamie", "Morgan", "Riley", "Casey", "Drew", "Robin", "Quinn"]
    }

    private struct FinishedGame {
        let teamA: [Int16]
        let teamB: [Int16]
        /// チームA・チームBの獲得ゲーム数。勝敗のみの記録では 1-0 / 0-1
        let a: Int
        let b: Int
        let outcomeOnly: Bool
        let minutes: Int
    }

    private struct OngoingGame {
        let teamA: [Int16]
        let teamB: [Int16]
        let minutesAgo: Double
    }

    /// 終了した10試合（2面×5ラウンド）。各ラウンドで4人が休み、全員の試合回数が3〜4回にそろう。
    private static let finishedGames: [FinishedGame] = [
        FinishedGame(teamA: [0, 1], teamB: [2, 3], a: 6, b: 3, outcomeOnly: false, minutes: 18),
        FinishedGame(teamA: [4, 5], teamB: [6, 7], a: 6, b: 4, outcomeOnly: false, minutes: 21),
        FinishedGame(teamA: [4, 8], teamB: [5, 10], a: 3, b: 6, outcomeOnly: false, minutes: 16),
        FinishedGame(teamA: [6, 9], teamB: [7, 11], a: 1, b: 0, outcomeOnly: true, minutes: 19),
        FinishedGame(teamA: [0, 1], teamB: [8, 11], a: 6, b: 4, outcomeOnly: false, minutes: 17),
        FinishedGame(teamA: [2, 9], teamB: [3, 10], a: 7, b: 5, outcomeOnly: false, minutes: 23),
        FinishedGame(teamA: [0, 1], teamB: [4, 6], a: 6, b: 3, outcomeOnly: false, minutes: 20),
        FinishedGame(teamA: [2, 5], teamB: [3, 7], a: 1, b: 0, outcomeOnly: true, minutes: 15),
        FinishedGame(teamA: [4, 9], teamB: [6, 10], a: 4, b: 6, outcomeOnly: false, minutes: 22),
        FinishedGame(teamA: [5, 11], teamB: [7, 8], a: 6, b: 4, outcomeOnly: false, minutes: 18)
    ]

    /// 進行中の2試合。休みは試合回数がいちばん多い4人（4〜7）。
    private static let ongoingGames: [OngoingGame] = [
        OngoingGame(teamA: [0, 1], teamB: [9, 10], minutesAgo: 12.5),
        OngoingGame(teamA: [2, 8], teamB: [3, 11], minutesAgo: 6.5)
    ]

    static func seed() -> String? {
        let storage = CoreDataManager.shared
        let courtNames = (1...3).map { String(localized: "コート\($0)") }
        let id = storage.initPadel(players: [], courts: courtNames)
        guard let session = storage.loadPadel(uuidString: id) else { return nil }
        let players = storage.loadAllPlayers(uuidString: id)
        let courts = storage.loadCourts(uuidString: id)
        for (index, player) in players.enumerated() {
            player.isPlaying = index < names.count
            if index < names.count { player.name = names[index] }
        }
        session.showResult = true
        session.isReady = true

        let now = Date()
        var finished: [(Game, Int)] = []
        for (index, entry) in finishedGames.enumerated() {
            guard let game = storage.setGame(uuidString: id, saveImmediately: false) else { return nil }
            game.driveA = entry.teamA[0]; game.backA = entry.teamA[1]
            game.driveB = entry.teamB[0]; game.backB = entry.teamB[1]
            game.startAt = now.addingTimeInterval(-Double(finishedGames.count - index + 1) * 25 * 60)
            game.isEnd = true
            for player in players where (entry.teamA + entry.teamB).contains(player.playerID) { player.counts += 1 }
            finished.append((game, index))
        }
        for (index, entry) in ongoingGames.enumerated() {
            guard let game = storage.setGame(uuidString: id, saveImmediately: false) else { return nil }
            game.driveA = entry.teamA[0]; game.backA = entry.teamA[1]
            game.driveB = entry.teamB[0]; game.backB = entry.teamB[1]
            game.startAt = now.addingTimeInterval(-entry.minutesAgo * 60)
            game.court = courts[index]
            for player in players where (entry.teamA + entry.teamB).contains(player.playerID) { game.addToPlayers(player) }
        }
        session.date = now
        storage.saveContext()

        // 結果と時間はobjectIDが確定した保存後に記録する
        for (game, index) in finished {
            let entry = finishedGames[index]
            let result = QuickMatchResult(kind: entry.outcomeOnly ? .outcome : .games, a: entry.a, b: entry.b, playTime: nil)
            _ = storage.saveQuickResult(game: game, result: result)
            if let start = game.startAt {
                storage.recordEndedTime(game, endedAt: start.addingTimeInterval(Double(entry.minutes) * 60))
            }
        }
        _ = storage.saveFixedPairs([[0, 1], [4, 5]], uuidString: id,
                                   pausedPairs: [CoreDataManager.fixedPairKey([4, 5])])
        UserDefaultsUtil.shared.padelID = id
        UserDefaultsUtil.shared.courtNames = Array(courtNames.prefix(2))
        seedNumberedTable()
        return id
    }

    /// 乱数表は8人・第4試合まで進んだ状態にする。
    private static func seedNumberedTable() {
        guard let results = SportsPairingAdapter.numberedMatches(playerCount: 8, seed: 20261008) else { return }
        let matches = results.enumerated().map { index, result in
            Match(number: index,
                  pair1: Pair(number: index * 2, player1: result.teamA[0], player2: result.teamA[1]),
                  pair2: Pair(number: index * 2 + 1, player1: result.teamB[0], player2: result.teamB[1]))
        }
        NumberedTableStorage(defaults: ScreenshotConfiguration.userDefaults)
            .save(playerCount: 8, matches: matches, currentIndex: 3)
    }
}
