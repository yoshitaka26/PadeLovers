## ビルド情報
- Scheme: PadeLovers
- Bundle ID: com.yoshitaka.PadeLovers
- プロジェクトファイル: PadeLovers.xcworkspace
- 最低対応 iOS バージョン: iOS 17.0
- 検証シミュレーター: iPhone 17 Pro（iOS 26.4）。この環境には iPhone 16 Pro がないため代替する。
- Xcode: 26.4（SportsPairing は Swift 6 対応ツールチェーンが必要。アプリの言語モードは Swift 5 を維持）
- ビルド: `xcodebuild -workspace PadeLovers.xcworkspace -scheme PadeLovers -destination 'platform=iOS Simulator,name=iPhone 17 Pro' build`
- テスト: 上記の `build` を `test` に変更。
- Git・技術方針: ルートの AGENTS.md に従う。
