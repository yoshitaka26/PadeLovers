//
//  CoreDataManager.swift
//  PadeLovers
//
//  Created by Yoshitaka on 2021/05/20.
//  Copyright © 2021 Yoshitaka. All rights reserved.
//

import UIKit
import CoreData

enum CoreDataObjectType: String {
    case padel = "Padel"
    case game = "Game"
    case player = "Player"
    case pairingA = "PairingA"
    case pairingB = "PairingB"
    case court = "Court"
    case score = "Score"
    case masterPlayer = "MasterPlayer"
    case masterPlayerGroup = "MasterPlayerGroup"
}

final class CoreDataManager {
    // swiftlint:disable force_unwrapping
    static let shared = CoreDataManager()
    var fixedPairDefaults: UserDefaults = ScreenshotConfiguration.userDefaults
    var resultDefaults: UserDefaults = ScreenshotConfiguration.userDefaults
    
    lazy var managerObjectModel = { () -> NSManagedObjectModel in
        let modelURL = Bundle.main.url(forResource: "PadeLovers", withExtension: "momd")
        let managedObjectModel = NSManagedObjectModel(contentsOf: modelURL!)!
        return managedObjectModel
    }()
    
    lazy var persistentContainer: NSPersistentContainer = {
        let container = NSPersistentContainer(name: "PadeLovers")
        container.loadPersistentStores { _, error in
            if let error = error as NSError? {
                fatalError("Unresolved error \(error), \(error.userInfo)")
            }
        }
        return container
    }()
    lazy var persistentStoreCoordinator = { () -> NSPersistentStoreCoordinator in
        // 撮影モードでは専用ストアを使い、実際の試合データに触れない
        let storeURL = ScreenshotConfiguration.storeURL ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).last?.appendingPathComponent("PadeLovers")
        let options = [NSInferMappingModelAutomaticallyOption: true, NSMigratePersistentStoresAutomaticallyOption: true]
        let persistentStoreCoordinator = NSPersistentStoreCoordinator(managedObjectModel: managerObjectModel)
        do {
            try persistentStoreCoordinator.addPersistentStore(ofType: NSSQLiteStoreType, configurationName: nil, at: storeURL, options: options)
        } catch {
            print(error)
        }
        return persistentStoreCoordinator
    }()
    lazy var managerObjectContext = { () -> NSManagedObjectContext in
        /**
         パラメータ:CoreData環境スレッド
         NSMainQueueConcurrencyType:メインスレッド       遅滞なく保管
         NSPrivateQueueConcurrencyType:分岐スレッド  遅れて保管
         */
        let context = NSManagedObjectContext(concurrencyType: NSManagedObjectContextConcurrencyType.mainQueueConcurrencyType)
        // ストレージスケジューラを設定する
        context.persistentStoreCoordinator = persistentStoreCoordinator
        return context
    }()
}

