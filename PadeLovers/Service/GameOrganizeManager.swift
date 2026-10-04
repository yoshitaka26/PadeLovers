//
//  GameCreateManager.swift
//  PadeLovers
//
//  Created by Yoshitaka on 2021/06/10.
//  Copyright © 2021 Yoshitaka. All rights reserved.
//

import Foundation

enum PositionType: String {
    case driveA
    case backA
    case driveB
    case backB
}

enum PairingType {
    case pairingA
    case pairingB
}

final class GameOrganizeManager {
    static let shared = GameOrganizeManager()
    let coreDataManager: CoreDataManager

    init(coreDataManager: CoreDataManager = .shared) {
        self.coreDataManager = coreDataManager
    }
    
    @discardableResult
    func organaizeMatch(courtID: Int? = nil) -> Bool {
        let padelID = UserDefaultsUtil.shared.padelID ?? ""
        guard let padel = coreDataManager.loadPadel(uuidString: padelID),
              let court = coreDataManager.loadCourts(uuidString: padelID).first(where: {
                  $0.isOn && $0.onGame == nil && (courtID == nil || Int($0.courtID) == courtID)
              }) else { return false }
        guard padel.isReady,
              let (result, players) = makeResult(padelID: padelID) else { return false }
        // 生成成功後にだけ保存オブジェクトを作り、空の試合を残さない。
        guard let newGame = coreDataManager.setGame(uuidString: padelID, saveImmediately: false) else { return false }
        newGame.driveA = result.teamA[0]
        newGame.backA = result.teamA[1]
        newGame.driveB = result.teamB[0]
        newGame.backB = result.teamB[1]
        for player in players where result.ids.contains(player.playerID) { newGame.addToPlayers(player) }
        newGame.court = court
        padel.save()
        return true
    }

    func getMinCountsWithPlayers(players: [Player]) -> Int16 {
        var countsArray = [Int16]()
        players.forEach { countsArray.append($0.counts) }
        guard let min = countsArray.min() else { return 0 }
        return min
    }
    
    func gameEnd(courtID: Int, endedAt: Date = Date()) {
        let padelID = UserDefaultsUtil.shared.padelID ?? ""
        guard let padel = coreDataManager.loadPadel(uuidString: padelID),
              let game = coreDataManager.loadOnGames(uuidString: padelID).first(where: {
                  Int($0.court?.courtID ?? -1) == courtID
              }), !game.isEnd else { return }
        // 終了試合に残る4人の位置IDが履歴の正本。旧pair1/pair2には加算しない。
        let players = game.players?.allObjects as? [Player] ?? []
        for player in players { player.counts += 1 }
        game.isEnd = true
        game.court = nil
        if let related = game.players { game.removeFromPlayers(related) }
        padel.date = endedAt
        padel.save()
        coreDataManager.recordEndedTime(game, endedAt: endedAt)
    }

    func gameDelete(courtID: Int) {
        let padelID = UserDefaultsUtil.shared.padelID ?? ""
        let games = coreDataManager.loadOnGames(uuidString: padelID)
        
        let game = games.filter {
            guard let court = $0.court, court.onGame != nil else { return false }
            return court.courtID == courtID
        }
        guard let selectedGame = game.first else { fatalError("試合取得失敗") }
        guard !selectedGame.isEnd else { fatalError("終了済みの試合は消せない") }
        coreDataManager.deleteGame(uuidString: padelID, gameID: selectedGame.gameID)
    }
    // 表示後に試合状態が変わっていた場合は、意図しない相手への交換を行わない。
    func replacePlayer(source: Player, target: Player, expectedSourceGame: Game, expectedTargetGame: Game?) -> Bool {
        guard source != target, !source.isDeleted, !target.isDeleted,
              source.isPlaying, target.isPlaying, source.padelID == target.padelID,
              let game = source.onGame, game == expectedSourceGame, !game.isDeleted, !game.isEnd,
              target.onGame == expectedTargetGame else { return false }
        let other = target.onGame
        guard other == nil || (other?.isEnd == false && other?.isDeleted == false) else { return false }
        let affected = other == nil || other == game ? [game] : [game, other!]
        let snapshot = affected.map { ($0, [$0.driveA, $0.backA, $0.driveB, $0.backB], $0.players ?? NSSet()) }
        guard snapshot.allSatisfy({ Set($0.1).count == 4 }),
              snapshot[0].1.contains(source.playerID),
              other == nil || snapshot.contains(where: { $0.0 == other && $0.1.contains(target.playerID) }) else { return false }
        for current in affected {
            let swapped = [current.driveA, current.backA, current.driveB, current.backB].map { id in
                if id == source.playerID { return target.playerID }
                if id == target.playerID { return source.playerID }
                return id
            }
            current.driveA = swapped[0]; current.backA = swapped[1]
            current.driveB = swapped[2]; current.backB = swapped[3]
        }
        if other != game {
            game.removeFromPlayers(source)
            other?.removeFromPlayers(target)
            game.addToPlayers(target)
            other?.addToPlayers(source)
        }
        do {
            try coreDataManager.managerObjectContext.save()
            return true
        } catch {
            // 他の編集までrollbackせず、この交換で変更した試合だけ元に戻す。
            for (current, _, _) in snapshot {
                if let players = current.players { current.removeFromPlayers(players) }
            }
            for (current, ids, players) in snapshot {
                current.driveA = ids[0]; current.backA = ids[1]; current.driveB = ids[2]; current.backB = ids[3]
                current.addToPlayers(players)
            }
            return false
        }
    }

