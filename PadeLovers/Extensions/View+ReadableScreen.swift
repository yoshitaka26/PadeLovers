import SwiftUI

extension View {
    /// 端末種別ではなく提案された幅に従い、広いウィンドウだけ読みやすい幅に収める。
    func readableScreen(maxWidth: CGFloat = 900) -> some View {
        self
            .frame(maxWidth: maxWidth)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(uiColor: .systemGroupedBackground))
    }
}
