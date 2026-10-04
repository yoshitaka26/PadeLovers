//
//  MixGameTabView.swift
//  PadeLovers
//
//  Created by Yoshitaka Tanaka on 2023/09/23.
//  Copyright © 2023 Yoshitaka. All rights reserved.
//

import SwiftUI

struct MixGameTabView: View {
    @Binding var path: [HomeView.Screen]
    @StateObject var viewModel: MixGameViewModel
    @State var dismissAlert = false

    var body: some View {
        TabView(selection: $viewModel.tab) {
            PlayerSettingList(viewModel: viewModel)
                .readableScreen()
                .tabItem {
                    Image(systemName: "person.crop.rectangle.stack")
                    Text("設定")
                }
                .tint(nil)
                .tag(MixGameViewModel.MixGameTab.setting)
            GameSettingList(viewModel: viewModel)
                .readableScreen()
                .tabItem {
                    Image(systemName: "figure.tennis")
                    Text("試合")
                }
                .tint(nil)
                .tag(MixGameViewModel.MixGameTab.game)
        }
        .onAppear(perform: {
            UIApplication.shared.isIdleTimerDisabled = true
        })
        .onDisappear(perform: {
            UIApplication.shared.isIdleTimerDisabled = false
        })
        .tint(.appSpecialRed)
        .navigationBarBackButtonHidden(true)
        .navigationTitle(viewModel.tab.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { path.append(.uses) } label: { Label("使い方", systemImage: "questionmark.circle") }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { dismissAlert = true } label: { Label("試合を終了して戻る", systemImage: "house") }
            }
        }
        .alert("この試合を終了しますか？", isPresented: $dismissAlert) {
            Button("キャンセル", role: .cancel) { }
            Button("終了する", role: .destructive) {
                path.removeAll()
            }
        } message: {
            Text("「4人だけ選ぶ」の試合は保存されません。終了すると現在の組み合わせと試合回数は失われます。")
        }
        .customAlert(for: viewModel.alertObject)
        .customToast(for: viewModel.toastObject)
    }
}

struct PlayerSettingList: View {
    @ObservedObject var viewModel: MixGameViewModel

    var body: some View {
        List {
            Section("コート") {
                ForEach(viewModel.courts, id: \.id) { court in
                    CourtCell(court: court)
                }
            }
            Section("プレイヤー") {
                ForEach(viewModel.players, id: \.id) { player in
                    Button {
                        viewModel.playerDetail = player
                    } label: {
                        PlayerCell(player: player)
                    }
                }
            }
        }
        .listStyle(.grouped)
        .sheet(item: $viewModel.playerDetail) { player in
            PlayerDetail(player: player)
                .presentationDetents([.medium, .large])
        }
    }
}

struct PlayerDetail: View {
    @ObservedObject var player: MixGamePlayer

    var body: some View {
        VStack {
            Text(player.name)
            Text("試合数： \(player.playedCount)")
            HStack(spacing: 20) {
                Button(action: {
                    player.minusPlayCount()
                }, label: {
                    Label("試合回数を減らす", systemImage: "minus.circle").labelStyle(.iconOnly)
                })
                .buttonStyle(.bordered)
                Button(action: {
                    player.addPlayCount()
                }, label: {
                    Label("試合回数を増やす", systemImage: "plus.circle").labelStyle(.iconOnly)
                })
                .buttonStyle(.bordered)
            }
        }
    }
}

struct CourtCell: View {
    @ObservedObject var court: MixGameCourt

    var body: some View {
        HStack {
            Text(court.name)
                .font(.subheadline)
            Spacer()
            Toggle("\(court.name)を使用する", isOn: $court.isOn)
                .labelsHidden()
                .disabled(court.switchDisabled)
        }
    }
}

struct PlayerCell: View {
    @ObservedObject var player: MixGamePlayer

    var body: some View {
        HStack {
            Text(player.name)
                .font(.subheadline)
                .foregroundColor(.primary)
            Spacer()
            Toggle("\(player.name)が参加する", isOn: $player.isPlaying)
                .labelsHidden()
                .disabled(player.switchDisabled)
        }
    }
}

