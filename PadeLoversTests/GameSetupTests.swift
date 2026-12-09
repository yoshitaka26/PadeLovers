import XCTest
import CoreData
import UIKit
import PDFKit
import FirebaseCore
@testable import PadeLovers

final class GameSetupTests: XCTestCase {
    @MainActor
    func testRosterEditsPreserveSlotsAndLegacyData() throws {
        let storage = try storage()
        let model = CommonDataViewModel(storage: storage)
        let group = try XCTUnwrap(model.selectedGroup)
        let member = try XCTUnwrap(model.members.first)
        let originalID = member.objectID
        member.gender = false
        try member.managedObjectContext?.save()
        XCTAssertTrue(model.renamePlayer(member, text: "  新しい名前  "))
        XCTAssertEqual(member.name, "新しい名前")
        XCTAssertFalse(member.gender)
        XCTAssertFalse(model.renamePlayer(member, text: "  "))
        XCTAssertFalse(model.renamePlayer(member, text: String(repeating: "あ", count: 31)))
        XCTAssertEqual(member.name, "新しい名前")
        XCTAssertTrue(model.renameGroup("週末の名簿"))
        XCTAssertTrue(model.removePlayer(member))
        XCTAssertEqual(model.members.count, 20)
        XCTAssertEqual(model.players.count, 21)
        XCTAssertEqual(model.emptySlot?.objectID, originalID)
        XCTAssertTrue(model.renamePlayer(try XCTUnwrap(model.emptySlot), text: "追加した選手"))
        model.select(model.groups[1])
        XCTAssertFalse(model.renamePlayer(member, text: "別の名簿から更新"))
        model.select(group)
        XCTAssertEqual(model.members.count, 21)
        XCTAssertEqual(member.objectID, originalID)
        XCTAssertFalse(member.gender)
        member.managedObjectContext?.refresh(member, mergeChanges: false)
        XCTAssertEqual(member.name, "追加した選手")
        XCTAssertEqual(group.name, "週末の名簿")
    }

    @MainActor
    func testRecordingOffHidesResultsAndOnRestoresSavedScores() throws {
        let previous = UserDefaultsUtil.shared.padelID
        defer { UserDefaultsUtil.shared.padelID = previous }
        let storage = try storage()
        let id = try XCTUnwrap(GameSetupViewModel(storage: storage).startNormalSession()).uuidString
        let session = try XCTUnwrap(storage.loadPadel(uuidString: id))
        let game = try XCTUnwrap(storage.loadOnGames(uuidString: id).first)
        GameOrganizeManager(coreDataManager: storage).gameEnd(courtID: Int(try XCTUnwrap(game.court).courtID))
        XCTAssertTrue(storage.saveQuickResult(game: game, result: QuickMatchResult(kind: .games, a: 6, b: 4, playTime: nil)))
        let results = MatchResultsViewController(sessionID: id, storage: storage)
        results.loadViewIfNeeded()
        let table = try XCTUnwrap(results.view.subviews.first { $0 is UITableView } as? UITableView)
        let header = try XCTUnwrap(table.tableHeaderView as? UIStackView)
        let mode = try XCTUnwrap(header.arrangedSubviews.first as? UISegmentedControl)
        let actions = try XCTUnwrap(header.arrangedSubviews.last as? UIStackView)
        session.showResult = false
        results.viewWillAppear(false)
        XCTAssertTrue(mode.isHidden)
        XCTAssertTrue(actions.isHidden)
        XCTAssertEqual(mode.selectedSegmentIndex, 1)
        let offCell = results.tableView(table, cellForRowAt: IndexPath(row: 0, section: 0))
        XCTAssertFalse(offCell.accessibilityLabel?.contains("勝") ?? true)
        XCTAssertFalse(offCell.accessibilityLabel?.contains("未入力") ?? true)
        XCTAssertEqual(offCell.accessibilityHint, "試合回数を変更")
        session.showResult = true
        results.viewWillAppear(false)
        XCTAssertFalse(mode.isHidden)
        XCTAssertFalse(actions.isHidden)
        mode.selectedSegmentIndex = 0
        let onCell = results.tableView(table, cellForRowAt: IndexPath(row: 0, section: 0))
        XCTAssertTrue(onCell.accessibilityLabel?.contains("ゲーム数") == true)
        XCTAssertEqual(storage.quickResult(for: game)?.a, 6)
    }

    @MainActor
    func testFinalResultsPDFPaginatesAndPreservesTiedRanks() throws {
        let previous = UserDefaultsUtil.shared.padelID
        defer { UserDefaultsUtil.shared.padelID = previous }
        let storage = try storage()
        let id = try XCTUnwrap(GameSetupViewModel(storage: storage).startNormalSession()).uuidString
        let game = try XCTUnwrap(storage.loadOnGames(uuidString: id).first)
        GameOrganizeManager(coreDataManager: storage).gameEnd(courtID: Int(try XCTUnwrap(game.court).courtID))
        XCTAssertTrue(storage.saveQuickResult(game: game, result: QuickMatchResult(kind: .games, a: 6, b: 4, playTime: "20")))
        let players = storage.loadAllPlayers(uuidString: id)
        let named = try XCTUnwrap(players.first)
        named.name = "長い選手名を折り返して表示するテスト・山田たろう"
        let games = storage.loadGamesForResult(uuidString: id)
        let report = FinalResultsReport(players: players, games: games, ongoing: 1, storage: storage)
        XCTAssertEqual(report.rows.filter { $0.rank == 1 }.count, 2)
        XCTAssertEqual(report.completed, 1)
        XCTAssertEqual(report.missing, 0)
        let data = report.pdfData()
        let pdfURL = FileManager.default.temporaryDirectory.appendingPathComponent("final-results.pdf")
        try data.write(to: pdfURL)
        print("FINAL_PDF_FILE \(pdfURL.path)")
        let pdf = try XCTUnwrap(PDFDocument(data: data))
        XCTAssertGreaterThan(pdf.pageCount, 1)
        XCTAssertTrue(pdf.string?.contains("山田たろう") == true)
        XCTAssertTrue(pdf.string?.contains("進行中 1試合") == true)
        for index in 0..<pdf.pageCount {
            let page = try XCTUnwrap(pdf.page(at: index))
            XCTAssertTrue(page.string?.contains("順位 / 選手") == true)
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("final-results-page-\(index).png")
            try XCTUnwrap(page.thumbnail(of: CGSize(width: 1190, height: 1684), for: .mediaBox).pngData()).write(to: url)
            print("FINAL_PDF_IMAGE \(url.path)")
        }
        XCTAssertEqual(storage.quickResult(for: game)?.a, 6)
    }

