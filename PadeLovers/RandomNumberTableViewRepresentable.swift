import SwiftUI

struct RandomNumberTableView: View {
    var body: some View {
        RandomNumberTableViewRepresentable()
    }
}

struct RandomNumberTableViewRepresentable: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> RandomNumberTableViewController {
        RandomNumberTableViewController()
    }

    func updateUIViewController(_ uiViewController: RandomNumberTableViewController, context: Context) {}
}
