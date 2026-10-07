import Foundation
// 公開版の同名メタ情報型を取り込まず、アプリの Player / Match と区別する。
import struct SportsPairing.Player
import struct SportsPairing.Matchmaker
import struct SportsPairing.FixedPair
import struct SportsPairing.MatchmakingOptions
import struct SportsPairing.MatchmakingWeights
import struct SportsPairing.RoundRobinGenerator
import struct SportsPairing.SeededRandomNumberGenerator

struct PairingParticipant<ID: Hashable & Sendable> {
    let id: ID
    var playCount: Int
    var partnerCounts: [ID: Int] = [:]
    var opponentCounts: [ID: Int] = [:]
}

struct PairingResult<ID: Hashable & Sendable> {
    let teamA: [ID]
    let teamB: [ID]
    var ids: [ID] { teamA + teamB }
}

enum PairingAdapterError: Error {
    case invalidParticipants
    case notEnoughPlayers
}

enum SportsPairingAdapter {
    /// 終了試合の位置IDから履歴を復元する。保存データへの書き込みは行わない。
    static func restoringHistory<ID>(
        participants: [PairingParticipant<ID>],
        completedMatches: [PairingResult<ID>]
    ) -> [PairingParticipant<ID>] {
        var participants = participants
        for match in completedMatches where match.teamA.count == 2 && match.teamB.count == 2 && Set(match.ids).count == 4 {
            for index in participants.indices {
                let id = participants[index].id
                let partners: [ID]
                let opponents: [ID]
                if match.teamA.contains(id) {
                    partners = match.teamA.filter { $0 != id }
                    opponents = match.teamB
                } else if match.teamB.contains(id) {
                    partners = match.teamB.filter { $0 != id }
                    opponents = match.teamA
                } else {
                    continue
                }
                for partner in partners { participants[index].partnerCounts[partner, default: 0] += 1 }
                for opponent in opponents { participants[index].opponentCounts[opponent, default: 0] += 1 }
            }
        }
        // 試合回数には途中参加補正や手動調整があるので、終了試合数で上書きしない。
        return participants
    }

    static func makeMatch<ID>(
        participants: [PairingParticipant<ID>],
        fixedPairs: [[ID]] = []
    ) throws -> PairingResult<ID> {
        guard Set(participants.map(\.id)).count == participants.count,
              fixedPairs.allSatisfy({ $0.count == 2 && $0[0] != $0[1] }),
              Set(fixedPairs.flatMap { $0 }).count == fixedPairs.count * 2 else {
            throw PairingAdapterError.invalidParticipants
        }
        let availableIDs = Set(participants.map(\.id))
        // 2人とも今回の候補にいる組だけ固定する。相方が不在でも残る選手は出場できる。
        guard participants.count >= 4 else { throw PairingAdapterError.notEnoughPlayers }
        let pairs = fixedPairs.filter { Set($0).isSubset(of: availableIDs) }.map {
            SportsPairing.FixedPair($0[0], $0[1])
        }
        let players = participants.map {
            SportsPairing.Player(id: $0.id, playCount: $0.playCount,
                                 partnerCounts: $0.partnerCounts, opponentCounts: $0.opponentCounts)
        }
        let options = SportsPairing.MatchmakingOptions<ID>(format: .doubles, fixedPairs: pairs)
        let match = try SportsPairing.Matchmaker(weights: .balanced, options: options).makeMatch(from: players)
        return PairingResult(teamA: match.teamA.players.map(\.id), teamB: match.teamB.players.map(\.id))
    }

    static func numberedMatches(playerCount: Int) -> [PairingResult<Int>]? {
        guard (4...16).contains(playerCount),
              let matches = try? SportsPairing.RoundRobinGenerator().generate(playerCount: playerCount) else { return nil }
        return matches.map { PairingResult(teamA: $0.teamA.numbers, teamB: $0.teamB.numbers) }
    }

    /// 同じシードなら同じ対戦順を返す。App Storeスクリーンショットの再現に使う。
    static func numberedMatches(playerCount: Int, seed: UInt64) -> [PairingResult<Int>]? {
        var rng = SportsPairing.SeededRandomNumberGenerator(seed: seed)
        guard (4...16).contains(playerCount),
              let matches = try? SportsPairing.RoundRobinGenerator().generate(playerCount: playerCount, using: &rng) else { return nil }
        return matches.map { PairingResult(teamA: $0.teamA.numbers, teamB: $0.teamB.numbers) }
    }
}
