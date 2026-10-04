import XCTest
import CoreData
@testable import PadeLovers

final class SportsPairingIntegrationTests: XCTestCase {
    func testHistoryRestorationPreservesAdjustedCountsAndSeparatesTeams() {
        let input = (0..<5).map { PairingParticipant(id: $0, playCount: 12) }
        let match = PairingResult(teamA: [0, 1], teamB: [2, 3])
        let restored = SportsPairingAdapter.restoringHistory(participants: input, completedMatches: [match, match])
        XCTAssertEqual(restored[0].playCount, 12)
        XCTAssertEqual(restored[0].partnerCounts, [1: 2])
        XCTAssertEqual(restored[0].opponentCounts, [2: 2, 3: 2])
        XCTAssertTrue(restored[4].partnerCounts.isEmpty)
    }

    func testFixedPairsAndUnavailablePartner() throws {
        let participants = (0..<8).map { PairingParticipant(id: $0, playCount: 0) }
        for _ in 0..<12 {
            let match = try SportsPairingAdapter.makeMatch(participants: participants, fixedPairs: [[0, 1], [2, 3]])
            for pair in [[0, 1], [2, 3]] where !Set(pair).isDisjoint(with: match.ids) {
                XCTAssertTrue(Set(pair).isSubset(of: Set(match.teamA)) || Set(pair).isSubset(of: Set(match.teamB)))
            }
        }
        // 相方0が不在でも、候補4人で試合を成立させる。他の完全なペアは維持する。
        let available = Array(participants[1...4])
        let match = try SportsPairingAdapter.makeMatch(participants: available, fixedPairs: [[0, 1], [2, 3]])
        XCTAssertEqual(Set(match.ids), Set([1, 2, 3, 4]))
        XCTAssertTrue(Set([2, 3]).isSubset(of: Set(match.teamA)) || Set([2, 3]).isSubset(of: Set(match.teamB)))
        // 2人とも候補へ戻ると固定が再び適用される。
        let restored = try SportsPairingAdapter.makeMatch(participants: Array(participants.prefix(4)), fixedPairs: [[0, 1]])
        XCTAssertTrue(Set([0, 1]).isSubset(of: Set(restored.teamA)) || Set([0, 1]).isSubset(of: Set(restored.teamB)))
        XCTAssertThrowsError(try SportsPairingAdapter.makeMatch(participants: Array(participants.prefix(3))))
    }

    func testRepeatedRoundsRemainFairAndAvoidImmediatePartnerRepeat() throws {
        var participants = (0..<8).map { PairingParticipant(id: $0, playCount: 0) }
        var history: [PairingResult<Int>] = []
        for _ in 0..<20 {
            let restored = SportsPairingAdapter.restoringHistory(participants: participants, completedMatches: history)
            let match = try SportsPairingAdapter.makeMatch(participants: restored)
            XCTAssertEqual(Set(match.ids).count, 4)
            for index in participants.indices where match.ids.contains(participants[index].id) { participants[index].playCount += 1 }
            history.append(match)
            let counts = participants.map(\.playCount)
            XCTAssertLessThanOrEqual(counts.max()! - counts.min()!, 1)
        }
        let four = (0..<4).map { PairingParticipant(id: $0, playCount: 1) }
        let previous = PairingResult(teamA: [0, 1], teamB: [2, 3])
        let next = try SportsPairingAdapter.makeMatch(participants: SportsPairingAdapter.restoringHistory(participants: four, completedMatches: [previous]))
        XCTAssertNotEqual(Set(next.teamA), Set(previous.teamA))
        XCTAssertNotEqual(Set(next.teamA), Set(previous.teamB))
    }

    func testNumberedTableIncludesAllCardsThroughSixteenPlayers() throws {
        for count in Array(4...9) + [12, 16] {
            let table = try XCTUnwrap(RandomNumberTableManager.shared.generateTable(playerNumber: count))
            let expected = count * (count - 1) * (count - 2) * (count - 3) / 8
            XCTAssertEqual(table.count, expected)
            var keys = Set<String>()
            var appearances: [Int: Int] = [:]
            for match in table {
                let a = [match.pair1.player1, match.pair1.player2].sorted()
                let b = [match.pair2.player1, match.pair2.player2].sorted()
                XCTAssertEqual(Set(a + b).count, 4)
                XCTAssertTrue(match.contains(number: match.pair2.player2))
                keys.insert([a.map(String.init).joined(separator: ","), b.map(String.init).joined(separator: ",")].sorted().joined(separator: "|"))
                for id in a + b { appearances[id, default: 0] += 1 }
            }
            XCTAssertEqual(keys.count, expected)
            XCTAssertEqual(Set(appearances.values).count, 1)
        }
    }

