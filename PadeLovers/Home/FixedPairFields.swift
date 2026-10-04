import SwiftUI

struct FixedPairFields: View {
    let players: [GameSetupParticipant]
    @Binding var pairs: [[Int]]
    @State private var first = -1
    @State private var second = -1

    private var available: [GameSetupParticipant] {
        let used = Set(pairs.flatMap { $0 })
        return players.filter { !used.contains($0.id) }
    }

    var body: some View {
        Section {
            if pairs.isEmpty { Text("固定ペアなし").foregroundStyle(.secondary) }
            ForEach(Array(pairs.enumerated()), id: \.offset) { index, pair in
                HStack {
                    Text(pair.map { id in players.first { $0.id == id }?.name ?? "不明な選手" }.joined(separator: " ＋ "))
                    Spacer()
                    Button(role: .destructive) { pairs.remove(at: index) } label: {
                        Label("固定ペア\(index + 1)を解除", systemImage: "minus.circle")
                            .labelStyle(.iconOnly)
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(.borderless)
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
            Text("同じ人を複数のペアには登録できません。最大\(min(10, players.count / 2))組です。片方が休憩中・試合中なら相方も待機します。変更は次に作る組み合わせから反映されます。")
        }
        .onChange(of: first) { _, value in if second == value { second = -1 } }
        .onChange(of: available.map(\.id)) { _, ids in
            if !ids.contains(first) { first = -1 }
            if !ids.contains(second) { second = -1 }
        }
    }
}
