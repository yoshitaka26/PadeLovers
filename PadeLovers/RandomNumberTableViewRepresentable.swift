import SwiftUI

struct RandomNumberTableView: View {
    var body: some View {
        RandomNumberTableViewRepresentable()
            .readableScreen()
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink(value: HomeView.Screen.helpTopic(.rotation)) {
                        Label("使い方", systemImage: "questionmark.circle")
                    }
                }
            }
    }
}

struct RandomNumberTableViewRepresentable: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> RandomNumberTableViewController {
        RandomNumberTableViewController()
    }

    func updateUIViewController(_ uiViewController: RandomNumberTableViewController, context: Context) {}
}
