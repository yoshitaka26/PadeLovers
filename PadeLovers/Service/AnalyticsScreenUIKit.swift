import UIKit

/// UIKit の画面を、SwiftUI の `.analyticsScreen` と同じ積み重ね（AnalyticsScreenTracker）に乗せる。
///
/// PadeLovers は SwiftUI と UIKit が併存しており、選手の入れ替えや結果入力などのモーダルは UIKit で出している。
/// 共通テンプレート（AnalyticsScreenTracking.swift）は SwiftUI の修飾子しか持たないので、
/// UIKit の画面は viewDidAppear / viewDidDisappear からこの型で伝える。
/// モーダルを閉じると viewDidDisappear で積み重ねから外れ、背面の画面が記録し直される。
/// SwiftUI のタブに埋め込んだ UIKit 画面（試合設定・試合組合せ・記録）は、ホスト側の `.analyticsScreen` で記録するので、ここでは使わない。
@MainActor
final class AnalyticsScreenUIKitTracker {
    private let name: String
    /// 同じ画面が同時に2つ出ても取り違えないよう、画面ごとの ID を持つ
    private let id = UUID()

    init(_ name: String) {
        self.name = name
    }

    func viewDidAppear() {
        AnalyticsScreenTracker.shared.screenDidAppear(name, id: id)
    }

    /// 画面が閉じられた（モーダルを閉じた・戻った）ときだけ積み重ねから外す。
    /// 上に別の画面をプッシュしただけ（PDF のプレビューなど）なら残し、その間の時間はこの画面に付ける
    func viewDidDisappear(of viewController: UIViewController) {
        let isLeaving = viewController.isBeingDismissed
            || viewController.isMovingFromParent
            || (viewController.navigationController?.isBeingDismissed ?? false)
        guard isLeaving else { return }
        AnalyticsScreenTracker.shared.screenDidDisappear(id: id)
    }
}