    @MainActor
    func testAppearanceAdjustmentsPersistAndDoNotChangeResults() throws {
        let previous = UserDefaultsUtil.shared.padelID
        defer { UserDefaultsUtil.shared.padelID = previous }
        let storage = try storage()
        let suite = "AppearanceAdjustments.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        storage.resultDefaults = defaults
        let id = try XCTUnwrap(GameSetupViewModel(storage: storage).startNormalSession()).uuidString
        let game = try XCTUnwrap(storage.loadOnGames(uuidString: id).first)
        GameOrganizeManager(coreDataManager: storage).gameEnd(courtID: Int(try XCTUnwrap(game.court).courtID))
        let player = try XCTUnwrap(storage.loadAllPlayers(uuidString: id).first { $0.playerID == game.driveA })
        XCTAssertTrue(storage.saveQuickResult(game: game, result: QuickMatchResult(kind: .games, a: 4, b: 2, playTime: "12")))
        let oldCount = player.counts
        let date = Date(timeIntervalSince1970: 1000)
        XCTAssertTrue(storage.adjustAppearances(for: player, expectedCount: oldCount, count: 5, note: "途中参加", date: date))
        XCTAssertEqual(player.counts, 5)
        let reopened = CoreDataManager()
        reopened.managerObjectContext = storage.managerObjectContext
        reopened.resultDefaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        XCTAssertEqual(reopened.appearanceAdjustments(for: player), [AppearanceAdjustment(date: date, before: oldCount, after: 5, note: "途中参加")])
        XCTAssertFalse(storage.adjustAppearances(for: player, expectedCount: oldCount, count: 3, note: "古い画面"))
        XCTAssertFalse(storage.adjustAppearances(for: player, expectedCount: 5, count: -1, note: ""))
        XCTAssertTrue(storage.adjustAppearances(for: player, expectedCount: 5, count: 5, note: "変更なし"))
        XCTAssertEqual(storage.appearanceAdjustments(for: player)?.count, 1)
        XCTAssertTrue(storage.adjustAppearances(for: player, expectedCount: 5, count: 0, note: "修正"))
        XCTAssertEqual(storage.appearanceAdjustments(for: player)?.last?.before, 5)
        XCTAssertEqual(storage.appearanceAdjustments(for: player)?.last?.after, 0)
        XCTAssertEqual(storage.loadGamesForResult(uuidString: id).count, 1)
        XCTAssertEqual(storage.quickResult(for: game)?.a, 4)
        // 履歴破損時は回数も履歴も上書きしない。
        let key = "appearanceAdjustment.v1.\(id.lowercased()).\(player.playerID)"
        defaults.set(Data("invalid".utf8), forKey: key)
        XCTAssertFalse(storage.adjustAppearances(for: player, expectedCount: 0, count: 2, note: ""))
        XCTAssertEqual(player.counts, 0)
        XCTAssertTrue(storage.deletePadel(uuidString: id))
        XCTAssertNil(defaults.object(forKey: key))
    }

    /// つまずきA: 待機が今終わった4人だけで、ほかのコートが試合中のときだけ「待つ」を案内する。
    func testNextMatchAdviceOnlyWhenJustFinishedPlayersAreWaiting() {
        // 8人・2面でコート1だけ終了: 待機4人、コート2は試合中
        XCTAssertTrue(NextMatchAdvice.onlyFinishedPlayersWaiting(waitingCount: 4, playingCourtCount: 1))
        // 12人・3面で1面だけ終了
        XCTAssertTrue(NextMatchAdvice.onlyFinishedPlayersWaiting(waitingCount: 4, playingCourtCount: 2))
        // 9人・2面: 待っていた1人と混ざれるので案内しない
        XCTAssertFalse(NextMatchAdvice.onlyFinishedPlayersWaiting(waitingCount: 5, playingCourtCount: 1))
        // 2面とも空いた: 全員から選べるので案内しない
        XCTAssertFalse(NextMatchAdvice.onlyFinishedPlayersWaiting(waitingCount: 8, playingCourtCount: 0))
        // 4人・1面: ほかに誰もいないので待っても変わらない
        XCTAssertFalse(NextMatchAdvice.onlyFinishedPlayersWaiting(waitingCount: 4, playingCourtCount: 0))
    }

    func testMatchFinishedParametersUseOnlyCategoricalAndCountValues() {
        let parameters = NextMatchAdvice.matchFinishedParameters(nextAction: .wait, onlyFinishedPlayersWaiting: true, courtCount: 2)
        XCTAssertEqual(NextMatchAdvice.eventName, "match_finished")
        XCTAssertEqual(Set(parameters.keys), ["next_action", "only_finished_waiting", "court_count"])
        XCTAssertEqual(parameters["next_action"] as? String, "wait")
        XCTAssertEqual(parameters["only_finished_waiting"] as? String, "true")
        XCTAssertEqual(parameters["court_count"] as? Int, 2)
        XCTAssertEqual(NextMatchAdvice.matchFinishedParameters(nextAction: .later, onlyFinishedPlayersWaiting: false, courtCount: 1)["only_finished_waiting"] as? String, "false")
    }

    @MainActor
    func testResultSettingFitsLargeTextOnSmallScreen() throws {
        let cell = try XCTUnwrap(GameViewGameResultTableViewCell.nib().instantiate(withOwner: nil).first as? GameViewGameResultTableViewCell)
        cell.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge
        let label = try XCTUnwrap(cell.contentView.subviews.compactMap { $0 as? UILabel }.first)
        // ウィンドウ外では環境の標準サイズへ戻るため、制約の検証には大きい文字を直接適用する。
        label.adjustsFontForContentSizeCategory = false
        label.font = .systemFont(ofSize: 53)
        let size = cell.contentView.systemLayoutSizeFitting(CGSize(width: 320, height: 0), withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel)
        cell.frame = CGRect(x: 0, y: 0, width: 320, height: size.height)
        cell.setNeedsLayout()
        cell.layoutIfNeeded()
        let toggle = try XCTUnwrap(cell.contentView.subviews.compactMap { $0 as? UISwitch }.first)
        XCTAssertGreaterThan(size.height, 80)
        XCTAssertGreaterThanOrEqual(label.frame.minY, 0)
        XCTAssertLessThanOrEqual(label.frame.maxY, cell.contentView.bounds.height + 1)
        XCTAssertLessThanOrEqual(toggle.frame.maxX, cell.contentView.bounds.width)
        XCTAssertLessThanOrEqual(toggle.frame.maxY, cell.contentView.bounds.height + 1)
    }

    @MainActor
    func testEndTimeSurvivesSkippedResultsAndLaterRecording() throws {
        let previous = UserDefaultsUtil.shared.padelID
        defer { UserDefaultsUtil.shared.padelID = previous }
        let storage = try storage()
        let suite = "EndTimes.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        storage.resultDefaults = defaults
        let id = try XCTUnwrap(GameSetupViewModel(storage: storage).startNormalSession()).uuidString
        let game = try XCTUnwrap(storage.loadOnGames(uuidString: id).first)
        let court = Int(try XCTUnwrap(game.court).courtID)
        let start = try XCTUnwrap(game.startAt)
        let manager = GameOrganizeManager(coreDataManager: storage)
        manager.gameEnd(courtID: court, endedAt: start.addingTimeInterval(1259))
        XCTAssertNil(game.score)
        XCTAssertNil(storage.quickResult(for: game))
        XCTAssertNil(MatchResultSummary.outcome(game, storage: storage))
        XCTAssertEqual(storage.recordedPlayTime(game), "20")
        let counts = storage.loadAllPlayers(uuidString: id).map(\.counts)
        manager.gameEnd(courtID: court, endedAt: start.addingTimeInterval(7200))
        storage.recordEndedTime(game, endedAt: start.addingTimeInterval(7200))
        XCTAssertEqual(storage.recordedPlayTime(game), "20")
        XCTAssertEqual(storage.loadAllPlayers(uuidString: id).map(\.counts), counts)
        let reader = CoreDataManager()
        reader.managerObjectContext = storage.managerObjectContext
        reader.resultDefaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        XCTAssertEqual(reader.recordedPlayTime(game), "20")
        XCTAssertTrue(reader.saveResult(game: game, sets: [[6, 3]], playTime: reader.recordedPlayTime(game)))
        XCTAssertEqual(game.score?.playTime, "20")
        XCTAssertTrue(storage.deletePadel(uuidString: id))
        XCTAssertFalse(defaults.dictionaryRepresentation().keys.contains { $0.hasPrefix("matchTime.v1.") })
    }

