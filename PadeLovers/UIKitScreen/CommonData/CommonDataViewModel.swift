import Foundation

// 旧名簿データの読込互換性のため維持する。
enum TableType: Int { case group1 = 0, group2 = 1, group3 = 2, court }

final class CommonDataViewModel {
    private let storage: CoreDataManager
    private(set) var groups: [MasterPlayerGroup]
    private(set) var selectedGroup: MasterPlayerGroup?
    private(set) var players: [MasterPlayer] = []

    init(storage: CoreDataManager = .shared) {
        self.storage = storage
        groups = storage.loadOrCreateMasterPlayerGroups()
        selectedGroup = groups.first
        reload()
    }

    var members: [MasterPlayer] { players.filter { !($0.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } }
    var emptySlot: MasterPlayer? { players.first { ($0.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } }

    func select(_ group: MasterPlayerGroup) {
        selectedGroup = group
        reload()
    }

    func reload() {
        guard let id = selectedGroup?.id else { players = []; return }
        players = storage.loadMasterPlayers(groupID: id.uuidString)
    }

    func renameGroup(_ text: String) -> Bool {
        guard let group = selectedGroup, let name = validatedName(text) else { return false }
        let old = group.name
        group.name = name
        do { try group.managedObjectContext?.save(); return true }
        catch { group.name = old; return false }
    }

    func renamePlayer(_ player: MasterPlayer, text: String) -> Bool {
        guard players.contains(player), let name = validatedName(text) else { return false }
        return saveName(name, for: player)
    }

    func removePlayer(_ player: MasterPlayer) -> Bool {
        guard players.contains(player) else { return false }
        // 保存枠やIDは残す。進行中の試合の選手データには触れない。
        return saveName("", for: player)
    }

    private func saveName(_ name: String, for player: MasterPlayer) -> Bool {
        let old = player.name
        player.name = name
        do { try player.managedObjectContext?.save(); return true }
        catch { player.name = old; return false }
    }

    private func validatedName(_ text: String) -> String? {
        let name = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty || name.count > 30 ? nil : name
    }
}
