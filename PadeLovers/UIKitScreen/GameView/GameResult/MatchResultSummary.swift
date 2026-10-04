import Foundation

struct MatchResultSummary {
    static func playTimeSummary(_ games: [Game]) -> String {
        let minutes = games.compactMap { game -> Int? in
            guard let text = game.score?.playTime,
                  let value = Int(text.trimmingCharacters(in: .whitespacesAndNewlines)), value >= 0 else { return nil }
            return value
        }
        guard !games.isEmpty else { return "合計プレイ時間：—" }
        guard !minutes.isEmpty else { return "合計プレイ時間：未記録（\(games.count)試合）" }
        let total = minutes.reduce(0, +)
        let duration = total >= 60 ? "\(total / 60)時間\(total % 60)分" : "\(total)分"
        let missing = games.count - minutes.count
        // 未記録を0分と見なさず、集計できた範囲を明示する。
        return "合計プレイ時間：\(duration)" + (missing > 0 ? "（記録分）\n時間未記録：\(missing)試合" : "")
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
        return ids.map { id in players.first { $0.playerID == id }?.name ?? "選手\(id + 1)" }.joined(separator: " ＋ ")
    }
}
