// analytics-screen-template: v1.0
//
// 正本: DevDocs/templates/AnalyticsScreenTracking.swift
// 手順: Skill `setup-analytics` の Step 4
// 参照実装: SoftTennisLog/SoftTennisLog/SoftTennisLog/Managers/AnalyticsScreenTracking.swift
//          （経緯は SoftTennisLog/_docs/2611242253_画面記録の手動一本化.md）
//
// このファイルはアプリ側で編集しない（版番号で全アプリの差分を監査するため）。
// screen_view を実際に送る処理は、起動時に `AnalyticsScreenTracker.shared.logScreenView` へ渡す。
//
// なぜ手動で記録するか:
// Firebase の自動の画面記録は、SwiftUI のシート・アラート・共有シートが前面に出るたびに
// 名前もクラスも空の screen_view を送り、閉じた後もその画面のまま利用時間を数える。
// そのため Info.plist の `FirebaseAutomaticScreenReportingEnabled = false` で止め、
// 各画面に `.analyticsScreen("画面名")` を付けて手動で記録する。
// `.onAppear` だけで記録すると、シートを閉じても背面の onAppear は呼ばれないので、
// 閉じた後の時間がシート側に付き続ける。ここでは表示中の画面を積み重ねて持ち、
// 前面の画面が変わったとき（シートを閉じて背面が戻ったときを含む）に記録する。
import SwiftUI

/// いま表示されている画面を、前面に出た順に積んでおく。
/// 最前面の画面が変わったときだけ、記録すべき画面名を返す（Firebase には依存しないので単体テストできる）。
struct AnalyticsScreenStack {
    private struct Entry: Equatable {
        let id: UUID
        let name: String
    }

    private var entries: [Entry] = []
    /// 最後に記録した画面名。同じ画面が続けて記録されるのを防ぐ
    private(set) var lastLoggedName: String?

    /// 画面が表示された。記録すべき画面名を返す（前と同じなら nil）
    mutating func appear(id: UUID, name: String) -> String? {
        // 同じ画面が一度消えずに再表示された場合でも、最前面へ移す
        entries.removeAll { $0.id == id }
        entries.append(Entry(id: id, name: name))
        return markLogged(name)
    }

    /// 画面が消えた。背面の画面が前面に戻ったなら、その画面名を返す
    ///
    /// シートを閉じても、背面の画面の onAppear は呼ばれない。
    /// ここで背面の画面を記録し直さないと、閉じた後の利用時間がシートの画面に付いたままになる。
    mutating func disappear(id: UUID) -> String? {
        entries.removeAll { $0.id == id }
        guard let top = entries.last else { return nil }
        return markLogged(top.name)
    }

    private mutating func markLogged(_ name: String) -> String? {
        guard name != lastLoggedName else { return nil }
        lastLoggedName = name
        return name
    }
}

/// 画面の積み重ねを1つだけ持ち、前面が変わったら screen_view を送る。
@MainActor
final class AnalyticsScreenTracker {
    static let shared = AnalyticsScreenTracker()

    /// screen_view を1件送る処理。アプリの起動時（App の init）に設定する。
    /// 送る側では `screen_name` と `screen_class` の両方に画面名を入れる
    /// （screen_class を空にすると SDK が SwiftUI の内部型名で補い、GA4 で読めないため）。
    /// 未設定のあいだは何もしない。
    var logScreenView: (String) -> Void = { _ in }

    private var stack = AnalyticsScreenStack()

    /// アプリでは `shared` を使う。テストでは別のインスタンスを作り、アプリの画面と混ざらないようにする
    init() {}

    func screenDidAppear(_ name: String, id: UUID) {
        if let loggedName = stack.appear(id: id, name: name) {
            logScreenView(loggedName)
        }
    }

    func screenDidDisappear(id: UUID) {
        if let loggedName = stack.disappear(id: id) {
            logScreenView(loggedName)
        }
    }
}

/// 画面の表示・非表示を AnalyticsScreenTracker に伝える修飾子
private struct AnalyticsScreenModifier: ViewModifier {
    let name: String
    /// 同じ画面名が同時に複数表示されても区別できるよう、表示ごとの ID を持つ
    @State private var id = UUID()

    func body(content: Content) -> some View {
        content
            .onAppear { AnalyticsScreenTracker.shared.screenDidAppear(name, id: id) }
            .onDisappear { AnalyticsScreenTracker.shared.screenDidDisappear(id: id) }
    }
}

extension View {
    /// この View を1つの画面として screen_view に記録する。
    /// シートの中身にも付ける（シートを閉じると背面の画面が記録し直される）。
    /// アラート・確認ダイアログ・共有シートには付けない（結果は独自イベントで取る）。
    func analyticsScreen(_ name: String) -> some View {
        modifier(AnalyticsScreenModifier(name: name))
    }
}