    @MainActor
    func testQuickResultsPersistAndDetailedSaveReplacesTheirOutcome() throws {
        let previous = UserDefaultsUtil.shared.padelID
        defer { UserDefaultsUtil.shared.padelID = previous }
        let storage = try storage()
        let suite = "QuickResults.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        storage.resultDefaults = defaults
        let id = try XCTUnwrap(GameSetupViewModel(storage: storage).startNormalSession()).uuidString
        let game = try XCTUnwrap(storage.loadOnGames(uuidString: id).first)
        let win = QuickMatchResult(kind: .outcome, a: 1, b: 0, playTime: "25")
        XCTAssertFalse(storage.saveQuickResult(game: game, result: win))
        GameOrganizeManager(coreDataManager: storage).gameEnd(courtID: Int(try XCTUnwrap(game.court).courtID), endedAt: try XCTUnwrap(game.startAt).addingTimeInterval(25 * 60))
        let counts = storage.loadAllPlayers(uuidString: id).map(\.counts)
        XCTAssertTrue(storage.saveQuickResult(game: game, result: win))
        XCTAssertNil(game.score)
        XCTAssertEqual(MatchResultSummary.outcome(game, storage: storage), 1)
        let reader = CoreDataManager()
        reader.managerObjectContext = storage.managerObjectContext
        reader.resultDefaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        XCTAssertEqual(reader.quickResult(for: game), win)
        XCTAssertEqual(MatchResultSummary.playTimeSummary([game], storage: reader), "合計プレイ時間：25分")
        XCTAssertFalse(storage.saveQuickResult(game: game, result: QuickMatchResult(kind: .games, a: 100, b: 0, playTime: nil)))
        XCTAssertEqual(storage.quickResult(for: game), win)
        XCTAssertFalse(storage.saveResult(game: game, sets: [[0, 0]], playTime: "25"))
        XCTAssertEqual(storage.quickResult(for: game), win)
        XCTAssertTrue(storage.saveResult(game: game, sets: [[2, 6]], playTime: "25"))
        XCTAssertNil(storage.quickResult(for: game))
        XCTAssertEqual(MatchResultSummary.outcome(game, storage: storage), -1)
        XCTAssertTrue(storage.saveQuickResult(game: game, result: QuickMatchResult(kind: .games, a: 4, b: 4, playTime: "25")))
        XCTAssertEqual(MatchResultSummary.outcome(game, storage: storage), 0)
        XCTAssertEqual(storage.loadAllPlayers(uuidString: id).map(\.counts), counts)
        XCTAssertTrue(storage.deletePadel(uuidString: id))
        XCTAssertFalse(defaults.dictionaryRepresentation().keys.contains { $0.hasPrefix("matchResult.quick.v1.") })
    }

    @MainActor
    func testRankingCombinesQuickAndDetailedResultsWithTiesAndMissing() throws {
        let previous = UserDefaultsUtil.shared.padelID
        defer { UserDefaultsUtil.shared.padelID = previous }
        let storage = try storage()
        let suite = "Rankings.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        storage.resultDefaults = defaults
        let id = try XCTUnwrap(GameSetupViewModel(storage: storage).startNormalSession()).uuidString
        let players = storage.loadAllPlayers(uuidString: id)
        func match(_ ids: [Int16]) throws -> Game {
            let game = NSEntityDescription.insertNewObject(forEntityName: "Game", into: storage.managerObjectContext) as! Game
            game.padelID = UUID(uuidString: id)
            game.isEnd = true
            game.driveA = ids[0]; game.backA = ids[1]; game.driveB = ids[2]; game.backB = ids[3]
            try storage.managerObjectContext.save()
            return game
        }
        let quick = try match([0, 1, 2, 3])
        let detailed = try match([0, 2, 1, 3])
        let draw = try match([0, 3, 1, 2])
        let missing = try match([0, 1, 4, 5])
        XCTAssertTrue(storage.saveQuickResult(game: quick, result: QuickMatchResult(kind: .outcome, a: 1, b: 0, playTime: nil)))
        XCTAssertTrue(storage.saveResult(game: detailed, sets: [[6, 4]], playTime: nil))
        XCTAssertTrue(storage.saveQuickResult(game: draw, result: QuickMatchResult(kind: .games, a: 3, b: 3, playTime: nil)))
        let rows = MatchResultSummary.standings(players: players, games: [quick, detailed, draw, missing], storage: storage)
        let first = try XCTUnwrap(rows.first { $0.player.playerID == 0 })
        XCTAssertEqual(first.rank, 1)
        XCTAssertEqual(first.wins, 2)
        XCTAssertEqual(first.draws, 1)
        XCTAssertEqual(first.missing, 1)
        XCTAssertEqual(rows.first { $0.player.playerID == 1 }?.rank, 2)
        XCTAssertEqual(rows.first { $0.player.playerID == 2 }?.rank, 2)
        XCTAssertEqual(rows.first { $0.player.playerID == 3 }?.rank, 4)
        XCTAssertNil(rows.first { $0.player.playerID == 4 }?.rank)
        XCTAssertEqual(rows.first { $0.player.playerID == 3 }?.losses, 2)
        XCTAssertFalse(QuickMatchResult(kind: .outcome, a: 1, b: 1, playTime: nil).isValid)
        XCTAssertEqual(MatchResultSummary.unrecordedGames([quick, detailed, draw, missing], storage: storage), [missing])
        let text = MatchResultSummary.shareText(players: players, games: [quick, detailed, draw, missing], storage: storage)
        XCTAssertTrue(text.contains("終了 4試合・結果未入力 1試合"))
        XCTAssertTrue(text.contains("2勝 0敗 1分・4試合"))
        XCTAssertTrue(text.contains("同数は同順位"))
        XCTAssertTrue(text.contains("順位なし"))
        XCTAssertTrue(storage.saveQuickResult(game: missing, result: QuickMatchResult(kind: .outcome, a: 0, b: 0, playTime: nil)))
        XCTAssertTrue(MatchResultSummary.unrecordedGames([quick, detailed, draw, missing], storage: storage).isEmpty)
    }

    @MainActor
    func testPlayerPlayTimeDistinguishesMissingAndZeroMinutes() throws {
        let storage = try storage()
        func game(_ time: String?) -> Game {
            let game = NSEntityDescription.insertNewObject(forEntityName: "Game", into: storage.managerObjectContext) as! Game
            let score = NSEntityDescription.insertNewObject(forEntityName: "Score", into: storage.managerObjectContext) as! Score
            score.playTime = time
            game.score = score
            return game
        }
        XCTAssertEqual(MatchResultSummary.playTimeSummary([]), "合計プレイ時間：—")
        XCTAssertEqual(MatchResultSummary.playTimeSummary([game(nil)]), "合計プレイ時間：未記録（1試合）")
        XCTAssertEqual(MatchResultSummary.playTimeSummary([game("0")]), "合計プレイ時間：0分")
        XCTAssertEqual(MatchResultSummary.playTimeSummary([game("45"), game(" 30 ")]), "合計プレイ時間：1時間15分")
        XCTAssertEqual(MatchResultSummary.playTimeSummary([game("25"), game(nil), game(""), game("-1"), game("不明")]), "合計プレイ時間：25分（記録分）\n時間未記録：4試合")
    }