extension CoreDataManager: CoreDataManagerable {
    func initPadel(players: [MasterPlayer], courts: [String]) -> String {
        let main = createNewObject(objectType: .padel) as! Padel
        let ID = UUID()
        main.padelID = ID
        main.date = Date()
        for index in 0...2 {
            let court = createNewObject(objectType: .court) as! Court
            court.courtID = Int16(index)
            if index < courts.count {
                if courts[index] != "" {
                    court.name = courts[index]
                    court.isOn = index < 2 ? true : false
                } else {
                    court.name = String(localized: "コート\(index + 1)")
                    court.isOn = false
                }
            } else {
                court.name = String(localized: "コート\(index + 1)")
                court.isOn = false
            }
            court.padelID = ID
            court.onGame = nil
            main.insertIntoCourts(court, at: index)
        }
        for index in 0...20 {
            let player = createNewObject(objectType: .player) as! Player
            player.padelID = ID
            player.playerID = Int16(index)
            if index < players.count {
                player.name = players[index].name
                player.isPlaying = index < 12 ? true : false
            } else {
                player.name = String(localized: "ゲスト\(index - players.count + 1)")
                player.gender = true
                player.isPlaying = false
            }
            player.pair1 = [Int16(index)]
            player.pair2 = [Int16(index)]
            main.insertIntoPlayers(player, at: index)
        }
        let pairingA = createNewObject(objectType: .pairingA) as! PairingA
        pairingA.padelID = ID
        pairingA.padel = main
        let pairingB = createNewObject(objectType: .pairingB) as! PairingB
        pairingB.padelID = ID
        pairingB.padel = main
        saveContext()
        return ID.uuidString
    }
    func deletePadel(uuidString: String) -> Bool {
        let fetchRequest = createRequest(objectType: .padel)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@", "padelID", uuid!)
        fetchRequest.predicate = predicate
        do {
            let padels = try managerObjectContext.fetch(fetchRequest) as! [Padel]
            guard let padel = padels.first else { return false }
            guard let players = padel.players else { return false }
            guard let courts = padel.courts else { return false }
            if let pairingA = padel.pairingA { managerObjectContext.delete(pairingA) }
            if let pairingB = padel.pairingB { managerObjectContext.delete(pairingB) }
            courts.forEach { managerObjectContext.delete($0 as! NSManagedObject) }
            players.forEach { managerObjectContext.delete($0 as! NSManagedObject) }
            deleteAllGames(uuidString: uuidString)
            managerObjectContext.delete(padel)
            try managerObjectContext.save()
            removeExtraFixedPairs(uuidString: uuidString)
            removePausedFixedPairs(uuidString: uuidString)
            removeQuickResults(uuidString: uuidString)
            removeAppearanceAdjustments(uuidString: uuidString)
            return true
        } catch {
            fatalError("loadData error")
        }
    }
    func loadAllPadelNew() -> [Padel] {
        let fetchRequest = createRequest(objectType: .padel)
        let sortDescriptor = NSSortDescriptor(key: "date", ascending: false)
        fetchRequest.sortDescriptors = [sortDescriptor]
        do {
            let padels = try managerObjectContext.fetch(fetchRequest) as! [Padel]
            return padels
        } catch {
            fatalError("loadData error")
        }
    }
    func loadAllPadelOld() -> [Padel] {
        let fetchRequest = createRequest(objectType: .padel)
        let sortDescriptor = NSSortDescriptor(key: "date", ascending: true)
        fetchRequest.sortDescriptors = [sortDescriptor]
        do {
            let padels = try managerObjectContext.fetch(fetchRequest) as! [Padel]
            return padels
        } catch {
            fatalError("loadData error")
        }
    }
    func loadPadel(uuidString: String) -> Padel? {
        let fetchRequest = createRequest(objectType: .padel)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@", "padelID", uuid!)
        fetchRequest.predicate = predicate
        do {
            let padels = try managerObjectContext.fetch(fetchRequest) as! [Padel]
            guard let padel = padels.first else { return nil }
            return padel
        } catch {
            fatalError("loadData error")
        }
    }
    func loadOnGames(uuidString: String) -> [Game] {
        let fetchRequest = createRequest(objectType: .game)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@", "padelID", uuid!)
        fetchRequest.predicate = predicate
        let sortDescriptor = NSSortDescriptor(key: "startAt", ascending: true)
        fetchRequest.sortDescriptors = [sortDescriptor]
        do {
            var games = try managerObjectContext.fetch(fetchRequest) as! [Game]
            games = games.filter { !$0.isEnd }
            return games
        } catch {
            fatalError("loadData error")
        }
    }
    func loadGameByCourtId(uuidString: String, courtID: Int16) -> Game? {
        let fetchRequest = createRequest(objectType: .game)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@ AND %K == %@", "padelID", uuid!, "isEnd", NSNumber(value: false))
        fetchRequest.predicate = predicate
        do {
            var games = try managerObjectContext.fetch(fetchRequest) as! [Game]
            games = games.filter {
                guard let court = $0.court, court.onGame != nil else { return false }
                return court.courtID == courtID
            }
            guard let game = games.first else { return nil }
            return game
        } catch {
            fatalError("loadData error")
        }
    }
    func loadGamesForResult(uuidString: String) -> [Game] {
        let fetchRequest = createRequest(objectType: .game)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@ AND %K == %@", "padelID", uuid!, "isEnd", NSNumber(value: true))
        fetchRequest.predicate = predicate
        let sortDescriptor = NSSortDescriptor(key: "gameID", ascending: true)
        fetchRequest.sortDescriptors = [sortDescriptor]
        do {
            let games = try managerObjectContext.fetch(fetchRequest) as! [Game]
            return games
        } catch {
            fatalError("loadData error")
        }
    }
    func loadPlayersOfGameByCourtID(uuidString: String, courtID: Int) -> [Player] {
        let fetchRequest = createRequest(objectType: .court)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@ AND %K = %d", "padelID", uuid!, "courtID", courtID)
        fetchRequest.predicate = predicate
        do {
            let courts = try managerObjectContext.fetch(fetchRequest) as! [Court]
            guard let court = courts.first, let game = court.onGame else { return [] }
            guard let players = game.players else { return [] }
            return players.allObjects as! [Player]
        } catch {
            fatalError("countPlayers error")
        }
    }
    func deleteGame(uuidString: String, gameID: Int16) {
        guard let padel = loadPadel(uuidString: uuidString) else { return }
        let fetchRequest = createRequest(objectType: .game)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@ AND %K = %d", "padelID", uuid!, "gameID", gameID)
        fetchRequest.predicate = predicate
        do {
            let games = try managerObjectContext.fetch(fetchRequest) as! [Game]
            padel.gameCounts -= 1
            games.forEach {
                padel.removeFromGames($0)
                managerObjectContext.delete($0)
            }
            saveContext()
        } catch {
            fatalError("loadData error")
        }
    }
    func deleteAllGames(uuidString: String) {
        let fetchRequest = createRequest(objectType: .game)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@", "padelID", uuid!)
        fetchRequest.predicate = predicate
        do {
            let games = try managerObjectContext.fetch(fetchRequest) as! [Game]
            games.forEach {
                if let score = $0.score {
                    managerObjectContext.delete(score)
                }
                managerObjectContext.delete($0)
            }
        } catch {
            fatalError("loadData error")
        }
    }
    // MARK: Player
    func loadAllPlayers(uuidString: String) -> [Player] {
        let fetchRequest = createRequest(objectType: .player)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@", "padelID", uuid!)
        fetchRequest.predicate = predicate
        let sortDescriptor = NSSortDescriptor(key: "playerID", ascending: true)
        fetchRequest.sortDescriptors = [sortDescriptor]
        do {
            let players = try managerObjectContext.fetch(fetchRequest) as! [Player]
            return players
        } catch {
            fatalError("loadData error")
        }
    }
    func loadPlayingPlayers(uuidString: String) -> [Player] {
        let fetchRequest = createRequest(objectType: .player)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@ AND %K == %@", "padelID", uuid!, "isPlaying", NSNumber(value: true))
        fetchRequest.predicate = predicate
        let sortDescriptor = NSSortDescriptor(key: "playerID", ascending: true)
        fetchRequest.sortDescriptors = [sortDescriptor]
        do {
            let players = try managerObjectContext.fetch(fetchRequest) as! [Player]
            return players
        } catch {
            fatalError("countPlayers error")
        }
    }
    func loadPlayersForResultData(uuidString: String) -> [Player] {
        let fetchRequest = createRequest(objectType: .player)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@", "padelID", uuid!)
        fetchRequest.predicate = predicate
        let sortDescriptor = NSSortDescriptor(key: "playerID", ascending: true)
        let sortDescriptorAdditional = NSSortDescriptor(key: "isPlaying", ascending: false)
        fetchRequest.sortDescriptors = [sortDescriptorAdditional, sortDescriptor]
        do {
            var players = try managerObjectContext.fetch(fetchRequest) as! [Player]
            players = players.filter { $0.isPlaying || $0.counts > 0 }
            return players
        } catch {
            fatalError("loadData error")
        }
    }
    // 表示名だけを変え、選手IDで管理する組み合わせ・履歴・固定ペアは維持する。
    func renamePlayer(_ player: Player, to name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !player.isDeleted,
              player.managedObjectContext === managerObjectContext else { return false }
        let previous = player.name
        player.name = trimmed
        do {
            try managerObjectContext.save()
            return true
        } catch {
            player.name = previous
            return false
        }
    }

