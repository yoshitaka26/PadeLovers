// analytics-screen-template: v1.0
//
// 正本: DevDocs/templates/AnalyticsScreenStackTests.swift
// 対になる実装: DevDocs/templates/AnalyticsScreenTracking.swift（版番号を揃える）
//
// 画面の記録：前面の画面が変わったときだけ記録し、シートを閉じたら背面の画面を記録し直すことを確認する。
// コピーしたら、下の `@testable import` をアプリのモジュール名に置き換える。

import Foundation
import Testing
@testable import PadeLovers

// アプリ側が既定でメインアクターに乗る設定（SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor）でも通るよう、テストもメインアクターで動かす
@MainActor
struct AnalyticsScreenStackTests {

    @Test("シートを開くとシートを記録し、閉じると背面の画面を記録し直す")
    func sheet_relogsPresenterOnDismiss() {
        var stack = AnalyticsScreenStack()
        let home = UUID(), sheet = UUID()

        #expect(stack.appear(id: home, name: "home") == "home")
        #expect(stack.appear(id: sheet, name: "settings") == "settings")
        // シートを閉じても背面の onAppear は呼ばれないので、ここで背面を記録し直す
        #expect(stack.disappear(id: sheet) == "home")
    }

    @Test("プッシュでは新しい画面だけを記録し、前の画面の onDisappear では記録しない")
    func push_logsOnlyNewScreen() {
        var stack = AnalyticsScreenStack()
        let home = UUID(), detail = UUID()

        _ = stack.appear(id: home, name: "home")
        #expect(stack.appear(id: detail, name: "detail") == "detail")
        #expect(stack.disappear(id: home) == nil)
    }

    @Test("onDisappear が onAppear より先に来ても、記録は1回だけ")
    func push_disappearBeforeAppear() {
        var stack = AnalyticsScreenStack()
        let home = UUID(), detail = UUID()

        _ = stack.appear(id: home, name: "home")
        #expect(stack.disappear(id: home) == nil)
        #expect(stack.appear(id: detail, name: "detail") == "detail")
    }

    @Test("ポップで戻ると前の画面を1回だけ記録する")
    func pop_logsPreviousOnce() {
        var stack = AnalyticsScreenStack()
        let home = UUID(), detail = UUID()

        _ = stack.appear(id: home, name: "home")
        _ = stack.appear(id: detail, name: "detail")
        _ = stack.disappear(id: home)
        // 戻ったときは前の画面の onAppear が先に来る
        #expect(stack.appear(id: home, name: "home") == "home")
        #expect(stack.disappear(id: detail) == nil)
    }

    @Test("シートの上のシートを閉じると、1つ下のシートに戻る")
    func nestedSheets_returnToMiddle() {
        var stack = AnalyticsScreenStack()
        let home = UUID(), edit = UUID(), picker = UUID()

        _ = stack.appear(id: home, name: "home")
        _ = stack.appear(id: edit, name: "edit")
        #expect(stack.appear(id: picker, name: "picker") == "picker")
        #expect(stack.disappear(id: picker) == "edit")
        #expect(stack.disappear(id: edit) == "home")
    }

    @Test("同じ画面が続けて表示されても重ねて記録しない")
    func sameName_notLoggedTwice() {
        var stack = AnalyticsScreenStack()

        #expect(stack.appear(id: UUID(), name: "detail") == "detail")
        #expect(stack.appear(id: UUID(), name: "detail") == nil)
    }

    @Test("トラッカーは前面が変わったときだけ送り先を呼ぶ")
    func tracker_callsLoggerOnTopChange() {
        var logged: [String] = []
        // shared はテストのホストアプリの画面も積んでいるので、別のインスタンスで確かめる
        let tracker = AnalyticsScreenTracker()
        tracker.logScreenView = { logged.append($0) }

        let base = UUID(), sheet = UUID()
        tracker.screenDidAppear("home", id: base)
        tracker.screenDidAppear("settings", id: sheet)
        tracker.screenDidDisappear(id: sheet)
        tracker.screenDidDisappear(id: base)

        #expect(logged == ["home", "settings", "home"])
    }
}