    @MainActor
    func testScoreEditorExpandsQuickGamesWithoutRestoringOverriddenSets() throws {
        let previous = UserDefaultsUtil.shared.padelID
        defer { UserDefaultsUtil.shared.padelID = previous }
        let storage = try storage()
        let model = GameSetupViewModel(storage: storage)
        let id = try XCTUnwrap(model.startNormalSession()).uuidString
        let game = try XCTUnwrap(storage.loadOnGames(uuidString: id).first)
        GameOrganizeManager(coreDataManager: storage).gameEnd(courtID: Int(try XCTUnwrap(game.court).courtID))
        XCTAssertTrue(storage.saveResult(game: game, sets: [[6, 4], [6, 2]], playTime: "20"))
        XCTAssertTrue(storage.saveQuickResult(game: game, result: QuickMatchResult(kind: .games, a: 4, b: 3, playTime: "20")))
        let editor = ScoreEntryViewController(game: game, justFinished: false, storage: storage)
        editor.loadViewIfNeeded()
        func fields(_ view: UIView) -> [UITextField] {
            (view as? UITextField).map { [$0] } ?? view.subviews.flatMap { fields($0) }
        }
        func value(_ team: Int) throws -> String? {
            let cell = editor.tableView(editor.tableView, cellForRowAt: IndexPath(row: team, section: 1))
            return try XCTUnwrap(fields(cell).first).text
        }
        XCTAssertEqual(editor.numberOfSections(in: editor.tableView), 3)
        XCTAssertEqual(try value(0), "4")
        XCTAssertEqual(try value(1), "3")
        editor.tableView(editor.tableView, didSelectRowAt: IndexPath(row: 0, section: 2))
        XCTAssertEqual(editor.numberOfSections(in: editor.tableView), 4)
        XCTAssertEqual(editor.tableView(editor.tableView, titleForHeaderInSection: 1), "第1セット")
        XCTAssertEqual(try value(0), "4")
        XCTAssertEqual(try value(1), "3")
        // セット追加は下書きだけを変更し、保存済み結果には影響しない。
        XCTAssertEqual(storage.quickResult(for: game)?.a, 4)
        XCTAssertEqual(MatchResultSummary.sets(game.score), [[6, 4], [6, 2]])
    }

    @MainActor
    func testResultsAndScoreEntryRenderWithoutChangingRecords() throws {
        let previous = UserDefaultsUtil.shared.padelID
        defer { UserDefaultsUtil.shared.padelID = previous }
        let storage = try storage()
        let model = GameSetupViewModel(storage: storage)
        let id = try XCTUnwrap(model.startNormalSession()).uuidString
        let game = try XCTUnwrap(storage.loadOnGames(uuidString: id).first)
        GameOrganizeManager(coreDataManager: storage).gameEnd(courtID: Int(try XCTUnwrap(game.court).courtID))
        XCTAssertTrue(storage.saveResult(game: game, sets: [[6, 4], [7, 5]], playTime: "24"))
        let counts = storage.loadAllPlayers(uuidString: id).map(\.counts)
        let results = MatchResultsViewController(sessionID: id, storage: storage)
        let editor = ScoreEntryViewController(game: game, justFinished: false, storage: storage)
        for (name, controller) in [("results", results as UIViewController), ("score-entry", editor as UIViewController)] {
            let navigation = UINavigationController(rootViewController: controller)
            navigation.loadViewIfNeeded()
            for (suffix, width, height, category) in [
                ("phone", 390.0, 844.0, UIContentSizeCategory.large),
                ("large-text", 320.0, 568.0, UIContentSizeCategory.accessibilityExtraExtraExtraLarge),
                ("ipad", 1024.0, 768.0, UIContentSizeCategory.large)
            ] {
                navigation.view.frame = CGRect(x: 0, y: 0, width: width, height: height)
                navigation.traitOverrides.preferredContentSizeCategory = category
                navigation.beginAppearanceTransition(true, animated: false)
                navigation.endAppearanceTransition()
                navigation.view.setNeedsLayout()
                navigation.view.layoutIfNeeded()
                controller.view.layoutIfNeeded()
                let image = UIGraphicsImageRenderer(bounds: navigation.view.bounds).image { context in
                    navigation.view.layer.render(in: context.cgContext)
                }
                let url = FileManager.default.temporaryDirectory.appendingPathComponent("padel-\(name)-\(suffix).png")
                try XCTUnwrap(image.pngData()).write(to: url)
                print("RESULT_UI_SNAPSHOT \(url.path)")
                XCTAssertEqual(controller.view.bounds.width, width)
            }
        }
        XCTAssertEqual(editor.numberOfSections(in: editor.tableView), 4)
        XCTAssertEqual(storage.loadAllPlayers(uuidString: id).map(\.counts), counts)
        XCTAssertEqual(MatchResultSummary.sets(game.score), [[6, 4], [7, 5]])
    }

    @MainActor
    func testScoreRecordingAndCorrectionPreserveAppearancesAndHistory() throws {
        let previous = UserDefaultsUtil.shared.padelID
        defer { UserDefaultsUtil.shared.padelID = previous }
        let storage = try storage()
        let model = GameSetupViewModel(storage: storage)
        let id = try XCTUnwrap(model.startNormalSession()).uuidString
        let game = try XCTUnwrap(storage.loadOnGames(uuidString: id).first)
        XCTAssertFalse(storage.saveResult(game: game, sets: [[6, 4]], playTime: nil))
        let courtID = Int(try XCTUnwrap(game.court).courtID)
        GameOrganizeManager(coreDataManager: storage).gameEnd(courtID: courtID)
        let positions = [game.driveA, game.backA, game.driveB, game.backB]
        let counts = storage.loadAllPlayers(uuidString: id).map(\.counts)
        XCTAssertTrue(storage.saveResult(game: game, sets: [[6, 4], [4, 6], [10, 8]], playTime: "25"))
        let score = try XCTUnwrap(game.score)
        XCTAssertEqual(score.totalA, 2)
        XCTAssertEqual(score.totalB, 1)
        XCTAssertEqual(MatchResultSummary.sets(score), [[6, 4], [4, 6], [10, 8]])
        XCTAssertTrue(storage.saveResult(game: game, sets: [[3, 6]], playTime: score.playTime))
        XCTAssertEqual(game.score?.objectID, score.objectID)
        storage.managerObjectContext.refresh(score, mergeChanges: false)
        XCTAssertEqual(score.score2A, 0)
        XCTAssertEqual(score.score3B, 0)
        XCTAssertEqual(score.totalA, 0)
        XCTAssertEqual(score.totalB, 1)
        XCTAssertEqual(score.playTime, "25")
        XCTAssertEqual(storage.loadAllPlayers(uuidString: id).map(\.counts), counts)
        XCTAssertEqual([game.driveA, game.backA, game.driveB, game.backB], positions)
        XCTAssertTrue(game.isEnd)
        XCTAssertNil(game.court)
    }

