import Foundation

struct MatchResultSummary {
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
