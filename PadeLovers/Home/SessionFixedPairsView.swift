import SwiftUI

struct SessionFixedPairsView: View {
    let sessionID: String
    @Environment(\.dismiss) private var dismiss
    @State private var pairs: [[Int]] = []
    @State private var players: [GameSetupParticipant] = []
    @State private var pausedPairs: Set<String> = []
    @State private var loaded = false
    @State private var error: String?
    @State private var editingPair: [Int] = []
    @State private var showsEditor = false

    var body: some View {
        NavigationStack {
            List {
                if loaded {
                    Section {
                        if pairs.isEmpty {
                            ContentUnavailableView("固定ペアはありません", systemImage: "person.2", description: Text("いつも一緒に組む2人を登録できます。"))
                        }
                        ForEach(pairs, id: \.self) { pair in
                            let enabled = !pausedPairs.contains(key(pair))
                            Button { editingPair = pair; showsEditor = true } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: enabled ? "lock.fill" : "lock.open")
                                        .foregroundStyle(.secondary)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(pair.map { name($0) }.joined(separator: " ＋ ")).foregroundStyle(.primary)
                                        Text(enabled ? "固定オン・2人とも候補のとき適用" : "固定オフ・登録は保持").font(.subheadline).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                                }.frame(minHeight: 44)
                            }
                        }
                        Button("ペアを追加", systemImage: "plus") { editingPair = []; showsEditor = true }
                            .disabled(pairs.count >= 10 || players.count - pairs.count * 2 < 2)
                    } header: { Text("登録済み・\(pairs.count)組") } footer: {
                        Text("ペアをタップしてメンバーや固定のオン／オフを変更できます。変更は各編集画面で保存します。")
                    }
                }
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle("固定ペア")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("完了") { dismiss() } }
            }
            .navigationDestination(isPresented: $showsEditor) {
                FixedPairSelectionView(
                    players: players,
                    unavailableIDs: Set(pairs.filter { $0 != editingPair }.flatMap { $0 }),
                    initialPair: editingPair,
                    enabled: !pausedPairs.contains(key(editingPair)),
                    onSave: { selected, enabled in save(original: editingPair, replacement: selected, enabled: enabled) },
                    onDelete: editingPair.isEmpty ? nil : { save(original: editingPair, replacement: nil, enabled: false) }
                )
                .analyticsScreen("fixed_pair_edit")
            }
            .onAppear { if !loaded { reload() } }
            .analyticsScreen("session_fixed_pairs")
        }
        // 編集中のスワイプ終了による入力の消失を防ぐ。戻る操作では下書きを破棄できる。
        .tint(.appSpecialRed)
        .interactiveDismissDisabled(showsEditor)
    }

    private func key(_ pair: [Int]) -> String { CoreDataManager.fixedPairKey(pair.map { Int16($0) }) }
    private func name(_ id: Int) -> String { players.first { $0.id == id }?.name ?? String(localized: "選手") }

    private func reload() {
        let storage = CoreDataManager.shared
        guard let saved = storage.loadFixedPairs(uuidString: sessionID),
              let paused = storage.loadPausedFixedPairs(uuidString: sessionID) else {
            error = String(localized: "固定ペアを読み込めませんでした。設定は変更していません。")
            loaded = false
            return
        }
        players = storage.loadAllPlayers(uuidString: sessionID).map {
            let name = $0.name ?? String(localized: "選手")
            return GameSetupParticipant(id: Int($0.playerID), name: $0.isPlaying ? name : String(localized: "\(name)（休憩中）"), isSelected: $0.isPlaying)
        }
        pairs = saved.map { $0.map(Int.init) }
        pausedPairs = paused
        error = nil
        loaded = true
    }

    private func save(original: [Int], replacement: [Int]?, enabled: Bool) -> String? {
        let storage = CoreDataManager.shared
        guard storage.updateFixedPair(
            original: original.isEmpty ? nil : original.map { Int16($0) },
            replacement: replacement?.map { Int16($0) }, enabled: enabled, uuidString: sessionID
        ) else {
            return String(localized: "保存できませんでした。設定が変わった可能性があります。一度戻って開き直してください。")
        }
        reload()
        NotificationCenter.default.post(name: .updateDataNotificationByEditPair, object: nil)
        return nil
    }
}