    @MainActor
    func testScoreValidationDoesNotOverwriteExistingResult() throws {
        let previous = UserDefaultsUtil.shared.padelID
        defer { UserDefaultsUtil.shared.padelID = previous }
        let storage = try storage()
        let model = GameSetupViewModel(storage: storage)
        let id = try XCTUnwrap(model.startNormalSession()).uuidString
        let game = try XCTUnwrap(storage.loadOnGames(uuidString: id).first)
        GameOrganizeManager(coreDataManager: storage).gameEnd(courtID: Int(try XCTUnwrap(game.court).courtID))
        XCTAssertTrue(storage.saveResult(game: game, sets: [[4, 4]], playTime: nil))
        for invalid in [[], [[0, 0]], [[-1, 6]], [[100, 6]], [[6]], [[6, 4], [0, 0]], [[6, 4], [6, 4], [6, 4], [6, 4]]] {
            XCTAssertFalse(storage.saveResult(game: game, sets: invalid, playTime: "999"))
        }
        XCTAssertEqual(MatchResultSummary.sets(game.score), [[4, 4]])
        XCTAssertNil(game.score?.playTime)
        let wins = MatchResultSummary.wins(MatchResultSummary.sets(game.score))
        XCTAssertEqual(wins.a, 0)
        XCTAssertEqual(wins.b, 0)
        XCTAssertTrue(MatchResultSummary.sets(nil).isEmpty)
    }

    @MainActor
    func testElapsedMatchLabelsAtMinuteAndHourBoundaries() {
        let start = Date(timeIntervalSince1970: 1000)
        for (seconds, expected) in [(-60.0, "組み合わせ直後"), (0, "組み合わせ直後"), (59, "組み合わせ直後"), (60, "1分経過"), (3599, "59分経過"), (3600, "1時間経過"), (3900, "1時間5分経過")] {
            XCTAssertEqual(GameTableViewCell.elapsedText(since: start, now: start.addingTimeInterval(seconds)), expected)
        }
        XCTAssertEqual(GameTableViewCell.elapsedText(since: nil, now: start), "作成時刻不明")
    }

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
    func testIndividualPairEditsPreserveOtherPairsAndRejectStaleChanges() throws {
        let previous = UserDefaultsUtil.shared.padelID
        defer { UserDefaultsUtil.shared.padelID = previous }
        let storage = try storage()
        let suite = "PairEditing.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        storage.fixedPairDefaults = defaults
        let model = GameSetupViewModel(storage: storage)
        let id = try XCTUnwrap(model.startNormalSession()).uuidString
        XCTAssertTrue(storage.saveFixedPairs([[0, 1], [2, 3]], uuidString: id, pausedPairs: ["2:3"]))
        XCTAssertTrue(storage.updateFixedPair(original: [1, 0], replacement: [0, 4], enabled: false, uuidString: id))
        XCTAssertEqual(storage.loadFixedPairs(uuidString: id), [[0, 4], [2, 3]])
        XCTAssertEqual(storage.loadPausedFixedPairs(uuidString: id), ["0:4", "2:3"])
        XCTAssertFalse(storage.updateFixedPair(original: [0, 1], replacement: [0, 5], enabled: true, uuidString: id))
        XCTAssertFalse(storage.updateFixedPair(original: [0, 4], replacement: [0, 2], enabled: true, uuidString: id))
        XCTAssertEqual(storage.loadPausedFixedPairs(uuidString: id), ["0:4", "2:3"])
        XCTAssertTrue(storage.updateFixedPair(original: nil, replacement: [5, 6], enabled: true, uuidString: id))
        XCTAssertEqual(storage.loadActiveFixedPairs(uuidString: id), [[5, 6]])
        XCTAssertTrue(storage.updateFixedPair(original: [0, 4], replacement: nil, enabled: false, uuidString: id))
        XCTAssertEqual(storage.loadFixedPairs(uuidString: id), [[2, 3], [5, 6]])
        XCTAssertEqual(storage.loadPausedFixedPairs(uuidString: id), ["2:3"])
    }

    @MainActor
    func testRenamingCourtPreservesGameAndAvailability() throws {
        let previous = UserDefaultsUtil.shared.padelID
        defer { UserDefaultsUtil.shared.padelID = previous }
        let storage = try storage()
        let model = GameSetupViewModel(storage: storage)
        let id = try XCTUnwrap(model.startNormalSession()).uuidString
        let court = try XCTUnwrap(storage.loadCourtsIsOn(uuidString: id).first)
        let game = try XCTUnwrap(court.onGame)
        let courtID = court.courtID
        let defaultNames = UserDefaultsUtil.shared.courtNames
        XCTAssertTrue(storage.renameCourt(court, to: "  屋内コート  "))
        storage.managerObjectContext.refresh(court, mergeChanges: false)
        XCTAssertEqual(court.name, "屋内コート")
        XCTAssertEqual(court.courtID, courtID)
        XCTAssertTrue(court.isOn)
        XCTAssertEqual(court.onGame, game)
        XCTAssertEqual(UserDefaultsUtil.shared.courtNames, defaultNames)
        XCTAssertFalse(storage.renameCourt(court, to: " \n "))
        XCTAssertEqual(court.name, "屋内コート")
        XCTAssertFalse(try self.storage().renameCourt(court, to: "別ストア"))
    }

    @MainActor
    func testRenamingSessionPlayerPreservesIdentityPairAndMasterRoster() throws {
        let previous = UserDefaultsUtil.shared.padelID
        defer { UserDefaultsUtil.shared.padelID = previous }
        let storage = try storage()
        let model = GameSetupViewModel(storage: storage)
        model.useRoster = true
        model.fixedPairs = [[0, 1]]
        let masterNames = storage.loadMasterPlayers(groupID: model.groupID).map(\.name)
        let id = try XCTUnwrap(model.startNormalSession()).uuidString
        let player = try XCTUnwrap(storage.loadPlayingPlayers(uuidString: id).first)
        let playerID = player.playerID
        let count = player.counts
        let game = player.onGame
        let pairs = storage.loadFixedPairs(uuidString: id)
        XCTAssertTrue(storage.renamePlayer(player, to: "  山田 太郎 🏓  "))
        storage.managerObjectContext.refresh(player, mergeChanges: false)
        XCTAssertEqual(player.name, "山田 太郎 🏓")
        XCTAssertEqual(player.playerID, playerID)
        XCTAssertEqual(player.counts, count)
        XCTAssertEqual(player.onGame, game)
        XCTAssertEqual(storage.loadFixedPairs(uuidString: id), pairs)
        XCTAssertEqual(storage.loadMasterPlayers(groupID: model.groupID).map(\.name), masterNames)
        XCTAssertFalse(storage.renamePlayer(player, to: " \n "))
        XCTAssertEqual(player.name, "山田 太郎 🏓")
        let otherStorage = try self.storage()
        XCTAssertFalse(otherStorage.renamePlayer(player, to: "別ストア"))
        XCTAssertEqual(player.name, "山田 太郎 🏓")
    }