    func testNumberedTableRejectsUnsupportedCounts() {
        XCTAssertNil(RandomNumberTableManager.shared.generateTable(playerNumber: 3))
        XCTAssertNil(RandomNumberTableManager.shared.generateTable(playerNumber: 17))
    }

    @MainActor
    func testNumberedTableNavigationBounds() {
        let model = RandomNumberTableViewModel()
        model.move(to: 1)
        XCTAssertEqual(model.onMatchNumber.value, 0)
        model.numberTables.accept(RandomNumberTableManager.shared.generateTable(playerNumber: 4)!)
        model.move(to: 2)
        XCTAssertEqual(model.onMatchNumber.value, 2)
        model.move(to: 3)
        XCTAssertEqual(model.onMatchNumber.value, 2)
        model.move(to: -1)
        XCTAssertEqual(model.onMatchNumber.value, 2)
        model.isGenerating.accept(true)
        model.move(to: 0)
        XCTAssertEqual(model.onMatchNumber.value, 2)
    }

    @MainActor
    func testMixReplacementCompletionAndCancellation() throws {
        let players = (0..<5).map { MixGamePlayer(id: $0, name: "選手\($0)", isMale: true) }
        let court = MixGameCourt(name: "A")
        players.prefix(4).forEach { $0.startGame() }
        let match = court.setGame(players: Array(players.prefix(4)))
        match.replacePlayer(from: players[0], to: players[4])
        court.finishGame(totalPlayers: players.map(\.id))
        match.finishGame(totalPlayers: players.map(\.id))
        XCTAssertEqual(players[0].playedCount, 0)
        XCTAssertEqual(players[4].playedCount, 1)
        XCTAssertEqual(players[4].encounterCounts, [1: 1, 2: 1, 3: 1])
        XCTAssertTrue(players.allSatisfy { !$0.isOnGame })
        players.prefix(4).forEach { $0.startGame() }
        _ = court.setGame(players: Array(players.prefix(4)))
        court.resetGame()
        XCTAssertNil(court.game)
        XCTAssertEqual(players[1].playedCount, 1)
        XCTAssertTrue(players.allSatisfy { !$0.isOnGame })
    }

    @MainActor
    func testMixViewModelUsesEngineAndRemovesCancelledMatch() {
        let players = (0..<9).map { MixGamePlayer(id: $0, name: "選手\($0)", isMale: true) }
        players[8].isPlaying = false
        let courts = [MixGameCourt(name: "A"), MixGameCourt(name: "B")]
        let viewModel = MixGameViewModel(players: players, courts: courts)
        viewModel.setGame(court: courts[0])
        viewModel.setGame(court: courts[1])
        XCTAssertEqual(Set(viewModel.matchGame.flatMap { $0.players.map(\.id) }).count, 8)
        XCTAssertFalse(players[8].isOnGame)
        viewModel.setGame(court: courts[0])
        XCTAssertEqual(viewModel.matchGame.count, 2)
        viewModel.resetGame(court: courts[0])
        XCTAssertEqual(viewModel.matchGame.count, 1)
        XCTAssertEqual(players.filter(\.isOnGame).count, 4)
        XCTAssertTrue(players.allSatisfy { $0.playedCount == 0 && $0.encounterCounts.isEmpty })
        viewModel.setGame(court: courts[0])
        XCTAssertEqual(viewModel.matchGame.count, 2)
    }

