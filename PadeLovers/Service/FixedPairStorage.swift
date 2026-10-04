import Foundation

// 既存の2組はCore Dataを使い、3組目以降だけを追加保存する。読み取り時の変換・書き戻しはしない。
extension CoreDataManager {
    private func extraPairsKey(_ id: String) -> String { "fixedPairs.extra.v1.\(id.lowercased())" }

    static func fixedPairKey(_ pair: [Int16]) -> String {
        pair.sorted().map(String.init).joined(separator: ":")
    }

    private func pausedPairsKey(_ id: String) -> String { "fixedPairs.paused.v1.\(id.lowercased())" }

    func loadPausedFixedPairs(uuidString: String) -> Set<String>? {
        guard let data = fixedPairDefaults.data(forKey: pausedPairsKey(uuidString)) else { return [] }
        return (try? JSONDecoder().decode([String].self, from: data)).map { Set($0) }
    }

    func loadActiveFixedPairs(uuidString: String) -> [[Int16]]? {
        guard let pairs = loadFixedPairs(uuidString: uuidString),
              let paused = loadPausedFixedPairs(uuidString: uuidString) else { return nil }
        return pairs.filter { !paused.contains(Self.fixedPairKey($0)) }
    }

    func removePausedFixedPairs(uuidString: String) {
        fixedPairDefaults.removeObject(forKey: pausedPairsKey(uuidString))
    }

    func loadFixedPairs(uuidString: String) -> [[Int16]]? {
        guard let session = loadPadel(uuidString: uuidString) else { return nil }
        var pairs: [[Int16]] = []
        if let pair = session.pairingA, pair.isOn {
            pairs.append((pair.pairing?.allObjects as? [Player] ?? []).map(\.playerID).sorted())
        }
        if let pair = session.pairingB, pair.isOn {
            pairs.append((pair.pairing?.allObjects as? [Player] ?? []).map(\.playerID).sorted())
        }
        if let data = fixedPairDefaults.data(forKey: extraPairsKey(uuidString)) {
            guard let extras = try? JSONDecoder().decode([[Int16]].self, from: data) else { return nil }
            pairs += extras
        }
        let ids = Set(loadAllPlayers(uuidString: uuidString).map(\.playerID))
        guard Self.validFixedPairs(pairs, playerIDs: ids) else { return nil }
        return pairs
    }

    static func validFixedPairs(_ pairs: [[Int16]], playerIDs: Set<Int16>) -> Bool {
        pairs.count <= 10 && pairs.allSatisfy { $0.count == 2 && $0[0] != $0[1] && Set($0).isSubset(of: playerIDs) }
            && Set(pairs.flatMap { $0 }).count == pairs.count * 2
    }

    func saveFixedPairs(_ pairs: [[Int16]], uuidString: String, pausedPairs: Set<String>? = nil) -> Bool {
        guard let paused = pausedPairs ?? loadPausedFixedPairs(uuidString: uuidString) else { return false }
        let retained = paused.intersection(Set(pairs.map(Self.fixedPairKey)))
        guard let pausedData = try? JSONEncoder().encode(retained.sorted()) else { return false }
        let players = loadAllPlayers(uuidString: uuidString)
        guard Self.validFixedPairs(pairs, playerIDs: Set(players.map(\.playerID))),
              let session = loadPadel(uuidString: uuidString), let a = session.pairingA, let b = session.pairingB,
              let extras = try? JSONEncoder().encode(Array(pairs.dropFirst(2))) else { return false }
        let oldA = a.pairing, oldB = b.pairing, oldAOn = a.isOn, oldBOn = b.isOn
        a.pairing = NSSet(array: pairs.indices.contains(0) ? players.filter { pairs[0].contains($0.playerID) } : [])
        b.pairing = NSSet(array: pairs.indices.contains(1) ? players.filter { pairs[1].contains($0.playerID) } : [])
        a.isOn = pairs.count >= 1
        b.isOn = pairs.count >= 2
        do {
            try managerObjectContext.save()
        } catch {
            a.pairing = oldA; b.pairing = oldB; a.isOn = oldAOn; b.isOn = oldBOn
            return false
        }
        if pairs.count > 2 { fixedPairDefaults.set(extras, forKey: extraPairsKey(uuidString)) }
        else { removeExtraFixedPairs(uuidString: uuidString) }
        if retained.isEmpty { removePausedFixedPairs(uuidString: uuidString) }
        else { fixedPairDefaults.set(pausedData, forKey: pausedPairsKey(uuidString)) }
        return true
    }

    // 最新の登録を読み直し、対象の1組だけを変更する。別ペアの編集を上書きしない。
    func updateFixedPair(original: [Int16]?, replacement: [Int16]?, enabled: Bool, uuidString: String) -> Bool {
        guard var current = loadFixedPairs(uuidString: uuidString),
              var paused = loadPausedFixedPairs(uuidString: uuidString) else { return false }
        if let original {
            let key = Self.fixedPairKey(original)
            guard let index = current.firstIndex(where: { Self.fixedPairKey($0) == key }) else { return false }
            current.remove(at: index)
            paused.remove(key)
            if let replacement { current.insert(replacement, at: index) }
        } else if let replacement { current.append(replacement) }
        else { return false }
        if let replacement {
            let key = Self.fixedPairKey(replacement)
            if enabled { paused.remove(key) } else { paused.insert(key) }
        }
        return saveFixedPairs(current, uuidString: uuidString, pausedPairs: paused)
    }

    func removeExtraFixedPairs(uuidString: String) {
        fixedPairDefaults.removeObject(forKey: extraPairsKey(uuidString))
    }
}
