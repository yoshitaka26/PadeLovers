import SwiftUI

struct HelpTopicDetailView: View {
    let topic: HelpTopic
    let showAllGuides: () -> Void
    @State private var enlargedTopic: HelpTopic?

    var body: some View {
        let content = topic.content
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Label(content.title, systemImage: content.symbol)
                        .font(.title2.bold())
                        .accessibilityAddTraits(.isHeader)
                    Text(content.subtitle)
                        .foregroundStyle(.secondary)
                    Button {
                        enlargedTopic = topic
                    } label: {
                        VStack(spacing: 8) {
                            Image(topic.screenshotAssetName)
                                .resizable()
                                .scaledToFit()
                                .frame(maxHeight: 260)
                                .clipShape(.rect(cornerRadius: 12))
                                .accessibilityHidden(true)
                            Label("画面例を拡大", systemImage: "arrow.up.left.and.arrow.down.right")
                                .font(.subheadline)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("help.enlarge")
                }
                .padding(.vertical, 8)
            }
            Section("操作の手順") {
                ForEach(Array(content.steps.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .top, spacing: 12) {
                        Text((index + 1).formatted())
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(Color.appSpecialRed)
                            .accessibilityHidden(true)
                        Text(step)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.vertical, 6)
                    .accessibilityElement(children: .combine)
                }
            }
            Section {
                DisclosureGroup("補足・注意点") {
                    ForEach(content.notes, id: \.self) { note in
                        Text(note)
                            .font(.subheadline)
                            .padding(.vertical, 4)
                    }
                }
            }
            Section {
                Button(action: showAllGuides) {
                    Label("すべての使い方", systemImage: "list.bullet")
                }
            }
        }
        .listStyle(.insetGrouped)
        .readableScreen()
        .navigationTitle(content.title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $enlargedTopic) { topic in
            HelpScreenshotView(topic: topic)
                .analyticsScreen("help_screenshot")
        }
    }
}
