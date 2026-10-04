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
        var string = ""
        list.forEach { string.append("\($0)") }
        return string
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