    @MainActor
    func testNormalModeEndCancelRegenerateAndReopenWithoutMigration() throws {
        // 実利用のストアとUserDefaultsの選択を汚さない独立したSQLiteで検証する。
        let originalID = UserDefaultsUtil.shared.padelID
        defer { UserDefaultsUtil.shared.padelID = originalID }
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appendingPathComponent("legacy.sqlite")
        let modelURL = try XCTUnwrap(Bundle.main.url(forResource: "PadeLovers", withExtension: "momd"))
        let model = try XCTUnwrap(NSManagedObjectModel(contentsOf: modelURL))
        let suite = "FixedPairSQLite.\(UUID().uuidString)"
        let extraDefaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { extraDefaults.removePersistentDomain(forName: suite) }
        func open() throws -> CoreDataManager {
            let manager = CoreDataManager()
            manager.fixedPairDefaults = extraDefaults
            manager.resultDefaults = extraDefaults
            let coordinator = NSPersistentStoreCoordinator(managedObjectModel: model)
            try coordinator.addPersistentStore(ofType: NSSQLiteStoreType, configurationName: nil, at: storeURL,
                options: [NSMigratePersistentStoresAutomaticallyOption: false, NSInferMappingModelAutomaticallyOption: false])
            let context = NSManagedObjectContext(concurrencyType: .mainQueueConcurrencyType)
            context.persistentStoreCoordinator = coordinator
            manager.managerObjectContext = context
            return manager
        }
        var opened: [CoreDataManager] = []
        defer {
            // SQLite を開いたまま一時ファイルを削除しない。
            for manager in opened {
                manager.managerObjectContext.reset()
                if let coordinator = manager.managerObjectContext.persistentStoreCoordinator {
                    for store in coordinator.persistentStores { try? coordinator.remove(store) }
                }
            }
        }
        let storage = try open()
        opened.append(storage)
        let initialGroups = storage.loadOrCreateMasterPlayerGroups()
        XCTAssertEqual(initialGroups.count, 3)
        initialGroups[0].name = "変更済みグループ"
        initialGroups[0].save()
        let reloadedGroups = storage.loadOrCreateMasterPlayerGroups()
        XCTAssertEqual(Set(reloadedGroups.compactMap(\.id)), Set(initialGroups.compactMap(\.id)))
        XCTAssertTrue(reloadedGroups.contains { $0.name == "変更済みグループ" })
        let id = storage.initPadel(players: [], courts: ["A", "B"])
        UserDefaultsUtil.shared.padelID = id
        let padel = try XCTUnwrap(storage.loadPadel(uuidString: id))
        padel.isReady = true
        let players = storage.loadAllPlayers(uuidString: id)
        for (index, player) in players.enumerated() { player.isPlaying = index < 8 }
        padel.pairingA?.isOn = true
        padel.pairingA?.addToPairing(players[0])
        padel.pairingA?.addToPairing(players[1])
        padel.save()
        XCTAssertEqual(storage.loadFixedPairs(uuidString: id), [[players[0].playerID, players[1].playerID]])
        XCTAssertNil(extraDefaults.data(forKey: "fixedPairs.extra.v1.\(id.lowercased())"))
        let organizer = GameOrganizeManager(coreDataManager: storage)
        XCTAssertTrue(organizer.organaizeMatch(courtID: 0))
        XCTAssertTrue(organizer.organaizeMatch(courtID: 1))
        let active = storage.loadOnGames(uuidString: id)
        for match in active where [match.driveA, match.backA, match.driveB, match.backB].contains(players[0].playerID) {
            let pair = Set([players[0].playerID, players[1].playerID])
            XCTAssertTrue(pair == Set([match.driveA, match.backA]) || pair == Set([match.driveB, match.backB]))
        }
        XCTAssertEqual(Set(active.flatMap { [$0.driveA, $0.backA, $0.driveB, $0.backB] }).count, 8)
        XCTAssertFalse(organizer.organaizeMatch())
        XCTAssertEqual(padel.games?.count, 2)
        XCTAssertTrue(organizer.reOrganizeGame(courtID: 0))
        XCTAssertEqual(padel.games?.count, 2)
        let before = try XCTUnwrap(storage.loadOnGames(uuidString: id).first { $0.court?.courtID == 0 })
        let beforeIDs = [before.driveA, before.backA, before.driveB, before.backB]
        let selectedPlayers = before.players?.allObjects as? [Player] ?? []
        selectedPlayers.forEach { $0.isPlaying = false }
        XCTAssertFalse(organizer.reOrganizeGame(courtID: 0))
        XCTAssertEqual([before.driveA, before.backA, before.driveB, before.backB], beforeIDs)
        selectedPlayers.forEach { $0.isPlaying = true }
        organizer.gameEnd(courtID: 0)
        organizer.gameEnd(courtID: 0)
        XCTAssertEqual(players.reduce(0) { $0 + Int($1.counts) }, 4)
        XCTAssertEqual(padel.gameCounts, 2)
        organizer.gameDelete(courtID: 1)
        XCTAssertEqual(padel.gameCounts, 1)
        XCTAssertEqual(players.reduce(0) { $0 + Int($1.counts) }, 4)
        let finished = try XCTUnwrap(storage.loadGamesForResult(uuidString: id).first)
        XCTAssertEqual(finished.players?.count ?? 0, 0)
        let snapshot = [finished.driveA, finished.backA, finished.driveB, finished.backB]
        // 旧形式のScoreと補正回数を持つ保存データを、移行無効のまま再読込する。
        let oldScore = storage.createNewObject(objectType: .score) as! Score
        oldScore.padelID = padel.padelID
        oldScore.score1A = 6; oldScore.score1B = 4
        oldScore.totalA = 1; oldScore.playTime = "∞"
        finished.score = oldScore
        players[0].name = "既存の長い選手名・保存互換性の確認"
        players[0].counts += 7
        padel.pairingB?.isOn = true
        padel.pairingB?.addToPairing(players[2])
        padel.pairingB?.addToPairing(players[3])
        try storage.managerObjectContext.save()
        let oldCounts = players.map(\.counts)
        let oldNames = players.map(\.name)
        let oldPairs = storage.loadFixedPairs(uuidString: id)
        let reopened = try open()
        opened.append(reopened)
        let restored = try XCTUnwrap(reopened.loadGamesForResult(uuidString: id).first)
        XCTAssertEqual([restored.driveA, restored.backA, restored.driveB, restored.backB], snapshot)
        XCTAssertEqual(reopened.loadAllPlayers(uuidString: id).map(\.counts), oldCounts)
        XCTAssertEqual(reopened.loadAllPlayers(uuidString: id).map(\.name), oldNames)
        XCTAssertEqual(reopened.loadFixedPairs(uuidString: id), oldPairs)
        XCTAssertEqual(restored.score?.playTime, "∞")
        XCTAssertEqual(MatchResultSummary.sets(restored.score), [[6, 4]])
        XCTAssertEqual(MatchResultSummary.outcome(restored, storage: reopened), 1)
        XCTAssertFalse(reopened.managerObjectContext.hasChanges)
        XCTAssertNil(extraDefaults.data(forKey: "fixedPairs.extra.v1.\(id.lowercased())"))
        let resumedOrganizer = GameOrganizeManager(coreDataManager: reopened)
        XCTAssertTrue(resumedOrganizer.organaizeMatch(courtID: 0))
        let resumedGame = try XCTUnwrap(reopened.loadOnGames(uuidString: id).first)
        let outgoing = try XCTUnwrap((resumedGame.players?.allObjects as? [Player])?.first)
        let incoming = try XCTUnwrap(reopened.loadPlayersForNewGame(uuidString: id).first)
        let oldCount = outgoing.counts
        let incomingCount = incoming.counts
        XCTAssertNotNil(resumedOrganizer.replacePlayersFromWaiting(player1: outgoing, _player2: incoming))
        resumedOrganizer.gameEnd(courtID: 0)
        XCTAssertEqual(outgoing.counts, oldCount)
        XCTAssertEqual(incoming.counts, incomingCount + 1)
        XCTAssertFalse([resumedGame.driveA, resumedGame.backA, resumedGame.driveB, resumedGame.backB].contains(outgoing.playerID))
        XCTAssertTrue([resumedGame.driveA, resumedGame.backA, resumedGame.driveB, resumedGame.backB].contains(incoming.playerID))
        let extended: [[Int16]] = [[0, 1], [2, 3], [4, 5], [6, 7]]
        XCTAssertTrue(reopened.saveFixedPairs(extended, uuidString: id))
        let reopenedAgain = try open()
        opened.append(reopenedAgain)
        XCTAssertEqual(reopenedAgain.loadFixedPairs(uuidString: id), extended)
        XCTAssertEqual(reopenedAgain.loadGamesForResult(uuidString: id).count, 2)

    }
}
