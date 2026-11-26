import SwiftUI

struct HomeView: View {
    @State private var path: [Screen] = ScreenshotConfiguration.initialPath
    @State private var tab = HomeTab.play
    @State private var savedSessions: [Padel] = []

    enum Screen: Hashable {
        case gameSetting, gameRecord, gameStart, randomNumber, uses, mainSetting, savedSessions
        case contextualHelp(HelpTopic.Context), helpTopic(HelpTopic)
        case gameStartDefault(groupID: String? = nil, padelID: UUID? = nil, showGames: Bool = false)
    }

    private enum HomeTab: String {
        case play, members, records

        // ナビゲーションタイトルは言語設定に合わせて表示する
        var title: LocalizedStringKey {
            switch self {
            case .play: "試合"
            case .members: "メンバー・コート"
            case .records: "記録"
            }
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            TabView(selection: $tab) {
                playHome
                    .readableScreen()
                    .analyticsScreen("home")
                    .tabItem { Label("試合", systemImage: "figure.tennis") }
                    .tag(HomeTab.play)
                CommonDataView()
                    .analyticsScreen("members")
                    .tabItem { Label("メンバー", systemImage: "person.2") }
                    .tag(HomeTab.members)
                records
                    .readableScreen()
                    .analyticsScreen("records")
                    .tabItem { Label("記録", systemImage: "clock") }
                    .tag(HomeTab.records)
            }
            .navigationTitle(tab.title)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink(value: Screen.mainSetting) {
                        Label("設定", systemImage: "gearshape")
                    }
                }
            }
            .onAppear(perform: reloadSessions)
            .onChange(of: tab) { _, _ in reloadSessions() }
            .onChange(of: path) { _, newPath in
                if newPath.isEmpty {
                    reloadSessions()
                }
            }
            .navigationDestination(for: Screen.self) { screen in
                switch screen {
                case .gameStart:
                    StartGameView(path: $path)
                        .analyticsScreen("game_start")
                case let .gameStartDefault(groupID, padelID, showGames):
                    DefaultGameTabView(path: $path, groupID: groupID, padelID: padelID, startWithGames: showGames)
                case .gameSetting: CommonDataView().navigationTitle("メンバー・コート").analyticsScreen("members")
                case .gameRecord: PadelDataView(onOpen: openSavedSession).navigationTitle("記録").analyticsScreen("records")
                case .randomNumber: RandomNumberTableView().navigationTitle("乱数表").analyticsScreen("random_number")
                case .uses: HowToUseView().navigationTitle("使い方").analyticsScreen("how_to_use")
                case let .contextualHelp(context): HowToUseView(context: context).analyticsScreen("how_to_use")
                case let .helpTopic(topic): HelpTopicDetailView(topic: topic, showAllGuides: showAllHelp).analyticsScreen("help_topic")
                case .mainSetting: MainSettingView().navigationTitle("設定").analyticsScreen("settings")
                case .savedSessions: sessionList.analyticsScreen("saved_sessions")
                }
            }
        }
        .tint(.appSpecialRed)
    }

    private func showAllHelp() {
        // 説明画面を積み重ねず、元の操作画面へ戻れる深さを維持する。
        guard !path.isEmpty else { return }
        path.removeLast()
        if path.last == .uses { return }
        if let last = path.last, case .contextualHelp = last {
            path[path.count - 1] = .uses
        } else {
            path.append(.uses)
        }
    }

    private var playHome: some View {
        List {
            if let previous = savedSessions.first, let id = previous.padelID {
                Section("前回の試合") {
                    NavigationLink(value: Screen.gameStartDefault(padelID: id, showGames: true)) {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("続きから", systemImage: "play.circle.fill")
                                .font(.headline)
                            sessionDescription(previous)
                        }
                        .padding(.vertical, 8)
                    }
                    NavigationLink("保存した試合を選ぶ", value: Screen.savedSessions)
                }
            }
            Section {
                VStack(alignment: .leading, spacing: 16) {
                    Text("集まったら、すぐに試合。")
                        .font(.title2.bold())
                    Text("人数だけでも、いつものメンバーでも。参加者とコートを選んで組み合わせを作れます。")
                        .foregroundStyle(.secondary)
                    NavigationLink(value: Screen.gameStart) {
                        Label("新しく試合を始める", systemImage: "plus")
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(.vertical, 8)
            }
            Section("番号で手軽に") {
                NavigationLink(value: Screen.randomNumber) {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("乱数表を使う", systemImage: "tablecells")
                            .font(.headline)
                        Text("4〜16人の対戦表を、名前の登録なしで作成")
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 8)
                }
            }
        }
    }

    @ViewBuilder private var records: some View {
        if savedSessions.isEmpty {
            ContentUnavailableView {
                Label("まだ試合の記録がありません", systemImage: "clock")
            } description: {
                Text("終了した試合は、ここから振り返れます。")
            } actions: {
                Button("試合を始める") { tab = .play; path.append(.gameStart) }
                    .buttonStyle(.borderedProminent)
            }
        } else {
            PadelDataView(onOpen: openSavedSession)
        }
    }

    private var sessionList: some View {
        List {
            ForEach(savedSessions, id: \.objectID) { session in
                if let id = session.padelID {
                    NavigationLink(value: Screen.gameStartDefault(padelID: id, showGames: true)) {
                        sessionDescription(session)
                    }
                }
            }
        }
        .readableScreen()
        .navigationTitle("保存した試合")
    }

    private func sessionDescription(_ session: Padel) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if let date = session.date { Text(date, format: .dateTime.year().month().day().hour().minute()) }
            let games = session.games?.array as? [Game] ?? []
            Text("終了 \(games.filter(\.isEnd).count)試合・進行中 \(games.filter { !$0.isEnd }.count)試合")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private func openSavedSession(_ id: UUID) {
        path.append(.gameStartDefault(padelID: id, showGames: true))
    }

    private func reloadSessions() {
        savedSessions = CoreDataManager.shared.loadAllPadelNew().filter { $0.padelID != nil }
    }
}
