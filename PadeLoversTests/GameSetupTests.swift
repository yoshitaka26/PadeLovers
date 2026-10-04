import XCTest
import CoreData
@testable import PadeLovers

final class GameSetupTests: XCTestCase {
    @MainActor
    private func storage() throws -> CoreDataManager {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "PadeLovers", withExtension: "momd"))
        let model = try XCTUnwrap(NSManagedObjectModel(contentsOf: url))
        let coordinator = NSPersistentStoreCoordinator(managedObjectModel: model)
        try coordinator.addPersistentStore(ofType: NSInMemoryStoreType, configurationName: nil, at: nil)
        let context = NSManagedObjectContext(concurrencyType: .mainQueueConcurrencyType)
        context.persistentStoreCoordinator = coordinator
        let storage = CoreDataManager()
        storage.managerObjectContext = context
        return storage
    }

    @MainActor
    func testQuickStartCreatesSelectedPeopleAndCourtsExactlyOnce() throws {
        let previous = UserDefaultsUtil.shared.padelID
        defer { UserDefaultsUtil.shared.padelID = previous }
        let storage = try storage()
        let model = GameSetupViewModel(storage: storage)
        model.playerCount = 12
        model.courtCount = 3
        model.recordScores = true
        let id = try XCTUnwrap(model.startNormalSession()).uuidString
        XCTAssertEqual(storage.loadPlayingPlayers(uuidString: id).count, 12)
        XCTAssertEqual(storage.loadCourtsIsOn(uuidString: id).count, 3)
        let games = storage.loadOnGames(uuidString: id)
        XCTAssertEqual(games.count, 3)
        XCTAssertEqual(Set(games.flatMap { [$0.driveA, $0.backA, $0.driveB, $0.backB] }).count, 12)
        XCTAssertEqual(storage.loadPadel(uuidString: id)?.showResult, true)
        XCTAssertNil(model.startNormalSession())
        XCTAssertEqual(storage.loadAllPadelNew().count, 1)
    }

    @MainActor
    func testRosterSelectionDoesNotModifyMasterData() throws {
        let previous = UserDefaultsUtil.shared.padelID
        defer { UserDefaultsUtil.shared.padelID = previous }
        let storage = try storage()
        let model = GameSetupViewModel(storage: storage)
        model.useRoster = true
        let original = storage.loadMasterPlayers(groupID: model.groupID).map { ($0.objectID, $0.name) }
        for index in model.participants.indices { model.participants[index].isSelected = (4..<8).contains(index) }
        model.adjustCourtCount()
        let expected = Set(model.selectedParticipants.map(\.name))
        let id = try XCTUnwrap(model.startNormalSession()).uuidString
        XCTAssertEqual(model.courtCount, 1)
        XCTAssertEqual(Set(storage.loadPlayingPlayers(uuidString: id).compactMap(\.name)), expected)
        for (id, name) in original {
            let player = try XCTUnwrap(storage.managerObjectContext.object(with: id) as? MasterPlayer)
            XCTAssertEqual(player.name, name)
        }
    }

    @MainActor
    func testInsufficientSelectionDoesNotCreateSession() throws {
        let storage = try storage()
        let model = GameSetupViewModel(storage: storage)
        model.useRoster = true
        for index in model.participants.indices { model.participants[index].isSelected = index < 3 }
        model.adjustCourtCount()
        XCTAssertFalse(model.canStart)
        XCTAssertNil(model.startNormalSession())
        XCTAssertNil(model.startMixSession())
        XCTAssertTrue(storage.loadAllPadelNew().isEmpty)
    }

    @MainActor
    func testMixStartsOnGameScreenWithoutWritingSession() throws {
        let storage = try storage()
        let model = GameSetupViewModel(storage: storage)
        model.playerCount = 8
        model.courtCount = 2
        model.choosePairs = false
        let mix = try XCTUnwrap(model.startMixSession())
        XCTAssertEqual(mix.tab, .game)
        XCTAssertEqual(mix.matchGame.count, 2)
        XCTAssertEqual(Set(mix.matchGame.flatMap { $0.players.map(\.id) }).count, 8)
        XCTAssertTrue(storage.loadAllPadelNew().isEmpty)
        XCTAssertNil(model.startMixSession())
    }

    @MainActor
    func testReducingPlayersClampsCourtCount() throws {
        let model = GameSetupViewModel(storage: try storage())
        model.playerCount = 12
        model.courtCount = 3
        model.playerCount = 4
        model.adjustCourtCount()
        XCTAssertEqual(model.courtCount, 1)
        XCTAssertTrue(model.canStart)
    }
    @MainActor
    func testBulkSelectionClampsCourtsAndDoesNotChangeRoster() throws {
        let storage = try storage()
        let model = GameSetupViewModel(storage: storage)
        model.useRoster = true
        let names = storage.loadMasterPlayers(groupID: model.groupID).map(\.name)
        model.selectAllParticipants(true)
        XCTAssertEqual(model.selectedCount, model.participants.count)
        model.courtCount = 3
        model.selectAllParticipants(false)
        XCTAssertEqual(model.selectedCount, 0)
        XCTAssertEqual(model.courtCount, 1)
        XCTAssertFalse(model.canStart)
        model.selectAllParticipants(true)
        XCTAssertTrue(model.canStart)
        XCTAssertEqual(storage.loadMasterPlayers(groupID: model.groupID).map(\.name), names)
    }

}
