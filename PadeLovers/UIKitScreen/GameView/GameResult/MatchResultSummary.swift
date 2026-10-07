import Foundation

struct MatchResultSummary {
    static func playTimeSummary(_ games: [Game], storage: CoreDataManager? = nil) -> String {
        let minutes = games.compactMap { game -> Int? in
            guard let text = storage?.recordedPlayTime(game) ?? game.score?.playTime,
                  let value = Int(text.trimmingCharacters(in: .whitespacesAndNewlines)), value >= 0 else { return nil }
            return value
        }
        guard !games.isEmpty else { return String(localized: "合計プレイ時間：—") }
        guard !minutes.isEmpty else { return String(localized: "合計プレイ時間：未記録（\(games.count)試合）") }
        let total = minutes.reduce(0, +)
        let duration = total >= 60 ? String(localized: "\(total / 60)時間\(total % 60)分") : String(localized: "\(total)分")
        let missing = games.count - minutes.count
        // 未記録を0分と見なさず、集計できた範囲を明示する。
        return String(localized: "合計プレイ時間：\(duration)") + (missing > 0 ? String(localized: "（記録分）\n時間未記録：\(missing)試合") : "")
    }

    static func sets(_ score: Score?) -> [[Int]] {
        guard let score else { return [] }
        let values = [[Int(score.score1A), Int(score.score1B)], [Int(score.score2A), Int(score.score2B)], [Int(score.score3A), Int(score.score3B)]]
        return values.filter { $0.contains { $0 != 0 } }
    }

    static func wins(_ sets: [[Int]]) -> (a: Int, b: Int) {
        (sets.filter { $0[0] > $0[1] }.count, sets.filter { $0[1] > $0[0] }.count)
    }

    static func teamNames(game: Game, players: [Player], teamA: Bool) -> String {
        let ids = teamA ? [game.driveA, game.backA] : [game.driveB, game.backB]
        return ids.map { id in players.first { $0.playerID == id }?.name ?? String(localized: "選手\(id + 1)") }.joined(separator: String(localized: " ＋ "))
    }
}

// 簡易記録は既存Scoreに架空のセットとして保存せず、別設定で入力方式を保持する。
struct QuickMatchResult: Codable, Equatable {
    enum Kind: String, Codable { case outcome, games }
    let kind: Kind
    let a: Int
    let b: Int
    let playTime: String?
    var isValid: Bool {
        switch kind {
        case .outcome: return [(1, 0), (0, 1), (0, 0)].contains { $0.0 == a && $0.1 == b }
        case .games: return (0...99).contains(a) && (0...99).contains(b)
        }
    }
    var outcome: Int { a == b ? 0 : (a > b ? 1 : -1) }
    var displayText: String {
        let result = outcome == 0 ? String(localized: "引き分け") : (outcome > 0 ? String(localized: "チームAの勝ち") : String(localized: "チームBの勝ち"))
        return kind == .outcome ? result : String(localized: "ゲーム数 \(a) − \(b)・\(result)")
    }
}

extension MatchResultSummary {
    // 1はA勝利、-1はB勝利、0は引き分け。nilは未記録。
    static func outcome(_ game: Game, storage: CoreDataManager) -> Int? {
        if let quick = storage.quickResult(for: game) { return quick.outcome }
        let recorded = sets(game.score)
        guard !recorded.isEmpty else { return nil }
        let result = wins(recorded)
        return result.a == result.b ? 0 : (result.a > result.b ? 1 : -1)
    }

    struct Standing {
        let player: Player
        var wins = 0
        var losses = 0
        var draws = 0
        var missing = 0
        var rank: Int?
        var recorded: Int { wins + losses + draws }
    }

    static func standings(players: [Player], games: [Game], storage: CoreDataManager) -> [Standing] {
        var rows = players.map { player -> Standing in
            var row = Standing(player: player)
            for game in games where game.isEnd && [game.driveA, game.backA, game.driveB, game.backB].contains(player.playerID) {
                guard let result = outcome(game, storage: storage) else { row.missing += 1; continue }
                let own = [game.driveA, game.backA].contains(player.playerID) ? result : -result
                if own > 0 { row.wins += 1 } else if own < 0 { row.losses += 1 } else { row.draws += 1 }
            }
            return row
        }.sorted {
            if ($0.recorded > 0) != ($1.recorded > 0) { return $0.recorded > 0 }
            if $0.wins != $1.wins { return $0.wins > $1.wins }
            return $0.player.playerID < $1.player.playerID
        }
        for index in rows.indices where rows[index].recorded > 0 {
            rows[index].rank = rows.filter { $0.recorded > 0 && $0.wins > rows[index].wins }.count + 1
        }
        return rows
    }
}


extension MatchResultSummary {
    static func unrecordedGames(_ games: [Game], storage: CoreDataManager) -> [Game] {
        games.filter { $0.isEnd && outcome($0, storage: storage) == nil }
    }

    static func shareText(players: [Player], games: [Game], storage: CoreDataManager) -> String {
        let ended = games.filter(\.isEnd)
        let missing = unrecordedGames(ended, storage: storage).count
        let rows = standings(players: players, games: ended, storage: storage)
        var lines = [String(localized: "PadeLovers 試合結果"), String(localized: "終了 \(ended.count)試合・結果未入力 \(missing)試合"), String(localized: "順位は勝利数順・同数は同順位"), ""]
        lines += rows.map { row in
            let count = ended.filter { [$0.driveA, $0.backA, $0.driveB, $0.backB].contains(row.player.playerID) }.count
            return String(localized: "\(row.rank.map { String(localized: "\($0)位") } ?? String(localized: "順位なし")) \(row.player.name ?? String(localized: "選手"))：\(row.wins)勝 \(row.losses)敗 \(row.draws)分・\(count)試合")
        }
        return lines.joined(separator: "\n")
    }
}