    func renameCourt(_ court: Court, to name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !court.isDeleted,
              court.managedObjectContext === managerObjectContext else { return false }
        let previous = court.name
        court.name = trimmed
        do {
            try managerObjectContext.save()
            return true
        } catch {
            court.name = previous
            return false
        }
    }

    func loadPlayersForNewGame(uuidString: String) -> [Player] {
        let fetchRequest = createRequest(objectType: .player)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@ AND %K == %@", "padelID", uuid!, "isPlaying", NSNumber(value: true))
        fetchRequest.predicate = predicate
        let sortDescriptor = NSSortDescriptor(key: "playerID", ascending: true)
        fetchRequest.sortDescriptors = [sortDescriptor]
        do {
            var players = try managerObjectContext.fetch(fetchRequest) as! [Player]
            players = players.filter {
                guard let onGame = $0.onGame else { return true }
                if onGame.isEnd { return true }
                return false
            }
            return players
        } catch {
            fatalError("loadData error")
        }
    }
    func loadPlayersOnGame(uuidString: String, gameID: Int16) -> [Player] {
        let fetchRequest = createRequest(objectType: .game)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@ AND %K = %d", "padelID", uuid!, "gameID", gameID)
        fetchRequest.predicate = predicate
        do {
            let games = try managerObjectContext.fetch(fetchRequest) as! [Game]
            guard let game = games.first, let players = game.players else { return [] }
            return players.allObjects as! [Player]
        } catch {
            fatalError("loadData error")
        }
    }
    func countPlayers(uuidString: String) -> Int {
        let fetchRequest = createRequest(objectType: .player)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@ AND %K == %@", "padelID", uuid!, "isPlaying", NSNumber(value: true))
        fetchRequest.predicate = predicate
        do {
            let players = try managerObjectContext.fetch(fetchRequest) as! [Player]
            return players.count
        } catch {
            fatalError("countPlayers error")
        }
    }
    func minPlayersCount(uuidString: String) -> Int {
        // 固定ペアは参加者の中から組むため、追加の待機人数を要求しない。
        return loadCourtsIsOn(uuidString: uuidString).count * 4
    }

