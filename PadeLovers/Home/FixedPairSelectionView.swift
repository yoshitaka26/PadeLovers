import SwiftUI

struct FixedPairSelectionView: View {
    let players: [GameSetupParticipant]
    let unavailableIDs: Set<Int>
    let isEditing: Bool
    let originalPair: [Int]
    let onSave: ([Int], Bool) -> String?
    let onDelete: (() -> String?)?
    @Environment(\.dismiss) private var dismiss
    @State private var selected: [Int]
    @State private var enabled: Bool
    @State private var error: String?
    @State private var confirmsDeletion = false

    init(players: [GameSetupParticipant], unavailableIDs: Set<Int>, initialPair: [Int], enabled: Bool,
         onSave: @escaping ([Int], Bool) -> String?, onDelete: (() -> String?)?) {
        self.players = players
        self.unavailableIDs = unavailableIDs
        self.isEditing = !initialPair.isEmpty
        self.originalPair = initialPair
        self.onSave = onSave
        self.onDelete = onDelete
        _selected = State(initialValue: initialPair)
        _enabled = State(initialValue: enabled)
    }

    var body: some View {
        Form {
            Section {
                Group {
                    if selected.isEmpty {
                        Text("まだ選ばれていません")
                    } else {
                        Text(selected.map { name($0) }.joined(separator: " ＋ "))
                    }
                }
                .font(.headline)
                Text("選択済みの人をタップすると選び直せます。")
                    .font(.subheadline).foregroundStyle(.secondary)
            } header: { Text("選択したメンバー・\(selected.count)/2人") }

            Section {
                Toggle(isOn: $enabled) {
                    Label("この2人を固定する", systemImage: enabled ? "lock.fill" : "lock.open")
                }
            } footer: {
                Text("オフでも登録は残ります。保存後、次に作る組み合わせから反映します。進行中の試合は変わりません。")
            }

            Section("メンバーを2人選ぶ") {
                ForEach(players) { player in
                    let checked = selected.contains(player.id)
                    let unavailable = unavailableIDs.contains(player.id)
                    Button {
                        if checked { selected.removeAll { $0 == player.id } }
                        else if selected.count < 2 { selected.append(player.id) }
                    } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(player.name)
                                if unavailable { Text("別のペアに登録済み").font(.caption).foregroundStyle(.secondary) }
                            }
                            Spacer()
                            if checked { Image(systemName: "checkmark.circle.fill") }
                        }
                        .foregroundStyle(unavailable || (!checked && selected.count == 2) ? Color.secondary : Color.primary)
                        .frame(minHeight: 44)
                    }
                    .disabled(unavailable || (!checked && selected.count == 2))
                    .accessibilityLabel(player.name)
                    .accessibilityValue(checked ? "選択済み" : (unavailable ? "別のペアに登録済み" : ""))
                }
            }

            if let error { Section { Text(error).foregroundStyle(.red) } }
            if let onDelete {
                Section {
                    Button("このペアの登録を削除", role: .destructive) { confirmsDeletion = true }
                        .confirmationDialog("\(originalPair.map { name($0) }.joined(separator: " ＋ "))のペア登録を削除しますか？", isPresented: $confirmsDeletion, titleVisibility: .visible) {
                            Button("登録を削除", role: .destructive) {
                                if let message = onDelete() { error = message }
                                else { dismiss() }
                            }
                        } message: { Text("選手や試合記録は削除しません。固定を一時的に外すだけなら、スイッチをオフにしてください。") }
                }
            }
        }
        .navigationTitle(isEditing ? "ペアを編集" : "ペアを追加")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(isEditing ? "変更を保存" : "追加") {
                    if let message = onSave(selected, enabled) { error = message }
                    else { dismiss() }
                }
                .disabled(selected.count != 2)
            }
        }
    }

    private func name(_ id: Int) -> String { players.first { $0.id == id }?.name ?? String(localized: "選手") }
}
