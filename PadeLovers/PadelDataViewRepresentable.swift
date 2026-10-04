//
//  PadelDataViewRepresentable.swift
//  PadeLovers
//
//  Created by Yoshitaka Tanaka on 2024/01/06.
//  Copyright © 2024 Yoshitaka. All rights reserved.
//

import SwiftUI

struct PadelDataView: View {
    @State private var isEdit = false
    var onOpen: ((UUID) -> Void)?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button(isEdit ? "完了" : "編集") { isEdit.toggle() }
                    .frame(minWidth: 44, minHeight: 44)
            }
            .padding(.horizontal)
            PadelDataViewRepresentable(isEdit: $isEdit, onOpen: onOpen)
        }
    }
}

#Preview {
    PadelDataView()
}

struct PadelDataViewRepresentable: UIViewControllerRepresentable {
    @Binding var isEdit: Bool
    var onOpen: ((UUID) -> Void)?

    func makeUIViewController(context: Context) -> UIViewController {
        let storyboard = UIStoryboard(name: "PadelData", bundle: nil)
        let viewController = storyboard.instantiateViewController(identifier: "PadelData") as! PadelDataTableViewController
        viewController.onOpen = onOpen
        return viewController
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        guard let padelDataView = uiViewController as? PadelDataTableViewController else { return }
        padelDataView.onOpen = onOpen
        padelDataView.tableView.isEditing = isEdit
    }
}