    func loadPlayerForEditingData(uuidString: String, playerID: Int) -> Player? {
        let fetchRequest = createRequest(objectType: .player)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@ AND %K = %d", "padelID", uuid!, "playerID", playerID)
        fetchRequest.predicate = predicate
        do {
            let players = try managerObjectContext.fetch(fetchRequest) as! [Player]
            guard let player = players.first else { return nil }
            return player
        } catch {
            fatalError("countPlayers error")
        }
    }
    func updateIsPlaying(uuidString: String, playerID: Int, isOn isPlaying: Bool) -> Int {
        let fetchRequest = createRequest(objectType: .player)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@ AND %K = %d", "padelID", uuid!, "playerID", playerID)
        fetchRequest.predicate = predicate
        do {
            let players = try managerObjectContext.fetch(fetchRequest) as! [Player]
            guard let player = players.first else { return 0 }
            let min = checkMinCountForNewPlayer(uuidString: uuidString)
            player.isPlaying = isPlaying
            if isPlaying {
                if player.counts < min {
                    player.counts = min
                    saveContext()
                    return Int(min)
                } else {
                        return 0
                    }
            } else {
                // 休憩してもペア登録は保持する。生成時には相方だけでも出場できる。
                if player.counts > 0 {
                    return -2
                }
            }
            return 0
        } catch {
            fatalError("countPlayers error")
        }
    }
    // MARK: GameResult
    func updateShowResult(uuidString: String, isOn: Bool) {
        let fetchRequest = createRequest(objectType: .padel)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@", "padelID", uuid!)
        fetchRequest.predicate = predicate
        do {
            let padels = try managerObjectContext.fetch(fetchRequest) as! [Padel]
            guard let padel = padels.first else { return }
            padel.showResult = isOn
            saveContext()
        } catch {
            fatalError("loadData error")
        }
    }
    // MARK: Court
    func loadCourts(uuidString: String) -> [Court] {
        let fetchRequest = createRequest(objectType: .court)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@", "padelID", uuid!)
        fetchRequest.predicate = predicate
        let sortDescriptor = NSSortDescriptor(key: "courtID", ascending: true)
        fetchRequest.sortDescriptors = [sortDescriptor]
        do {
            let courts = try managerObjectContext.fetch(fetchRequest) as! [Court]
            return courts
        } catch {
            fatalError("loadData error")
        }
    }
    func loadCourt(uuidString: String, courtID: Int16) -> Court? {
        let fetchRequest = createRequest(objectType: .court)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@ AND %K = %d", "padelID", uuid!, "courtID", courtID)
        fetchRequest.predicate = predicate
        do {
            let courts = try managerObjectContext.fetch(fetchRequest) as! [Court]
            guard let court = courts.first else { return nil }
            return court
        } catch {
            fatalError("countPlayers error")
        }
    }
    func loadCourtsIsOn(uuidString: String) -> [Court] {
        let fetchRequest = createRequest(objectType: .court)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@ AND %K == %@", "padelID", uuid!, "isOn", NSNumber(value: true))
        fetchRequest.predicate = predicate
        let sortDescriptor = NSSortDescriptor(key: "courtID", ascending: true)
        fetchRequest.sortDescriptors = [sortDescriptor]
        do {
            let courts = try managerObjectContext.fetch(fetchRequest) as! [Court]
            return courts
        } catch {
            fatalError("loadData error")
        }
    }
    func updateCourtIsOn(uuidString: String, courtID: Int, isOn: Bool) -> Bool {
        let fetchRequest = createRequest(objectType: .court)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@ AND %K = %d", "padelID", uuid!, "courtID", courtID)
        fetchRequest.predicate = predicate
        do {
            let courts = try managerObjectContext.fetch(fetchRequest) as! [Court]
            guard let court = courts.first else { return false }
            // 利用設定の変更で試合を削除しない。最後の1面も変更前に保護する。
            if !isOn {
                guard court.onGame == nil,
                      loadCourtsIsOn(uuidString: uuidString).contains(where: { $0 != court }) else { return false }
            }
            court.isOn = isOn
            saveContext()
            return true
        } catch {
            fatalError("countPlayers error")
        }
    }
    func returnEmptyCourtNum(uuidString: String) -> Int {
        let fetchRequest = createRequest(objectType: .court)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@", "padelID", uuid!)
        fetchRequest.predicate = predicate
        let sortDescriptor = NSSortDescriptor(key: "courtID", ascending: true)
        fetchRequest.sortDescriptors = [sortDescriptor]
        do {
            let courts = try managerObjectContext.fetch(fetchRequest) as! [Court]
            var num = 0
            for court in courts {
                if court.isOn && court.onGame == nil { num += 1 }
            }
            return num
        } catch {
            fatalError("loadData error")
        }
    }
    // MARK: Pairing
    func loadPairing(uuidString: String) -> [Pairing] {
        let fetchRequest = createRequest(objectType: .padel)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@", "padelID", uuid!)
        fetchRequest.predicate = predicate
        do {
            let padels = try managerObjectContext.fetch(fetchRequest) as! [Padel]
            guard let padel = padels.first, let pairingA = padel.pairingA, let pairingB = padel.pairingB else { return [] }
            return [pairingA, pairingB]
        } catch {
            fatalError("loadData error")
        }
    }
    func updatePairing(uuidString: String, pairingType: PairingType, isOn: Bool) {
        let objectType = changePairingTypeToObjectType(pairingType: pairingType)
        let fetchRequest = createRequest(objectType: objectType)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@", "padelID", uuid!)
        fetchRequest.predicate = predicate
        do {
            let pairing = try managerObjectContext.fetch(fetchRequest)
            if let paringA = pairing as? [PairingA] { paringA.first?.isOn = isOn }
            if let paringB = pairing as? [PairingB] { paringB.first?.isOn = isOn }
            saveContext()
        } catch {
            fatalError("loadData error")
        }
    }
    func deletePairing(uuidString: String, pairingType: PairingType) {
        let objectType = changePairingTypeToObjectType(pairingType: pairingType)
        let fetchRequest = createRequest(objectType: objectType)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@", "padelID", uuid!)
        fetchRequest.predicate = predicate
        do {
            let pairing = try managerObjectContext.fetch(fetchRequest)
            if let paring = pairing as? [PairingA] {
                guard pairing.count == 1 else { return }
                guard let pairingA = paring.first else { return }
                if let pairingPlayers = pairingA.pairing {
                    pairingA.removeFromPairing(pairingPlayers)
                    pairingA.isOn = false
                }
            }
            if let pairing = pairing as? [PairingB] {
                guard pairing.count == 1 else { return }
                guard let pairingB = pairing.first else { return }
                if let pairingPlayers = pairingB.pairing {
                    pairingB.removeFromPairing(pairingPlayers)
                    pairingB.isOn = false
                }
            }
            saveContext()
        } catch {
            fatalError("loadData error")
        }
    }
    func loadPlayersForPairing(uuidString: String, pairingType: PairingType) -> [Player] {
        let fetchRequest = createRequest(objectType: .player)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@ AND %K == %@", "padelID", uuid!, "isPlaying", NSNumber(value: true))
        fetchRequest.predicate = predicate
        let sortDescriptor = NSSortDescriptor(key: "playerID", ascending: true)
        fetchRequest.sortDescriptors = [sortDescriptor]
        do {
            var players = try managerObjectContext.fetch(fetchRequest) as! [Player]
            players = players.filter { $0.isPairingEnable(type: pairingType) }
            return players
        } catch {
            fatalError("loadData error")
        }
    }
    func loadPairedPlayers(uuidString: String, pairingType: PairingType) -> [Player]? {
        let fetchRequest = createRequest(objectType: .player)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@ AND %K == %@", "padelID", uuid!, "isPlaying", NSNumber(value: true))
        fetchRequest.predicate = predicate
        let sortDescriptor = NSSortDescriptor(key: "playerID", ascending: true)
        fetchRequest.sortDescriptors = [sortDescriptor]
        do {
            var players = try managerObjectContext.fetch(fetchRequest) as! [Player]
            players = players.filter { $0.isPairedPlayer(type: pairingType) }
            guard players.count == 2 else { return nil }
            return players
        } catch {
            fatalError("loadData error")
        }
    }
    func checkMinCountOfPlayingGame(uuidString: String) -> Int16 {
        let fetchRequest = createRequest(objectType: .player)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@ AND %K == %@", "padelID", uuid!, "isPlaying", NSNumber(value: true))
        fetchRequest.predicate = predicate
        do {
            let players = try managerObjectContext.fetch(fetchRequest) as! [Player]
            var countsArray: [Int16] = []
            players.forEach { countsArray.append($0.counts) }
            guard let minCount = countsArray.min() else { return 0 }
            return minCount
        } catch {
            fatalError("loadData error")
        }
    }
    func checkMinCountForNewPlayer(uuidString: String) -> Int16 {
        let fetchRequest = createRequest(objectType: .player)
        let uuid = NSUUID(uuidString: uuidString)
        let predicate = NSPredicate(format: "%K == %@ AND %K == %@", "padelID", uuid!, "isPlaying", NSNumber(value: true))
        fetchRequest.predicate = predicate
        do {
            let players = try managerObjectContext.fetch(fetchRequest) as! [Player]
            var countsArray: [Int16] = []
            players.forEach {
                if let onGame = $0.onGame, !onGame.isEnd {
                    countsArray.append($0.counts + 1)
                } else {
                    countsArray.append($0.counts)
                }
            }
            guard let minCount = countsArray.min() else { return 0 }
            return minCount
        } catch {
            fatalError("loadData error")
        }
    }
    func setReadyStatusOnPadel(uuidString: String, isReady: Bool) {
        guard let padel = loadPadel(uuidString: uuidString) else { return }
        padel.isReady = isReady
        saveContext()
    }
    func checkReadyStatus(uuidString: String) -> Bool {
        guard let padel = loadPadel(uuidString: uuidString) else { return false }
        return padel.isReady
    }
    func setGame(uuidString: String, saveImmediately: Bool = true) -> Game? {
        guard let padel = loadPadel(uuidString: uuidString), padel.isReady else { return nil }
        let game = createNewObject(objectType: .game) as! Game
        game.padelID = UUID(uuidString: uuidString)
        game.gameID = padel.gameIDNumber
        game.startAt = Date()
        game.isEnd = false
        padel.addToGames(game)
        padel.gameIDNumber += 1
        padel.gameCounts += 1
        if saveImmediately { saveContext() }
        return game
    }
    // 入力途中は永続化せず、終了済み試合のスコアだけをまとめて保存する。
    func saveResult(game: Game, sets: [[Int]], playTime: String?) -> Bool {
        guard game.managedObjectContext === managerObjectContext, !game.isDeleted, game.isEnd,
              (1...3).contains(sets.count),
              sets.allSatisfy({ $0.count == 2 && $0.allSatisfy { (0...99).contains($0) } && $0.contains { $0 > 0 } }) else { return false }
        let existing = game.score
        let score = existing ?? (createNewObject(objectType: .score) as! Score)
        let keys = ["score1A", "score1B", "score2A", "score2B", "score3A", "score3B", "totalA", "totalB", "playTime", "padelID"]
        let previous = score.dictionaryWithValues(forKeys: keys)
        let padded = sets + Array(repeating: [0, 0], count: 3 - sets.count)
        score.score1A = Int16(padded[0][0]); score.score1B = Int16(padded[0][1])
        score.score2A = Int16(padded[1][0]); score.score2B = Int16(padded[1][1])
        score.score3A = Int16(padded[2][0]); score.score3B = Int16(padded[2][1])
        let wins = MatchResultSummary.wins(sets)
        score.totalA = Int16(wins.a); score.totalB = Int16(wins.b)
        score.playTime = playTime
        score.padelID = game.padelID
        game.score = score
        do {
            try managerObjectContext.save()
            if let key = quickResultKey(game) { resultDefaults.removeObject(forKey: key) }
            return true
        }
        catch {
            if existing == nil { game.score = nil; managerObjectContext.delete(score) }
            else { score.setValuesForKeys(previous) }
            return false
        }
    }

