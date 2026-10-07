//
//  RandomNumberTableManager.swift
//  PadeLovers
//
//  Created by Yoshitaka on 2021/06/26.
//  Copyright © 2021 Yoshitaka. All rights reserved.
//

import Foundation

struct Pair {
    let number: Int
    let player1: Int
    let player2: Int
    
    func contains(number: Int) -> Bool {
        guard player1 != number else { return true }
        guard player2 != number else { return true }
        return false
    }
}

struct Match {
    let number: Int
    let pair1: Pair
    let pair2: Pair
    
    func contains(number: Int) -> Bool {
        guard pair1.player1 != number else { return true }
        guard pair1.player2 != number else { return true }
        guard pair2.player1 != number else { return true }
        guard pair2.player2 != number else { return true }
        return false
    }
    var group: String {
        var list = [pair1.player1, pair1.player2, pair2.player1, pair2.player2]
        list.sort()
        return list.map(String.init).joined(separator: ",")
    }
}

final class RandomNumberTableManager {
    // swiftlint:disable force_unwrapping
    static let shared = RandomNumberTableManager()
        
    func generateTable(playerNumber: Int) -> [Match]? {
        guard let results = SportsPairingAdapter.numberedMatches(playerCount: playerNumber) else { return nil }
        return results.enumerated().map { index, result in
            Match(number: index,
                  pair1: Pair(number: index * 2, player1: result.teamA[0], player2: result.teamA[1]),
                  pair2: Pair(number: index * 2 + 1, player1: result.teamB[0], player2: result.teamB[1]))
        }
    }
}

/// 番号だけでは同じ試合を復元できないため、生成した対戦順も一緒に保存する。
final class NumberedTableStorage {
    private let defaults: UserDefaults
    private let key = "numberedTable.progress.v1"

    init(defaults: UserDefaults = ScreenshotConfiguration.userDefaults) { self.defaults = defaults }

    private struct Snapshot: Codable {
        let version: Int
        let playerCount: Int
        let cards: [[Int]]
        let currentIndex: Int

        var isValid: Bool {
            guard version == 1, (4...16).contains(playerCount), cards.indices.contains(currentIndex),
                  cards.count == playerCount * (playerCount - 1) * (playerCount - 2) * (playerCount - 3) / 8 else { return false }
            var seen = Set<String>()
            for card in cards {
                guard card.count == 4, Set(card).count == 4,
                      card.allSatisfy({ (1...playerCount).contains($0) }) else { return false }
                let teams = [Array(card.prefix(2)).sorted(), Array(card.suffix(2)).sorted()]
                    .map { $0.map(String.init).joined(separator: ",") }.sorted()
                guard seen.insert(teams.joined(separator: ":")).inserted else { return false }
            }
            return true
        }
    }

    func load() -> (playerCount: Int, matches: [Match], currentIndex: Int)? {
        guard let data = defaults.data(forKey: key),
              let saved = try? JSONDecoder().decode(Snapshot.self, from: data), saved.isValid else { return nil }
        let matches = saved.cards.enumerated().map { index, card in
            Match(number: index,
                  pair1: Pair(number: index * 2, player1: card[0], player2: card[1]),
                  pair2: Pair(number: index * 2 + 1, player1: card[2], player2: card[3]))
        }
        return (saved.playerCount, matches, saved.currentIndex)
    }

    @discardableResult
    func save(playerCount: Int, matches: [Match], currentIndex: Int) -> Bool {
        let saved = Snapshot(version: 1, playerCount: playerCount, cards: matches.map {
            [$0.pair1.player1, $0.pair1.player2, $0.pair2.player1, $0.pair2.player2]
        }, currentIndex: currentIndex)
        guard saved.isValid, let data = try? JSONEncoder().encode(saved) else { return false }
        defaults.set(data, forKey: key)
        return true
    }
}
