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

    // ホームは「新しい試合」を最優先にし、説明文は置かない（詳しい説明は使い方へ）。
    private var playHome: some View {
        ScrollView {
            VStack(spacing: 16) {
                NavigationLink(value: Screen.gameStart) {
                    Label("新しい試合", systemImage: "plus")
                        .font(.title2.bold())
                        .frame(maxWidth: .infinity, minHeight: 96)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.roundedRectangle(radius: 20))
                NavigationLink(value: Screen.randomNumber) {
                    Label("乱数表", systemImage: "tablecells")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 56)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.roundedRectangle(radius: 16))
            }
            .padding()
            .padding(.top, 8)
        }
        .background(Color(.systemGroupedBackground))
        .safeAreaInset(edge: .bottom) {
            // 続きからは補助的な導線なので、1行で画面下に置く。
            if let previous = savedSessions.first, let id = previous.padelID {
                NavigationLink(value: Screen.gameStartDefault(padelID: id, showGames: true)) {
                    HStack {
                        Label("続きから", systemImage: "play.circle.fill")
                            .font(.headline)
                        Spacer()
                        if let date = previous.date {
                            Text(date, format: .dateTime.month().day().hour().minute())
                                .foregroundStyle(.secondary)
                        }
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding()
                    .frame(minHeight: 56)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
                .padding(.horizontal)
                .padding(.bottom, 8)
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