    func replacePlayersFromWaiting(player1: Player, _player2: Player?) -> Player? {
        let padelID = UserDefaultsUtil.shared.padelID ?? ""
        guard let padel = coreDataManager.loadPadel(uuidString: padelID) else { fatalError("padelデータが存在しない") }
        var tempPlayer2 = _player2
        if _player2 == nil {
            let players = coreDataManager.loadPlayersForNewGame(uuidString: padelID)
            let minCounts = getMinCountsWithPlayers(players: players)
            let tempPlayers = players.filter { $0.counts == minCounts }
            guard let replacePlayer = tempPlayers.randomElement() else { return nil }
            tempPlayer2 = replacePlayer
        }

        guard let player2 = tempPlayer2 else { return nil }

        guard let game = player1.onGame else { return nil }
        guard player2.onGame == nil else { return nil }
        if game.driveA == player1.playerID { game.driveA = player2.playerID }
        if game.backA == player1.playerID { game.backA = player2.playerID }
        if game.driveB == player1.playerID { game.driveB = player2.playerID }
        if game.backB == player1.playerID { game.backB = player2.playerID }
        game.removeFromPlayers(player1)
        game.addToPlayers(player2)
        padel.save()

        return player2
    }
    func replacePlayersOnSameGame(player1: Player, player2: Player) {
        let padelID = UserDefaultsUtil.shared.padelID ?? ""
        guard let padel = coreDataManager.loadPadel(uuidString: padelID) else {
            fatalError("padelデータが存在しない")
        }
        guard let game = player1.onGame else { return }
        guard let anotherGame = player2.onGame else { return }
        guard game == anotherGame else { return }
        
        switch game.driveA {
        case player1.playerID:
            game.driveA = player2.playerID
        case player2.playerID:
            game.driveA = player1.playerID
        default:
            break
        }
        switch game.backA {
        case player1.playerID:
            game.backA = player2.playerID
        case player2.playerID:
            game.backA = player1.playerID
        default:
            break
        }
        switch game.driveB {
        case player1.playerID:
            game.driveB = player2.playerID
        case player2.playerID:
            game.driveB = player1.playerID
        default:
            break
        }
        switch game.backB {
        case player1.playerID:
            game.backB = player2.playerID
        case player2.playerID:
            game.backB = player1.playerID
        default:
            break
        }
        padel.save()
    }
    
    func replacePlayersFromAnotherGame(player1: Player, player2: Player) {
        let padelID = UserDefaultsUtil.shared.padelID ?? ""
        guard let padel = coreDataManager.loadPadel(uuidString: padelID) else {
            fatalError("padelデータが存在しない")
        }
        guard let game = player1.onGame else { return }
        guard let anotherGame = player2.onGame else { return }
        
        if game.driveA == player1.playerID { game.driveA = player2.playerID }
        if game.backA == player1.playerID { game.backA = player2.playerID }
        if game.driveB == player1.playerID { game.driveB = player2.playerID }
        if game.backB == player1.playerID { game.backB = player2.playerID }
        
        if anotherGame.driveA == player2.playerID { anotherGame.driveA = player1.playerID }
        if anotherGame.backA == player2.playerID { anotherGame.backA = player1.playerID }
        if anotherGame.driveB == player2.playerID { anotherGame.driveB = player1.playerID }
        if anotherGame.backB == player2.playerID { anotherGame.backB = player1.playerID }
        
        game.removeFromPlayers(player1)
        anotherGame.removeFromPlayers(player2)
        anotherGame.addToPlayers(player1)
        game.addToPlayers(player2)
        padel.save()
    }
    
    @discardableResult
    func reOrganizeGame(courtID: Int) -> Bool {
        let padelID = UserDefaultsUtil.shared.padelID ?? ""
        guard let game = coreDataManager.loadOnGames(uuidString: padelID).first(where: {
            Int($0.court?.courtID ?? -1) == courtID
        }), let (result, players) = makeResult(
            padelID: padelID, including: game.players?.allObjects as? [Player] ?? []
        ) else { return false }
        // 成功時だけ既存試合を更新する。失敗時は元の参加者・コート・記録を維持する。
        if let related = game.players { game.removeFromPlayers(related) }
        game.driveA = result.teamA[0]
        game.backA = result.teamA[1]
        game.driveB = result.teamB[0]
        game.backB = result.teamB[1]
        for player in players where result.ids.contains(player.playerID) { game.addToPlayers(player) }
        game.startAt = Date()
        game.save()
        return true
    }

    private func makeResult(padelID: String, including additional: [Player] = []) -> (PairingResult<Int16>, [Player])? {
        guard let padel = coreDataManager.loadPadel(uuidString: padelID) else { return nil }
        let waiting = coreDataManager.loadPlayersForNewGame(uuidString: padelID)
        let players = waiting + additional.filter { player in
            player.isPlaying && !waiting.contains(where: { $0.playerID == player.playerID })
        }
        let history = coreDataManager.loadGamesForResult(uuidString: padelID).map {
            PairingResult(teamA: [$0.driveA, $0.backA], teamB: [$0.driveB, $0.backB])
        }
        let participants = SportsPairingAdapter.restoringHistory(
            participants: players.map { PairingParticipant(id: $0.playerID, playCount: Int($0.counts)) },
            completedMatches: history
        )
        guard let pairs = coreDataManager.loadActiveFixedPairs(uuidString: padelID) else { return nil }
        guard let result = try? SportsPairingAdapter.makeMatch(participants: participants, fixedPairs: pairs),
              result.teamA.count == 2, result.teamB.count == 2 else { return nil }
        return (result, players)
    }
}
