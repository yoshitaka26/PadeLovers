//
//  CommonDataViewRepresentable.swift
//  PadeLovers
//
//  Created by Yoshitaka Tanaka on 2024/01/06.
//  Copyright © 2024 Yoshitaka. All rights reserved.
//

import SwiftUI

struct CommonDataView: View {
    var body: some View {
        VStack {
            CommonDataViewRepresentable()
        }
        .readableScreen()
        .ignoresSafeArea(.container, edges: .bottom)
    }
}

#Preview {
    CommonDataView()
}

struct CommonDataViewRepresentable: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController {
        CommonDataViewController()
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) { }
}