    @MainActor
    func testPausedPairPersistsWithoutChangingCurrentMatchAndResumes() throws {
        let previous = UserDefaultsUtil.shared.padelID
        defer { UserDefaultsUtil.shared.padelID = previous }
        let storage = try storage()
        let suite = "PausedPairs.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        storage.fixedPairDefaults = defaults
        let model = GameSetupViewModel(storage: storage)
        model.playerCount = 5
        model.courtCount = 1
        model.fixedPairs = [[0, 1]]
        let id = try XCTUnwrap(model.startNormalSession()).uuidString
        let game = try XCTUnwrap(storage.loadOnGames(uuidString: id).first)
        let courtID = Int(try XCTUnwrap(game.court).courtID)
        let original = [game.driveA, game.backA, game.driveB, game.backB]
        let key = CoreDataManager.fixedPairKey([1, 0])
        XCTAssertEqual(storage.loadPausedFixedPairs(uuidString: id), [])
        XCTAssertNil(defaults.data(forKey: "fixedPairs.paused.v1.\(id.lowercased())"))
        XCTAssertTrue(storage.saveFixedPairs([[0, 1]], uuidString: id, pausedPairs: [key]))
        XCTAssertEqual([game.driveA, game.backA, game.driveB, game.backB], original)
        XCTAssertEqual(storage.loadFixedPairs(uuidString: id), [[0, 1]])
        let reopened = CoreDataManager()
        reopened.managerObjectContext = storage.managerObjectContext
        reopened.fixedPairDefaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        XCTAssertEqual(reopened.loadPausedFixedPairs(uuidString: id), [key])
        XCTAssertEqual(reopened.loadActiveFixedPairs(uuidString: id), [])
        let organizer = GameOrganizeManager(coreDataManager: reopened)
        organizer.gameDelete(courtID: courtID)
        let resting = try XCTUnwrap(storage.loadAllPlayers(uuidString: id).first { $0.playerID == 1 })
        resting.isPlaying = false
        try storage.managerObjectContext.save()
        XCTAssertTrue(organizer.organaizeMatch(courtID: courtID))
        organizer.gameDelete(courtID: courtID)
        XCTAssertTrue(reopened.saveFixedPairs([[0, 1]], uuidString: id, pausedPairs: []))
        // 固定オンでも相方が休憩中なら、残る4人で試合を作れる。
        XCTAssertTrue(organizer.organaizeMatch(courtID: courtID))
        let partial = try XCTUnwrap(storage.loadOnGames(uuidString: id).first)
        XCTAssertEqual(Set([partial.driveA, partial.backA, partial.driveB, partial.backB]), Set([0, 2, 3, 4]))
        XCTAssertEqual(reopened.loadFixedPairs(uuidString: id), [[0, 1]])
        XCTAssertEqual(reopened.loadPausedFixedPairs(uuidString: id), [])
        organizer.gameDelete(courtID: courtID)
        resting.isPlaying = true
        try storage.managerObjectContext.save()
        XCTAssertTrue(organizer.organaizeMatch(courtID: courtID))
        let resumed = try XCTUnwrap(storage.loadOnGames(uuidString: id).first)
        XCTAssertTrue([Set([resumed.driveA, resumed.backA]), Set([resumed.driveB, resumed.backB])].contains([0, 1]))
    }

