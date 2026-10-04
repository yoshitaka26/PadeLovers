import Foundation
import Combine

@MainActor
final class GameSetupViewModel: ObservableObject {
    @Published var useRoster = false
    @Published var playerCount = 8
    @Published var courtCount = 2
    @Published var groupID = ""
    @Published var participants: [GameSetupParticipant] = []
    @Published var choosePairs = true
    @Published var recordScores = false
    @Published var fixedPairs: [[Int]] = []
    @Published var errorMessage: String?
    @Published var isStarting = false

    let groups: [MasterPlayerGroup]
    private let storage: CoreDataManager

    init(storage: CoreDataManager = .shared) {
        self.storage = storage
        self.groups = storage.loadOrCreateMasterPlayerGroups()
        self.groupID = groups.first?.id?.uuidString ?? ""
        loadParticipants()
    }

    var selectedCount: Int { useRoster ? participants.filter(\.isSelected).count : playerCount }
    var maximumCourts: Int { max(1, min(3, selectedCount / 4)) }
    var canStart: Bool { selectedCount >= 4 && selectedCount <= 21 && courtCount >= 1 && courtCount <= maximumCourts && !isStarting && (!choosePairs || CoreDataManager.validFixedPairs(fixedPairs.map { $0.map { Int16($0) } }, playerIDs: Set(selectedParticipants.map { Int16($0.id) }))) }

    func loadParticipants() {
        fixedPairs = []
        participants = storage.loadMasterPlayers(groupID: groupID)
            .filter { !($0.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .sorted { $0.order < $1.order }
            .enumerated().map { index, player in
                GameSetupParticipant(id: index, name: player.name ?? "プレイヤー\(index + 1)",
                                     isMale: player.gender, isSelected: index < 8)
            }
        adjustCourtCount()
    }

    func selectAllParticipants(_ selected: Bool) {
        for index in participants.indices { participants[index].isSelected = selected }
        adjustCourtCount()
    }

    func adjustCourtCount() {
        courtCount = min(courtCount, maximumCourts)
        let ids = Set(selectedParticipants.map(\.id))
        fixedPairs.removeAll { !Set($0).isSubset(of: ids) }
    }

    var selectedParticipants: [GameSetupParticipant] {
        if useRoster { return participants.filter(\.isSelected) }
        return (0..<playerCount).map { GameSetupParticipant(id: $0, name: "プレイヤー\($0 + 1)", isMale: true, isSelected: true) }
    }

    private var courtNames: [String] {
        let names = UserDefaultsUtil.shared.courtNames
        return (0..<courtCount).map { index in
            if names.indices.contains(index), !names[index].isEmpty { return names[index] }
            return "コート\(index + 1)"
        }
    }

    func startNormalSession() -> UUID? {
        guard canStart else { return nil }
        isStarting = true
        let oldID = UserDefaultsUtil.shared.padelID
        let id = storage.initPadel(players: [], courts: courtNames)
        guard let session = storage.loadPadel(uuidString: id) else {
            isStarting = false
            errorMessage = "試合を作成できませんでした。もう一度お試しください。"
            return nil
        }
        let selected = selectedParticipants
        let players = storage.loadAllPlayers(uuidString: id)
        for (index, player) in players.enumerated() {
            player.isPlaying = index < selected.count
            if index < selected.count {
                player.name = selected[index].name
                player.gender = selected[index].isMale
            }
        }
        for court in storage.loadCourts(uuidString: id) { court.isOn = Int(court.courtID) < courtCount }
        let mappedPairs = fixedPairs.map { pair in
            pair.compactMap { id in selected.firstIndex { $0.id == id }.map { players[$0].playerID } }
        }
        guard storage.saveFixedPairs(mappedPairs, uuidString: id) else {
            _ = storage.deletePadel(uuidString: id)
            isStarting = false
            errorMessage = "固定ペアを保存できませんでした。"
            return nil
        }
        session.showResult = recordScores
        session.isReady = true
        session.save()
        UserDefaultsUtil.shared.padelID = id
        let organizer = GameOrganizeManager(coreDataManager: storage)
        for index in 0..<courtCount {
            guard organizer.organaizeMatch(courtID: index) else {
                // この操作で新規作成したセッションだけを破棄し、以前の選択を復元する。
                _ = storage.deletePadel(uuidString: id)
                UserDefaultsUtil.shared.padelID = oldID
                isStarting = false
                errorMessage = "組み合わせを作成できませんでした。参加者とコート数をご確認ください。"
                return nil
            }
        }
        return session.padelID
    }

    func startMixSession() -> MixGameViewModel? {
        guard canStart else { return nil }
        isStarting = true
        let players = selectedParticipants.enumerated().map { index, player in
            MixGamePlayer(id: index, name: player.name, isMale: player.isMale)
        }
        let model = MixGameViewModel(players: players, courts: courtNames.map { MixGameCourt(name: $0) })
        for court in model.courts { model.setGame(court: court) }
        model.tab = .game
        return model
    }
}
