import SwiftUI

struct HowToUseView: View {
    var context: HelpTopic.Context = .general
    @State private var searchText = ""

    private var isSearching: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var matches: [HelpTopic] {
        HelpTopic.allCases.filter { $0.matches(searchText) }
    }

    var body: some View {
        List {
            if !isSearching {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("何をしたいですか？")
                            .font(.title2.bold())
                            .accessibilityAddTraits(.isHeader)
                        Text("画面を見ながら、必要な操作だけ確認できます。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                Section(context == .general ? String(localized: "まずはこちら") : String(localized: "この画面でよく使う項目")) {
                    ForEach(context.topics) { topic in
                        topicLink(topic)
                    }
                }
                Section("ほかの使い方") {
                    ForEach(HelpTopic.allCases.filter { !context.topics.contains($0) }) { topic in
                        topicLink(topic)
                    }
                }
            } else {
                ForEach(matches) { topic in
                    topicLink(topic)
                }
            }
        }
        .listStyle(.insetGrouped)
        .overlay {
            if isSearching && matches.isEmpty {
                ContentUnavailableView {
                    Label("検索に一致する項目がありません", systemImage: "magnifyingglass")
                } description: {
                    Text("別の言葉で検索するか、検索を消して一覧をご覧ください。")
                } actions: {
                    Button("すべての使い方") { searchText = "" }
                }
            }
        }
        .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("例：交代、固定ペア、スコア"))
        .readableScreen()
        .navigationTitle("使い方")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func topicLink(_ topic: HelpTopic) -> some View {
        let content = topic.content
        return NavigationLink(value: HomeView.Screen.helpTopic(topic)) {
            HStack(spacing: 16) {
                Image(systemName: content.symbol)
                    .font(.title2)
                    .foregroundStyle(Color.appSpecialRed)
                    .frame(width: 44, height: 44)
                    .background(Color.appSpecialRed.opacity(0.1), in: .rect(cornerRadius: 12))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text(content.title)
                        .font(.headline)
                    Text(content.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }
        }
        .accessibilityIdentifier("help.topic.\(topic.rawValue)")
    }
}

#Preview {
    NavigationStack { HowToUseView() }
}