    @MainActor
    func testPausedPairCleanupAndCorruptSettingsFailClosed() throws {
        let previous = UserDefaultsUtil.shared.padelID
        defer { UserDefaultsUtil.shared.padelID = previous }
        let storage = try storage()
        let suite = "PausedPairs.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        storage.fixedPairDefaults = defaults
        let model = GameSetupViewModel(storage: storage)
        let id = try XCTUnwrap(model.startNormalSession()).uuidString
        let key = "fixedPairs.paused.v1.\(id.lowercased())"
        XCTAssertTrue(storage.saveFixedPairs([[0, 1], [2, 3]], uuidString: id, pausedPairs: ["0:1"]))
        XCTAssertTrue(storage.saveFixedPairs([[2, 3], [1, 0]], uuidString: id))
        XCTAssertEqual(storage.loadActiveFixedPairs(uuidString: id), [[2, 3]])
        XCTAssertTrue(storage.saveFixedPairs([[2, 3]], uuidString: id))
        XCTAssertEqual(storage.loadPausedFixedPairs(uuidString: id), [])
        XCTAssertNil(defaults.data(forKey: key))
        defaults.set(Data("invalid".utf8), forKey: key)
        XCTAssertNil(storage.loadActiveFixedPairs(uuidString: id))
        XCTAssertFalse(storage.saveFixedPairs([], uuidString: id))
        XCTAssertEqual(storage.loadFixedPairs(uuidString: id), [[2, 3]])
        XCTAssertTrue(storage.deletePadel(uuidString: id))
        XCTAssertNil(defaults.data(forKey: key))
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
        model.fixedPairs = [[4, 5]]
        let expected = Set(model.selectedParticipants.map(\.name))
        let id = try XCTUnwrap(model.startNormalSession()).uuidString
        XCTAssertEqual(model.courtCount, 1)
        XCTAssertEqual(storage.loadFixedPairs(uuidString: id), [[0, 1]])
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
        XCTAssertTrue(storage.loadAllPadelNew().isEmpty)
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

    @MainActor
    func testSixFixedPairsAreAppliedBeforeFirstMatchAndReloaded() throws {
        let previous = UserDefaultsUtil.shared.padelID
        defer { UserDefaultsUtil.shared.padelID = previous }
        let storage = try storage()
        let suite = "FixedPairTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        storage.fixedPairDefaults = defaults
        let model = GameSetupViewModel(storage: storage)
        model.playerCount = 12
        model.courtCount = 3
        model.fixedPairs = stride(from: 0, to: 12, by: 2).map { [$0, $0 + 1] }
        let id = try XCTUnwrap(model.startNormalSession()).uuidString
        let pairs = try XCTUnwrap(storage.loadFixedPairs(uuidString: id))
        XCTAssertEqual(pairs.count, 6)
        XCTAssertEqual(storage.minPlayersCount(uuidString: id), 12)
        let games = storage.loadOnGames(uuidString: id)
        XCTAssertEqual(games.count, 3)
        let teams = games.flatMap { [Set([$0.driveA, $0.backA]), Set([$0.driveB, $0.backB])] }
        for pair in pairs { XCTAssertTrue(teams.contains(Set(pair))) }
        let reopened = CoreDataManager()
        reopened.managerObjectContext = storage.managerObjectContext
        reopened.fixedPairDefaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        XCTAssertEqual(reopened.loadFixedPairs(uuidString: id), pairs)
        XCTAssertFalse(reopened.saveFixedPairs([[0, 1], [1, 2]], uuidString: id))
        XCTAssertFalse(reopened.saveFixedPairs([[0, 99]], uuidString: id))
        XCTAssertEqual(reopened.loadFixedPairs(uuidString: id), pairs)
        XCTAssertTrue(reopened.saveFixedPairs(Array(pairs.prefix(1)), uuidString: id))
        XCTAssertEqual(reopened.loadFixedPairs(uuidString: id)?.count, 1)
        XCTAssertNil(defaults.data(forKey: "fixedPairs.extra.v1.\(id.lowercased())"))
    }

    @MainActor
    func testFourPlayersCanStartWithTwoFixedPairs() throws {
        let previous = UserDefaultsUtil.shared.padelID
        defer { UserDefaultsUtil.shared.padelID = previous }
        let storage = try storage()
        let model = GameSetupViewModel(storage: storage)
        model.playerCount = 4
        model.courtCount = 1
        model.fixedPairs = [[0, 1], [2, 3]]
        let id = try XCTUnwrap(model.startNormalSession()).uuidString
        XCTAssertEqual(storage.minPlayersCount(uuidString: id), 4)
        let game = try XCTUnwrap(storage.loadOnGames(uuidString: id).first)
        XCTAssertEqual(Set([game.driveA, game.backA]).count, 2)
        XCTAssertTrue([Set<Int16>([0, 1]), Set<Int16>([2, 3])].contains(Set([game.driveA, game.backA])))
        let pair = try XCTUnwrap(storage.loadFixedPairs(uuidString: id)?.first)
        _ = storage.updateIsPlaying(uuidString: id, playerID: Int(pair[0]), isOn: false)
        XCTAssertEqual(storage.loadFixedPairs(uuidString: id)?.count, 2)
    }

    @MainActor
    func testParticipantChangesRemoveOnlyAffectedDraftPairs() throws {
        let model = GameSetupViewModel(storage: try storage())
        model.fixedPairs = [[0, 1], [6, 7]]
        model.playerCount = 6
        model.adjustCourtCount()
        XCTAssertEqual(model.fixedPairs, [[0, 1]])
        model.fixedPairs = [[0, 1], [1, 2]]
        XCTAssertFalse(model.canStart)
    }

    @MainActor
    func testExtraPairCleanupAndCorruptSettingsFailClosed() throws {
        let previous = UserDefaultsUtil.shared.padelID
        defer { UserDefaultsUtil.shared.padelID = previous }
        let storage = try storage()
        let suite = "FixedPairTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        storage.fixedPairDefaults = defaults
        let model = GameSetupViewModel(storage: storage)
        model.fixedPairs = [[0, 1], [2, 3], [4, 5]]
        let id = try XCTUnwrap(model.startNormalSession()).uuidString
        let key = "fixedPairs.extra.v1.\(id.lowercased())"
        XCTAssertNotNil(defaults.data(forKey: key))
        defaults.set(Data("invalid".utf8), forKey: key)
        XCTAssertNil(storage.loadFixedPairs(uuidString: id))
        XCTAssertTrue(storage.deletePadel(uuidString: id))
        XCTAssertNil(defaults.data(forKey: key))
    }

    func testTenPairsAreValidAndUnavailablePartnerWaits() throws {
        let pairs: [[Int16]] = stride(from: 0, to: 20, by: 2).map { [Int16($0), Int16($0 + 1)] }
        XCTAssertTrue(CoreDataManager.validFixedPairs(pairs, playerIDs: Set(0..<21)))
        let participants = (1..<20).map { PairingParticipant(id: Int16($0), playCount: 0) }
        for _ in 0..<10 {
            let match = try SportsPairingAdapter.makeMatch(participants: participants, fixedPairs: pairs)
            XCTAssertFalse(match.ids.contains(1))
            XCTAssertTrue(pairs.contains { Set($0) == Set(match.teamA) })
            XCTAssertTrue(pairs.contains { Set($0) == Set(match.teamB) })
        }
    }

    @MainActor
    func testQuickReplacementUpdatesSlotsAndMembershipAcrossAllRoutes() throws {
        let previous = UserDefaultsUtil.shared.padelID
        defer { UserDefaultsUtil.shared.padelID = previous }
        let storage = try storage()
        let model = GameSetupViewModel(storage: storage)
        model.playerCount = 9
        model.courtCount = 2
        model.fixedPairs = [[0, 1]]
        let id = try XCTUnwrap(model.startNormalSession()).uuidString
        let organizer = GameOrganizeManager(coreDataManager: storage)
        let games = storage.loadOnGames(uuidString: id).sorted { $0.gameID < $1.gameID }
        let game = games[0], other = games[1]
        let source = try XCTUnwrap(game.fetchAllPlayers()[.driveA])
        let teammate = try XCTUnwrap(game.fetchAllPlayers()[.backA])
        XCTAssertTrue(organizer.replacePlayer(source: source, target: teammate, expectedSourceGame: game, expectedTargetGame: game))
        XCTAssertEqual(game.driveA, teammate.playerID)
        XCTAssertEqual(game.backA, source.playerID)
        let crossCourt = try XCTUnwrap(other.fetchAllPlayers()[.driveB])
        XCTAssertTrue(organizer.replacePlayer(source: source, target: crossCourt, expectedSourceGame: game, expectedTargetGame: other))
        XCTAssertEqual(game.backA, crossCourt.playerID)
        XCTAssertEqual(other.driveB, source.playerID)
        XCTAssertEqual(source.onGame, other)
        XCTAssertEqual(crossCourt.onGame, game)
        let waiting = try XCTUnwrap(storage.loadPlayersForNewGame(uuidString: id).first)
        XCTAssertTrue(organizer.replacePlayer(source: crossCourt, target: waiting, expectedSourceGame: game, expectedTargetGame: nil))
        XCTAssertEqual(game.backA, waiting.playerID)
        XCTAssertNil(crossCourt.onGame)
        XCTAssertEqual(waiting.onGame, game)
        for match in games {
            let ids = Set([match.driveA, match.backA, match.driveB, match.backB])
            XCTAssertEqual(ids.count, 4)
            XCTAssertEqual(ids, Set((match.players?.allObjects as? [Player] ?? []).map(\.playerID)))
        }
        XCTAssertEqual(storage.loadAllPlayers(uuidString: id).reduce(0) { $0 + $1.counts }, 0)
        XCTAssertEqual(storage.loadFixedPairs(uuidString: id), [[0, 1]])
        organizer.gameEnd(courtID: Int(game.court!.courtID))
        XCTAssertEqual(waiting.counts, 1)
        XCTAssertEqual(crossCourt.counts, 0)
    }

    @MainActor
    func testQuickReplacementRejectsSameInactiveAndStaleTargets() throws {
        let previous = UserDefaultsUtil.shared.padelID
        defer { UserDefaultsUtil.shared.padelID = previous }
        let storage = try storage()
        let model = GameSetupViewModel(storage: storage)
        model.playerCount = 9
        model.courtCount = 2
        let id = try XCTUnwrap(model.startNormalSession()).uuidString
        let organizer = GameOrganizeManager(coreDataManager: storage)
        let games = storage.loadOnGames(uuidString: id)
        let source = try XCTUnwrap(games[0].fetchAllPlayers()[.driveA])
        let target = try XCTUnwrap(games[1].fetchAllPlayers()[.driveA])
        let before = [games[0].driveA, games[0].backA, games[0].driveB, games[0].backB]
        XCTAssertFalse(organizer.replacePlayer(source: source, target: source, expectedSourceGame: games[0], expectedTargetGame: games[0]))
        XCTAssertFalse(organizer.replacePlayer(source: source, target: target, expectedSourceGame: games[0], expectedTargetGame: nil))
        let waiting = try XCTUnwrap(storage.loadPlayersForNewGame(uuidString: id).first)
        waiting.isPlaying = false
        XCTAssertFalse(organizer.replacePlayer(source: source, target: waiting, expectedSourceGame: games[0], expectedTargetGame: nil))
        XCTAssertEqual([games[0].driveA, games[0].backA, games[0].driveB, games[0].backB], before)
    }

}


extension GameSetupTests {
    @MainActor
    func testCourtSwitchPreservesOngoingMatchesAndLastCourt() throws {
        let previous = UserDefaultsUtil.shared.padelID
        defer { UserDefaultsUtil.shared.padelID = previous }
        let storage = try storage()
        let setup = GameSetupViewModel(storage: storage)
        setup.playerCount = 8
        setup.courtCount = 2
        let id = try XCTUnwrap(setup.startNormalSession()).uuidString
        let games = storage.loadOnGames(uuidString: id)
        let ids = Set(games.map(\.objectID))
        let settings = GameViewSettingViewModel(padelId: id, groupID: nil, coreDataManager: storage)
        settings.viewWillAppear.accept(())
        defer { settings.viewWillDisappear.accept(()) }
        settings.handleCourtSwitchChanged(courtId: 0, isOn: false)
        XCTAssertEqual(Set(storage.loadOnGames(uuidString: id).map(\.objectID)), ids)
        XCTAssertEqual(storage.loadCourtsIsOn(uuidString: id).count, 2)
        let organizer = GameOrganizeManager(coreDataManager: storage)
        organizer.gameEnd(courtID: 0)
        settings.handleCourtSwitchChanged(courtId: 0, isOn: false)
        XCTAssertEqual(storage.loadCourtsIsOn(uuidString: id).map(\.courtID), [1])
        settings.handleCourtSwitchChanged(courtId: 1, isOn: false)
        XCTAssertEqual(storage.loadOnGames(uuidString: id).count, 1)
        XCTAssertEqual(storage.loadCourtsIsOn(uuidString: id).map(\.courtID), [1])
        organizer.gameEnd(courtID: 1)
        XCTAssertFalse(storage.updateCourtIsOn(uuidString: id, courtID: 1, isOn: false))
        XCTAssertEqual(storage.loadGamesForResult(uuidString: id).count, 2)
        XCTAssertTrue(storage.updateCourtIsOn(uuidString: id, courtID: 0, isOn: true))
        XCTAssertTrue(storage.updateCourtIsOn(uuidString: id, courtID: 1, isOn: false))
    }

