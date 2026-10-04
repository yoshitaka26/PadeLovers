import Foundation

struct AppearanceAdjustment: Codable, Equatable {
    let date: Date
    let before: Int16
    let after: Int16
    let note: String
}

extension CoreDataManager {
    private func adjustmentKey(_ player: Player) -> String? {
        guard let session = player.padelID else { return nil }
        return "appearanceAdjustment.v1.\(session.uuidString.lowercased()).\(player.playerID)"
    }

    func appearanceAdjustments(for player: Player) -> [AppearanceAdjustment]? {
        guard let key = adjustmentKey(player) else { return nil }
        guard let data = resultDefaults.data(forKey: key) else { return [] }
        return try? JSONDecoder().decode([AppearanceAdjustment].self, from: data)
    }

    /// 履歴が壊れている場合や表示後に回数が変わった場合は、上書きせず再確認を促す。
    func adjustAppearances(for player: Player, expectedCount: Int16, count: Int, note: String, date: Date = Date()) -> Bool {
        guard player.managedObjectContext === managerObjectContext, !player.isDeleted,
              player.counts == expectedCount, (0...999).contains(count),
              let key = adjustmentKey(player), var history = appearanceAdjustments(for: player) else { return false }
        guard count != Int(expectedCount) else { return true }
        history.append(AppearanceAdjustment(date: date, before: expectedCount, after: Int16(count), note: String(note.trimmingCharacters(in: .whitespacesAndNewlines).prefix(200))))
        guard let data = try? JSONEncoder().encode(history) else { return false }
        player.counts = Int16(count)
        do {
            try managerObjectContext.save()
            resultDefaults.set(data, forKey: key)
            return true
        } catch {
            player.counts = expectedCount
            return false
        }
    }

    func removeAppearanceAdjustments(uuidString: String) {
        let prefix = "appearanceAdjustment.v1.\(uuidString.lowercased())."
        for key in resultDefaults.dictionaryRepresentation().keys where key.hasPrefix(prefix) {
            resultDefaults.removeObject(forKey: key)
        }
    }
}
