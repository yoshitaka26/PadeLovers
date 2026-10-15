//
//  MainSettingViewRepresentable.swift
//  PadeLovers
//
//  Created by Yoshitaka Tanaka on 2024/01/08.
//  Copyright © 2024 Yoshitaka. All rights reserved.
//

import SwiftUI

struct MainSettingView: View {
    var body: some View {
        VStack {
            SettingView()
        }
    }
}

struct SettingView: View {
    var body: some View {
        List {
            Section {
                NavigationLink(value: HomeView.Screen.uses) {
                    Label("使い方", systemImage: "questionmark.circle")
                }
            }

            Section(header: Text("お問い合わせ")) {
                HStack {
                    Text("アプリレビュー")
                    Spacer()
                    Button(action: {
                        // ユーザー自身が押した操作なので、OS が表示を見送る可能性のあるシステムの依頼は使わず、必ず投稿ページを開く。
                        ReviewRequestCoordinator.shared.openWriteReviewPage()
                    }, label: {
                        Text("協力する")
                    })
                    .buttonStyle(ButtonTertiaryStyle())
                }
                HStack {
                    Text("機能追加")
                    Spacer()
                    Button(action: {
                        guard let writeReviewURL = URL(string: "https://forms.gle/AGtCksQemqAjWCA9A")
                        else { return }

                        if UIApplication.shared.canOpenURL(writeReviewURL) {
                            UIApplication.shared.open(writeReviewURL, options: [:], completionHandler: nil)
                        }
                    }, label: {
                        Text("要望する")
                    })
                    .buttonStyle(ButtonTertiaryStyle())
                }
            }

            Section {
                if let url = URL(string: "https://apps.apple.com/app/id1586424565") {
                    Link(destination: url) {
                        Label("PadeLog — パデルの試合記録", systemImage: "arrow.up.right.square")
                    }
                }
            } header: {
                Text("関連アプリ")
            } footer: {
                Text("App StoreでPadeLogを表示します。")
            }

            Section(header: Text("アプリ情報")) {
                HStack {
                    Text("App Version")
                    Spacer()
                    Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
                }
                HStack {
                    Text("Licenses")
                    Spacer()
                    Text("2020 PadeLovers.")
                }
            }
        }
        .font(.subheadline)
        .listStyle(.grouped)
        .navigationBarTitle("設定")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    MainSettingView()
}