struct GameSettingList: View {
    @ObservedObject var viewModel: MixGameViewModel

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                if !viewModel.courts.contains(where: \.isOn) {
                    ContentUnavailableView("使用中のコートがありません", systemImage: "figure.tennis", description: Text("設定タブで使うコートをオンにしてください。"))
                }
                ForEach(viewModel.courts, id: \.id) { court in
                    if court.isOn {
                        GameView(viewModel: viewModel, court: court)
                    }
                }
            }
            .padding()
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .sheet(item: $viewModel.replacePlayerGame) { game in
            ScrollView {
                HStack(spacing: 10) {
                    Button(action: {
                        viewModel.dismissReplacePlayerView()
                    }) {
                        Text("キャンセル")
                            .font(.title3)
                            .frame(minWidth: 100, minHeight: 30)
                    }
                    .buttonStyle(ButtonSecondaryStyle())
                    Button(action: {
                        viewModel.replacePlayers()
                    }) {
                        Text("入れ替え")
                            .font(.title3)
                            .frame(minWidth: 100, minHeight: 30)
                    }
                    .buttonStyle(ButtonPrimaryStyle(
                        disabled: !viewModel.isSelectedTwoPlayersForReplacement)
                    )
                }
                .padding(.vertical, 20)
                HStack(alignment: .top, spacing: 10) {
                    VStack {
                        ForEach(game.players, id: \.id) { playingPlayer in
                            Button(action: {
                                viewModel.selectPlayerFrom(playingPlayer)
                            }) {
                                Text(playingPlayer.name)
                                    .font(.headline)
                                    .frame(minWidth: 100, minHeight: 20)
                            }
                            .buttonStyle(SelectButtonStyle(isSelected: viewModel.isSelectedWithPlayerFrom(playingPlayer)))
                        }
                    }
                    Image(systemName: "arrowshape.right")
                        .resizable()
                        .frame(width: 40, height: 40)
                        .foregroundStyle(Color.appSpecialRed)
                        .padding(.top, 80)
                    VStack {
                        Button(action: {
                            viewModel.selectPlayerToWithRandom()
                        }) {
                            Text("ランダム")
                                .font(.headline)
                                .frame(minWidth: 100, minHeight: 20)
                        }
                        .buttonStyle(SelectButtonStyle(isSelected: viewModel.randomSelection))
                        ForEach(viewModel.replaceablePlayers, id: \.id) { replaceablePlayer in
                            Button(action: {
                                viewModel.selectPlayerTo(replaceablePlayer)
                            }) {
                                Text(replaceablePlayer.name)
                                    .font(.headline)
                                    .frame(minWidth: 100, minHeight: 20)
                            }
                            .buttonStyle(SelectButtonStyle(isSelected: viewModel.isSelectedWithPlayerTo(replaceablePlayer)))
                        }
                    }
                }
                .padding(10)
            }
            .scrollIndicators(.never)
        }
    }
}

struct GameView: View {
    @ObservedObject var viewModel: MixGameViewModel
    @ObservedObject var court: MixGameCourt
    @State private var confirmsCancellation = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(court.name)
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)
            if let game = court.game {
                Text("試合中・4人")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                // ペア未定のモードなので、2対2に見える配置は使わない。
                ForEach(game.players, id: \.id) { player in
                    Label(player.name, systemImage: "person.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 4)
                }
                Button {
                    viewModel.showReplacePlayerView(game)
                } label: {
                    Label("選手を交代", systemImage: "arrow.left.arrow.right")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                Button {
                    viewModel.endGame(court: court)
                } label: {
                    Label("試合終了", systemImage: "checkmark")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                Button("組み合わせを取消", role: .destructive) { confirmsCancellation = true }
                    .frame(minHeight: 44)
            } else {
                Text("次の試合を待っています")
                    .foregroundStyle(.secondary)
                Button {
                    viewModel.setGame(court: court)
                } label: {
                    Label("組み合わせを作る", systemImage: "play.fill")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!viewModel.isAvailable())
                if !viewModel.isAvailable() {
                    Text("待機中の参加者が4人必要です。他の試合を終了するか、設定で参加者を増やしてください。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
        .confirmationDialog("この組み合わせを取り消しますか？", isPresented: $confirmsCancellation, titleVisibility: .visible) {
            Button("組み合わせを取消", role: .destructive) { viewModel.resetGame(court: court) }
            Button("キャンセル", role: .cancel) { }
        } message: {
            Text("試合回数には加算せず、4人を待機状態に戻します。")
        }
    }
}