    func recordScore(uuidString: String, game: Game, scoreData: ScoreData) {
        let score = createNewObject(objectType: .score) as! Score
        guard let padel = loadPadel(uuidString: uuidString) else { return }
        score.padelID = padel.padelID
        score.score1A = scoreData.A1Score
        score.score1B = scoreData.B1Score
        score.score2A = scoreData.A2Score
        score.score2B = scoreData.B2Score
        score.score3A = scoreData.A3Score
        score.score3B = scoreData.B3Score
        score.totalA = scoreData.totalA
        score.totalB = scoreData.totalB
        score.playTime = scoreData.time
        game.score = score
        saveContext()
    }
    func updateScore(uuidString: String, game: Game, scoreData: ScoreData) {
        guard let score = game.score else { return }
        score.score1A = scoreData.A1Score
        score.score1B = scoreData.B1Score
        score.score2A = scoreData.A2Score
        score.score2B = scoreData.B2Score
        score.score3A = scoreData.A3Score
        score.score3B = scoreData.B3Score
        score.totalA = scoreData.totalA
        score.totalB = scoreData.totalB
        game.score = score
        saveContext()
    }
    func changePairingTypeToObjectType(pairingType: PairingType) -> CoreDataObjectType {
        switch pairingType {
        case .pairingA:
            return CoreDataObjectType.pairingA
        case .pairingB:
            return CoreDataObjectType.pairingB
        }
    }

