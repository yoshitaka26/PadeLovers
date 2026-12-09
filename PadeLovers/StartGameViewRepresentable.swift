import SwiftUI

struct StartGameView: View {
    @Binding var path: [HomeView.Screen]
    @StateObject private var model = GameSetupViewModel()

    @State private var showsFixedPairs = false

    // 説明文は置かず、必要な詳細は右上の使い方に任せる。主ボタンは画面下に固定する。
    var body: some View {
        Form {
            Section {
                Picker("参加者", selection: $model.useRoster) {
                    Text("人数だけ").tag(false)
                    Text("名簿から").tag(true)
                }
                .pickerStyle(.segmented)
                if model.useRoster {
                    Picker("グループ", selection: $model.groupID) {
                        ForEach(model.groups, id: \.objectID) { group in
                            Text(group.name ?? String(localized: "グループ")).tag(group.id?.uuidString ?? "")
                        }
                    }
                } else {
                    Stepper(value: $model.playerCount, in: 4...21) {
                        valueRow("人数", value: "\(model.playerCount)人")
                    }
                }
            }
            Section {
                Stepper(value: $model.courtCount, in: 1...model.maximumCourts) {
                    valueRow("コート", value: "\(model.courtCount)面")
                }
                Button { showsFixedPairs = true } label: {
                    HStack {
                        valueRow("固定ペア", value: model.fixedPairs.isEmpty ? String(localized: "なし") : String(localized: "\(model.fixedPairs.count)組"))
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
                .foregroundStyle(.primary)
                Toggle("結果を記録", isOn: $model.recordScores)
            }
            if model.useRoster {
                // 名簿の一覧は長くなるので最後に置き、コートや固定ペアが埋もれないようにする。
                Section {
                    if model.participants.isEmpty {
                        Text("メンバーがいません")
                            .foregroundStyle(.secondary)
                    } else {
                        HStack {
                            Button("全員選択") { model.selectAllParticipants(true) }
                                .disabled(model.participants.allSatisfy(\.isSelected))
                            Spacer()
                            Button("選択を解除") { model.selectAllParticipants(false) }
                                .disabled(model.selectedCount == 0)
                        }
                        .buttonStyle(.borderless)
                    }
                    ForEach($model.participants) { $player in
                        Toggle(player.name, isOn: $player.isSelected)
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 8) {
                if model.selectedCount < 4 {
                    Text("4人以上で作れます")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Button(action: start) {
                    Label("組み合わせを作る", systemImage: "play.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.roundedRectangle(radius: 16))
                .disabled(!model.canStart)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(.bar)
        }
        .navigationDestination(isPresented: $showsFixedPairs) {
            Form {
                FixedPairFields(players: model.selectedParticipants, pairs: $model.fixedPairs)
            }
            .readableScreen()
            .navigationTitle("固定ペア")
            .navigationBarTitleDisplayMode(.inline)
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

    private func valueRow(_ title: LocalizedStringKey, value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
    }

    private func start() {
        if let id = model.startNormalSession() {
            path.append(.gameStartDefault(padelID: id, showGames: true))
        }
    }
}