    @MainActor
    func testOutcomeEditorDoesNotRestoreSupersededDetailedScores() throws {
        let previous = UserDefaultsUtil.shared.padelID
        defer { UserDefaultsUtil.shared.padelID = previous }
        let storage = try storage()
        let suite = "score-audit.\(UUID().uuidString)"
        storage.resultDefaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { storage.resultDefaults.removePersistentDomain(forName: suite) }
        let id = try XCTUnwrap(GameSetupViewModel(storage: storage).startNormalSession()).uuidString
        let game = try XCTUnwrap(storage.loadOnGames(uuidString: id).first)
        GameOrganizeManager(coreDataManager: storage).gameEnd(courtID: Int(try XCTUnwrap(game.court).courtID))
        XCTAssertTrue(storage.saveResult(game: game, sets: [[6, 4], [6, 2]], playTime: "20"))
        XCTAssertTrue(storage.saveQuickResult(game: game, result: QuickMatchResult(kind: .outcome, a: 0, b: 1, playTime: "20")))
        let editor = ScoreEntryViewController(game: game, justFinished: false, storage: storage)
        editor.loadViewIfNeeded()
        func descendants<T: UIView>(_ view: UIView, type: T.Type) -> [T] {
            (view as? T).map { [$0] } ?? view.subviews.flatMap { descendants($0, type: type) }
        }
        let modeCell = editor.tableView(editor.tableView, cellForRowAt: IndexPath(row: 1, section: 0))
        let mode = try XCTUnwrap(descendants(modeCell, type: UISegmentedControl.self).first)
        mode.selectedSegmentIndex = 1
        mode.sendActions(for: .valueChanged)
        XCTAssertEqual(editor.numberOfSections(in: editor.tableView), 3)
        for team in 0...1 {
            let cell = editor.tableView(editor.tableView, cellForRowAt: IndexPath(row: team, section: 1))
            XCTAssertEqual(try XCTUnwrap(descendants(cell, type: UITextField.self).first).text, "0")
        }
        XCTAssertEqual(MatchResultSummary.outcome(game, storage: storage), -1)
        XCTAssertEqual(MatchResultSummary.sets(game.score), [[6, 4], [6, 2]])
        mode.selectedSegmentIndex = 0
        mode.sendActions(for: .valueChanged)
        _ = editor.perform(NSSelectorFromString("save"))
        XCTAssertEqual(MatchResultSummary.outcome(game, storage: storage), -1)
    }

    @MainActor
    func testNumberedTableRestoresExactOrderAndProgressWithoutGeneration() throws {
        let suite = "table-audit.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let storage = NumberedTableStorage(defaults: defaults)
        let matches = try XCTUnwrap(RandomNumberTableManager.shared.generateTable(playerNumber: 5))
        XCTAssertTrue(storage.save(playerCount: 5, matches: matches, currentIndex: 3))
        let model = RandomNumberTableViewModel(storage: storage, generator: { _ in
            XCTFail("復元時に生成しない")
            return nil
        })
        XCTAssertEqual(model.playerNumber.value, 5)
        XCTAssertEqual(model.onMatchNumber.value, 3)
        model.move(to: 7)
        let reopened = RandomNumberTableViewModel(storage: NumberedTableStorage(defaults: try XCTUnwrap(UserDefaults(suiteName: suite))))
        XCTAssertEqual(reopened.onMatchNumber.value, 7)
        func cards(_ matches: [Match]) -> [[Int]] {
            matches.map { [$0.pair1.player1, $0.pair1.player2, $0.pair2.player1, $0.pair2.player2] }
        }
        XCTAssertEqual(cards(reopened.numberTables.value), cards(matches))
        XCTAssertFalse(storage.save(playerCount: 5, matches: matches, currentIndex: matches.count))
        XCTAssertEqual(storage.load()?.currentIndex, 7)
        defaults.set(Data("invalid".utf8), forKey: "numberedTable.progress.v1")
        XCTAssertNil(storage.load())
        let corruptCards = Array(repeating: [1, 2, 3, 4], count: 3)
        let invalid: [String: Any] = ["version": 1, "playerCount": 4, "cards": corruptCards, "currentIndex": 0]
        defaults.set(try JSONSerialization.data(withJSONObject: invalid), forKey: "numberedTable.progress.v1")
        XCTAssertNil(storage.load())
    }

    @MainActor
    func testNumberedTableFailedRegenerationKeepsSavedProgress() throws {
        let suite = "table-failure.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let storage = NumberedTableStorage(defaults: defaults)
        let matches = try XCTUnwrap(RandomNumberTableManager.shared.generateTable(playerNumber: 4))
        XCTAssertTrue(storage.save(playerCount: 4, matches: matches, currentIndex: 2))
        let model = RandomNumberTableViewModel(storage: storage, generator: { _ in nil })
        let finished = expectation(description: "生成失敗の通知")
        let subscription = model.reloadView.subscribe(onNext: { finished.fulfill() })
        defer { subscription.dispose() }
        model.generate(playerCount: 16)
        wait(for: [finished], timeout: 5)
        XCTAssertFalse(model.isGenerating.value)
        XCTAssertEqual(model.playerNumber.value, 4)
        XCTAssertEqual(model.onMatchNumber.value, 2)
        XCTAssertEqual(storage.load()?.currentIndex, 2)
        XCTAssertEqual(storage.load()?.matches.count, 3)
    }
}


extension GameSetupTests {
    @MainActor
    func testFirebaseInitializationMatchesBuildConfiguration() {
        #if DEBUG
        XCTAssertNil(FirebaseApp.app())
        #else
        XCTAssertNotNil(FirebaseApp.app())
        XCTAssertEqual(FirebaseApp.app()?.options.bundleID, "com.yoshitaka.PadeLovers")
        #endif
    }

    @MainActor
    func testNumberedTableSuccessfulRegenerationReplacesSavedTable() throws {
        let suite = "table-success.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let storage = NumberedTableStorage(defaults: defaults)
        XCTAssertTrue(storage.save(playerCount: 5, matches: try XCTUnwrap(RandomNumberTableManager.shared.generateTable(playerNumber: 5)), currentIndex: 7))
        let model = RandomNumberTableViewModel(storage: storage)
        let finished = expectation(description: "新しい表を保存")
        let subscription = model.reloadView.subscribe(onNext: { finished.fulfill() })
        defer { subscription.dispose() }
        model.generate(playerCount: 4)
        wait(for: [finished], timeout: 5)
        let reopened = RandomNumberTableViewModel(storage: storage)
        XCTAssertEqual(reopened.playerNumber.value, 4)
        XCTAssertEqual(reopened.numberTables.value.count, 3)
        XCTAssertEqual(reopened.onMatchNumber.value, 0)
    }
}
