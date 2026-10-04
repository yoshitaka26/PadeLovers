import SwiftUI

struct SessionFixedPairsView: View {
    let sessionID: String
    @Environment(\.dismiss) private var dismiss
    @State private var pairs: [[Int]] = []
    @State private var players: [GameSetupParticipant] = []
    @State private var pausedPairs: Set<String> = []
    @State private var loaded = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                if loaded { FixedPairFields(players: players, pairs: $pairs, pausedPairs: $pausedPairs, allowsPause: true) }
                if let error { Text(error).foregroundStyle(.red) }
            }
            .tint(.appSpecialRed)
            .navigationTitle("固定ペア")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("キャンセル") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        guard CoreDataManager.shared.saveFixedPairs(pairs.map { $0.map { Int16($0) } }, uuidString: sessionID, pausedPairs: pausedPairs) else {
                            error = "保存できませんでした。選手の重複や設定内容をご確認ください。"; return
                        }
                        NotificationCenter.default.post(name: .updateDataNotificationByEditPair, object: nil)
                        dismiss()
                    }
                    .disabled(!loaded)
                }
            }
            .onAppear {
                guard !loaded else { return }
                let storage = CoreDataManager.shared
                guard let saved = storage.loadFixedPairs(uuidString: sessionID),
                      let paused = storage.loadPausedFixedPairs(uuidString: sessionID) else {
                    error = "固定ペアを読み込めませんでした。既存の設定は変更していません。"; return
                }
                players = storage.loadAllPlayers(uuidString: sessionID).map {
                    GameSetupParticipant(id: Int($0.playerID), name: ($0.name ?? "選手") + ($0.isPlaying ? "" : "（休憩中）"), isMale: $0.gender, isSelected: $0.isPlaying)
                }
                pairs = saved.map { $0.map(Int.init) }
                pausedPairs = paused
                loaded = true
            }
        }
    }
}