    // MARK: MasterPlayer
    func createMasterPlayerGroup(name: String) -> MasterPlayerGroup {
        let newGroup = createNewObject(objectType: .masterPlayerGroup) as! MasterPlayerGroup
        newGroup.id = UUID()
        newGroup.name = name
        newGroup.created = Date()
        newGroup.modified = Date()

        for i in 0..<21 {
            let masterPlayer = createNewObject(objectType: .masterPlayer) as! MasterPlayer
            masterPlayer.groupID = newGroup.id
            masterPlayer.name = String(localized: "プレイヤー\(i + 1)")
            masterPlayer.order = Int16(i)
            masterPlayer.gender = true
            newGroup.addToPlayer(masterPlayer)
        }
        saveContext()

        return newGroup
    }

    /// 初回に試合開始へ直接進んでも、設定画面と同じ初期名簿を利用できるようにする。
    func loadOrCreateMasterPlayerGroups() -> [MasterPlayerGroup] {
        let existing = loadMasterPlayerGroup()
        guard existing.isEmpty else { return existing }
        return [String(localized: "グループA"), String(localized: "グループB"), String(localized: "グループC")].map { createMasterPlayerGroup(name: $0) }
    }

    func loadMasterPlayerGroup() -> [MasterPlayerGroup] {
        let fetchRequest = createRequest(objectType: .masterPlayerGroup)
        let sortDescriptor = NSSortDescriptor(key: "modified", ascending: true)
        fetchRequest.sortDescriptors = [sortDescriptor]
        do {
            let masterPlayerGroup = try managerObjectContext.fetch(fetchRequest) as! [MasterPlayerGroup]
            return masterPlayerGroup
        } catch {
            fatalError("loadData error")
        }
    }

