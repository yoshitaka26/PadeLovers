//
//  DefaultGameTabView.swift
//  PadeLovers
//
//  Created by Yoshitaka Tanaka on 2024/01/08.
//  Copyright © 2024 Yoshitaka. All rights reserved.
//

import SwiftUI

struct DefaultGameTabView: View {
    @Binding var path: [HomeView.Screen]
    @State private var selection: Screen = .gameSetting
    @State private var showAlert = false
    var groupID: String?
    var padelID: UUID?

    init(path: Binding<[HomeView.Screen]>, groupID: String? = nil, padelID: UUID? = nil, startWithGames: Bool = false) {
        self._path = path
        self.groupID = groupID
        self.padelID = padelID
        self._selection = State(initialValue: ScreenshotConfiguration.scenario == .standings ? .gameResult : (startWithGames ? .gameData : .gameSetting))
        // 設定タブを開く前でも、既存のUIKit画面が正しいセッションを読み込めるようにする。
        if let padelID { UserDefaultsUtil.shared.padelID = padelID.uuidString }
    }

    enum Screen {
        case gameSetting, gameData, gameResult

        var helpContext: HelpTopic.Context {
            switch self {
            case .gameSetting: .setup
            case .gameData: .matches
            case .gameResult: .records
            }
        }

        var title: LocalizedStringKey {
            switch self {
            case .gameSetting:
                "試合設定"
            case .gameData:
                "試合組合せ"
            case .gameResult:
                "記録"
            }
        }
    }

    var body: some View {
        TabView(selection: $selection) {
            GameViewSettingRepresentable(groupID: groupID, padelID: padelID)
                .readableScreen()
                .analyticsScreen("game_setting")
                .ignoresSafeArea(.container, edges: .bottom)
                .tabItem {
                    Image(systemName: "person.crop.rectangle.stack")
                    Text("試合設定")
                }
                .tag(Screen.gameSetting)
            GameDataRepresentable()
                .readableScreen()
                .analyticsScreen("game_data")
                .ignoresSafeArea(.container, edges: .bottom)
                .tabItem {
                    Image(systemName: "person.3")
                    Text("試合組合せ")
                }
                .tag(Screen.gameData)
            GameResultRepresentable()
                .readableScreen()
                .analyticsScreen("game_result")
                .ignoresSafeArea(.container, edges: .bottom)
                .tabItem {
                    Image(systemName: "doc.text.magnifyingglass")
                    Text("記録")
                }
                .tag(Screen.gameResult)
        }
        .tint(Color.appSpecialRed)
        .navigationBarBackButtonHidden(true)
        .navigationTitle(selection.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { path.append(.contextualHelp(selection.helpContext)) } label: { Label("使い方", systemImage: "questionmark.circle") }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAlert = true } label: { Label("試合を保存して戻る", systemImage: "house") }
            }
        }
        .alert("ホームに戻りますか？", isPresented: $showAlert, actions: {
            Button("キャンセル", role: .cancel) { }
            Button("保存して戻る") {
                path.removeAll()
            }
        }, message: {
            Text("試合は保存されます。ホームの「続きから」で再開できます。")
        })
    }
}

struct GameViewSettingRepresentable: UIViewControllerRepresentable {
    var groupID: String?
    var padelID: UUID?

    func makeUIViewController(context: Context) -> UIViewController {
        return GameViewSettingViewController.make(groupID: groupID, padelId: padelID?.uuidString)
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) { }
}

struct GameDataRepresentable: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController {
        let viewController = UIStoryboard(name: "GameData", bundle: nil).instantiateInitialViewController() as! GameDataTableViewController
        return viewController
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) { }
}

struct GameResultRepresentable: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController {
        return MatchResultsViewController(sessionID: UserDefaultsUtil.shared.padelID ?? "")
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) { }
}
