import SwiftUI

struct FixedPairFields: View {
    let players: [GameSetupParticipant]
    @Binding var pairs: [[Int]]
    @Binding var pausedPairs: Set<String>
    var allowsPause = false
    @State private var first = -1
    @State private var second = -1

    init(players: [GameSetupParticipant], pairs: Binding<[[Int]]>, pausedPairs: Binding<Set<String>> = .constant([]), allowsPause: Bool = false) {
        self.players = players
        self._pairs = pairs
        self._pausedPairs = pausedPairs
        self.allowsPause = allowsPause
    }

    private var available: [GameSetupParticipant] {
        let used = Set(pairs.flatMap { $0 })
        return players.filter { !used.contains($0.id) }
    }

    var body: some View {
        Section {
            if pairs.isEmpty { Text("固定ペアなし").foregroundStyle(.secondary) }
            ForEach(Array(pairs.enumerated()), id: \.offset) { index, pair in
                let key = CoreDataManager.fixedPairKey(pair.map { Int16($0) })
                let names = pair.map { id in players.first { $0.id == id }?.name ?? String(localized: "不明な選手") }.joined(separator: " ＋ ")
                VStack(alignment: .leading, spacing: 8) {
                    Text(names)
                    if allowsPause {
                        Label(pausedPairs.contains(key) ? "一時停止中" : "固定が有効", systemImage: pausedPairs.contains(key) ? "lock.open" : "lock.fill")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        if allowsPause {
                            Button(pausedPairs.contains(key) ? "固定を再開" : "一時停止") {
                                if pausedPairs.contains(key) { pausedPairs.remove(key) }
                                else { pausedPairs.insert(key) }
                            }
                            .accessibilityLabel(pausedPairs.contains(key) ? "\(names)の固定を再開" : "\(names)の固定を一時停止")
                        }
                        Spacer()
                        Button("登録を削除", role: .destructive) {
                            pausedPairs.remove(key)
                            pairs.remove(at: index)
                        }
                        .accessibilityLabel("\(names)の固定ペア登録を削除")
                    }
                    .buttonStyle(.borderless)
                    .frame(minHeight: 44)
                }
            }
            if available.count >= 2 && pairs.count < 10 {
                Picker("1人目", selection: $first) {
                    Text("選んでください").tag(-1)
                    ForEach(available) { player in Text(player.name).tag(player.id) }
                }
                Picker("2人目", selection: $second) {
                    Text("選んでください").tag(-1)
                    ForEach(available.filter { $0.id != first }) { player in Text(player.name).tag(player.id) }
                }
                Button("この2人を固定する", systemImage: "person.2.fill") {
                    pairs.append([first, second])
                    first = -1; second = -1
                }
                .disabled(first == second || !available.contains { $0.id == first } || !available.contains { $0.id == second })
            }
        } header: {
            Text("固定ペア・\(pairs.count)組")
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                if allowsPause {
                    Text("一時停止は再開するまで続きます。保存すると次の組み合わせから反映され、進行中の試合は変わりません。")
                }
                Text("同じ人を複数のペアには登録できません。最大\(min(10, players.count / 2))組です。固定は2人とも組み合わせ候補にいる場合だけ適用します。片方が休憩中・試合中でも、もう片方は単独で出場できます。変更は次に作る組み合わせから反映されます。")
            }
        }
        .onChange(of: first) { _, value in if second == value { second = -1 } }
        .onChange(of: available.map(\.id)) { _, ids in
            if !ids.contains(first) { first = -1 }
            if !ids.contains(second) { second = -1 }
        }
    }
}