    func loadMasterPlayers(groupID: String) -> [MasterPlayer] {
        let fetchRequest = createRequest(objectType: .masterPlayer)
        let uuid = NSUUID(uuidString: groupID)
        let predicate = NSPredicate(format: "%K == %@", "groupID", uuid!)
        fetchRequest.predicate = predicate

        let sortDescriptor = NSSortDescriptor(key: "order", ascending: true)
        fetchRequest.sortDescriptors = [sortDescriptor]
        do {
            let masterPlayers = try managerObjectContext.fetch(fetchRequest) as! [MasterPlayer]

            return masterPlayers
        } catch {
            fatalError("loadData error")
        }
    }

    func updateMasterPlayerGroup(groupID: String, groupName: String, players: [MasterPlayer]) -> Bool {
        guard players.count > 3 else { return false }
        let fetchRequest = createRequest(objectType: .masterPlayerGroup)
        let uuid = NSUUID(uuidString: groupID)
        let predicate = NSPredicate(format: "%K == %@", "id", uuid!)
        fetchRequest.predicate = predicate

        do {
            let masterPlayerGroups = try managerObjectContext.fetch(fetchRequest) as! [MasterPlayerGroup]
            guard let group = masterPlayerGroups.first else { return false }
            group.name = groupName
            group.player = NSSet(array: players)
            saveContext()

            return true
        } catch {
            fatalError("loadData error")
        }
    }

