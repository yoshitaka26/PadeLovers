import SwiftUI

struct StartGameView: View {
    @Binding var path: [HomeView.Screen]
    @StateObject private var model = GameSetupViewModel()

    var body: some View {
        Form {
            Section {
                Picker("参加者の選び方", selection: $model.useRoster) {
                    Text("人数だけで始める").tag(false)
                    Text("名簿から選ぶ").tag(true)
                }
                if model.useRoster {
                    Picker("グループ", selection: $model.groupID) {
                        ForEach(model.groups, id: \.objectID) { group in
                            Text(group.name ?? String(localized: "グループ")).tag(group.id?.uuidString ?? "")
                        }
                    }
                    LabeledContent("選択中") { Text("\(model.selectedCount)人") }
                    HStack {
                        Button("全員選択") { model.selectAllParticipants(true) }
                            .disabled(model.participants.allSatisfy(\.isSelected))
                        Spacer()
                        Button("選択を解除") { model.selectAllParticipants(false) }
                            .disabled(model.selectedCount == 0)
                    }
                    .buttonStyle(.borderless)
                    if model.participants.isEmpty {
                        Text("この名簿にはメンバーがいません。「メンバー」タブで登録するか、人数だけで始められます。")
                            .foregroundStyle(.secondary)
                    }
                    ForEach($model.participants) { $player in
                        Toggle(player.name, isOn: $player.isSelected)
                    }
                } else {
                    Stepper("参加人数 \(model.playerCount)人", value: $model.playerCount, in: 4...21)
                }
            } header: {
                Text("参加者")
            } footer: {
                Text(model.useRoster ? "今日参加するメンバーを選んでください。名簿自体は変更されません。" : "名前の登録は不要です。プレイヤー1、2…の番号で始められます。")
            }
            Section {
                Stepper("使用コート \(model.courtCount)面", value: $model.courtCount, in: 1...model.maximumCourts)
            } header: {
                Text("コート")
            } footer: {
                Text("1面につき4人必要です。参加人数に合わせて最大3面まで使用できます。")
            }
            Section {
                Toggle("試合結果を記録", isOn: $model.recordScores)
            } header: {
                Text("試合記録")
            } footer: {
                Text("オンにすると勝敗やスコアを記録できます。試合は保存され、あとから再開できます。")
            }
            FixedPairFields(players: model.selectedParticipants, pairs: $model.fixedPairs)
            Section {
                LabeledContent("今回の参加") { Text("\(model.selectedCount)人・\(model.courtCount)面") }
                Button(action: start) {
                    Label {
                        Text("組み合わせを作る")
                    } icon: {
                        // Formのアクセント色でアイコンがボタン背景と同化するのを防ぐ。
                        Image(systemName: "play.fill")
                            .foregroundStyle(model.canStart ? Color.white : Color.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!model.canStart)
                if model.selectedCount < 4 {
                    Text("参加者を4人以上選んでください。")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .readableScreen()
        .navigationTitle("新しい試合")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(value: HomeView.Screen.helpTopic(.start)) {
                    Label("使い方", systemImage: "questionmark.circle")
                }
            }
        }
        .onChange(of: model.useRoster) { _, _ in model.fixedPairs = []; model.adjustCourtCount() }
        .onChange(of: model.selectedParticipants.map(\.id)) { _, _ in model.adjustCourtCount() }
        .onChange(of: model.groupID) { _, _ in model.loadParticipants() }
        .onChange(of: model.selectedCount) { _, _ in model.adjustCourtCount() }
        .onAppear {
            model.isStarting = false
            ScreenshotConfiguration.markReady(.start)
        }
        .alert("試合を開始できません", isPresented: Binding(
            get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } }
        )) { Button("閉じる", role: .cancel) { model.errorMessage = nil } }
        message: { Text(model.errorMessage ?? "") }
    }

    private func start() {
        if let id = model.startNormalSession() {
            path.append(.gameStartDefault(padelID: id, showGames: true))
        }
    }
}
