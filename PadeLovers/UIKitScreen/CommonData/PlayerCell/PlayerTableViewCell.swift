//
//  PlayerTableViewCell.swift
//  PadeLovers
//
//  Created by Yoshitaka on 2021/06/22.
//  Copyright © 2021 Yoshitaka. All rights reserved.
//

import UIKit
import RxSwift

final class PlayerTableViewCell: UITableViewCell {
    var disposeBag = DisposeBag()

    // swiftlint:disable private_outlet
    @IBOutlet weak var numberLabel: UILabel!
    @IBOutlet weak var nameTextField: UITextField!
    @IBOutlet weak var genderSegment: UISegmentedControl!
    // swiftlint:enable private_outlet

    override func prepareForReuse() {
        super.prepareForReuse()
        self.disposeBag = DisposeBag()
    }

    override func awakeFromNib() {
        super.awakeFromNib()
        genderSegment.isHidden = true
    }

    func set(name: String?) {
        nameTextField.text = name
    }
}