    func createRequest(objectType: CoreDataObjectType) -> NSFetchRequest<NSFetchRequestResult> {
        NSFetchRequest<NSFetchRequestResult>(entityName: objectType.rawValue)
    }
    func createNewObject(objectType: CoreDataObjectType) -> NSManagedObject {
        return NSEntityDescription.insertNewObject(forEntityName: objectType.rawValue, into: managerObjectContext)
    }
    func saveContext() {
        if managerObjectContext.hasChanges {
            do {
                try managerObjectContext.save()
            } catch let error {
                print(error)
                abort()
            }
        }
    }
    // swiftlint:enable force_unwrapping
}


extension CoreDataManager {
    private func quickResultKey(_ game: Game) -> String? {
        guard let id = game.padelID, !game.objectID.isTemporaryID else { return nil }
        // 表示用gameIDは再利用され得るため、永続オブジェクトIDで別試合への誤適用を防ぐ。
        return "matchResult.quick.v1.\(id.uuidString.lowercased()).\(game.objectID.uriRepresentation().absoluteString)"
    }

    func quickResult(for game: Game) -> QuickMatchResult? {
        guard let key = quickResultKey(game), let data = resultDefaults.data(forKey: key),
              let result = try? JSONDecoder().decode(QuickMatchResult.self, from: data), result.isValid else { return nil }
        return result
    }

    func saveQuickResult(game: Game, result: QuickMatchResult) -> Bool {
        guard game.managedObjectContext === managerObjectContext, !game.isDeleted, game.isEnd,
              result.isValid, let key = quickResultKey(game), let data = try? JSONEncoder().encode(result) else { return false }
        resultDefaults.set(data, forKey: key)
        return true
    }

    func removeQuickResults(uuidString: String) {
        let prefix = "matchResult.quick.v1.\(uuidString.lowercased())."
        for key in resultDefaults.dictionaryRepresentation().keys where key.hasPrefix(prefix) || key.hasPrefix("matchTime.v1.\(uuidString.lowercased()).") {
            resultDefaults.removeObject(forKey: key)
        }
    }
}


extension CoreDataManager {
    private func elapsedTimeKey(_ game: Game) -> String? {
        quickResultKey(game)?.replacingOccurrences(of: "matchResult.quick.v1.", with: "matchTime.v1.")
    }

    func recordEndedTime(_ game: Game, endedAt: Date) {
        guard game.managedObjectContext === managerObjectContext, game.isEnd, !game.isDeleted,
              let start = game.startAt, let key = elapsedTimeKey(game), resultDefaults.object(forKey: key) == nil else { return }
        resultDefaults.set(Int(max(0, endedAt.timeIntervalSince(start)) / 60), forKey: key)
    }

    func recordedPlayTime(_ game: Game) -> String? {
        if let key = elapsedTimeKey(game), let value = resultDefaults.object(forKey: key) as? Int, value >= 0 { return String(value) }
        return quickResult(for: game)?.playTime ?? game.score?.playTime
    }
}
