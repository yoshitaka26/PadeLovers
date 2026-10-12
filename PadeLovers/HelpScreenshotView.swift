import SwiftUI

/// 実画面の画像は操作用UIと混同させず、拡大して細部を読めるようにする。
struct HelpScreenshotView: View {
    let topic: HelpTopic
    @Environment(\.dismiss) private var dismiss
    @State private var zoom = 1.0

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Text("画像は操作例です。名前や人数は実際の設定と異なります。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)
                GeometryReader { geometry in
                    ScrollView([.horizontal, .vertical]) {
                        Image(topic.screenshotAssetName)
                            .resizable()
                            .scaledToFit()
                            .frame(width: geometry.size.width * zoom)
                            .accessibilityLabel(Text(topic.content.title))
                    }
                }
                // ピンチ操作が難しい利用者も、標準のステッパーで拡大できる。
                Stepper(value: $zoom, in: 1...3, step: 0.5) {
                    VStack(alignment: .leading) {
                        Text("画像の大きさ")
                        Text(zoom, format: .percent.precision(.fractionLength(0)))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .accessibilityValue(zoom.formatted(.percent.precision(.fractionLength(0))))
                .padding()
            }
            .navigationTitle("画面例")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
        }
    }
}
