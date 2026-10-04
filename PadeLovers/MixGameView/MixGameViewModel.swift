//
//  MixGameViewModel.swift
//  PadeLovers
//
//  Created by Yoshitaka Tanaka on 2023/09/23.
//  Copyright © 2023 Yoshitaka. All rights reserved.
//

import Combine

@MainActor
final class MixGameViewModel: ObservableObject {
    @Published var tab: MixGameTab = .setting
    @Published var replacePlayerGame: MixGameMatchGame?

    @Published var replaceFrom: MixGamePlayer?
    @Published var replaceTo: MixGamePlayer?
    @Published var randomSelection = false

    var alertObject = AlertObject()
    var toastObject = ToastObject()

    enum MixGameTab {
        case setting
        case game

        var title: String {
            switch self {
            case .setting:
                "設定"
            case .game:
                "試合"
            }
        }
    }

    @Published var players: [MixGamePlayer] = []
    @Published var matchGame: [MixGameMatchGame] = []
    @Published var courts: [MixGameCourt] = []

    @Published var playerDetail: MixGamePlayer?

    var cancellables = Set<AnyCancellable>()

    convenience init(groupID: String) {
        let players = CoreDataManager.shared.loadMasterPlayers(groupID: groupID)
            .sorted { $0.order < $1.order }
            .map { MixGamePlayer(id: Int($0.order), name: $0.name ?? "ゲスト", isMale: $0.gender) }
        self.init(players: players, courts: UserDefaultsUtil.shared.courtNames.map { MixGameCourt(name: $0) })
    }

    init(players: [MixGamePlayer], courts: [MixGameCourt]) {
        self.players = players
        self.courts = courts
        self.players.forEach { player in
            player.$isPlaying.dropFirst().sink { [weak self] isPlaying in
                if isPlaying == true {
                    player.fixCount(newValue: self?.getMinCount() ?? 0)
                    if player.playedCount > 0 {
                        self?.toastObject.showToast(text: "試合数\(player.playedCount)回で参加しました")
                    }
                }
            }.store(in: &cancellables)
        }
    }
    
    // 入れ替え画面用
    var replaceablePlayers: [MixGamePlayer] {
        playingPlayers.filter { !$0.isOnGame }
    }

    var isSelectedTwoPlayersForReplacement: Bool {
        replaceFrom != nil && (replaceTo != nil || randomSelection)
    }

    func isSelectedWithPlayerFrom(_ player: MixGamePlayer) -> Bool {
        replaceFrom?.id == player.id
    }

    func selectPlayerFrom(_ player: MixGamePlayer) {
        replaceFrom = player
    }

    func isSelectedWithPlayerTo(_ player: MixGamePlayer) -> Bool {
        replaceTo?.id == player.id
    }

    func selectPlayerTo(_ player: MixGamePlayer) {
        randomSelection = false
        replaceTo = player
    }

    func selectPlayerToWithRandom() {
        replaceTo = nil
        randomSelection = true
    }

    func replacePlayers() {
        guard let replacePlayerGame,
              let replaceFrom else { return }
        if let replaceTo {
            replacePlayerGame.replacePlayer(from: replaceFrom, to: replaceTo)
        } else if randomSelection {
            if let player = replaceablePlayers.randomElement() {
                replacePlayerGame.replacePlayer(from: replaceFrom, to: player)
            }
        } else {
            assertionFailure("ありえない")
        }

        dismissReplacePlayerView()
        toastObject.showToast(text: "入れ替えました")
    }

    func showReplacePlayerView(_ game: MixGameMatchGame) {
        replacePlayerGame = game
    }

    func dismissReplacePlayerView() {
        replacePlayerGame = nil
        replaceFrom = nil
        replaceTo = nil
        randomSelection = false
    }

    func isAvailable() -> Bool {
        return players.filter { $0.isPlaying && !$0.isOnGame }.count >= 4
    }

    func setGame(court: MixGameCourt) {
        guard court.isOn, court.game == nil else { return }
        let available = players.filter { $0.isPlaying && !$0.isOnGame }
        let participants = available.map {
            PairingParticipant(id: $0.id, playCount: $0.playedCount, partnerCounts: $0.encounterCounts)
        }
        guard let result = try? SportsPairingAdapter.makeMatch(participants: participants, groupOnly: true) else {
            toastObject.showToast(text: "参加可能なプレイヤーを4人以上選んでください")
            return
        }
        let selected = result.ids.compactMap { id in available.first { $0.id == id } }
        selected.forEach { $0.startGame() }
        matchGame.append(court.setGame(players: selected))
    }

    func resetGame(court: MixGameCourt) {
        let gameID = court.gameId
        court.resetGame()
        matchGame.removeAll(where: { $0.id == gameID })
        toastObject.showToast(text: "取消しました")
    }

    func endGame(court: MixGameCourt) {
        alertObject.showDouble(
            title: "試合を終了しますか？",
            message: nil,
            actionText: "終了",
            action: {
                court.finishGame(totalPlayers: self.playingPlayers.map { $0.id })
                self.toastObject.showToast(text: "終了しました")
            }
        )
    }

    private var playingPlayers: [MixGamePlayer] {
        players.filter { $0.isPlaying }
    }

    private func getMinCount() -> Int {
        var candidates = playingPlayers
        return candidates
            .map { $0.playedCount }
            .min() ?? 0
    }

}
