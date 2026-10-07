//
//  GameViewGameResultTableViewCell.swift
//  PadeLovers
//
//  Created by Yoshitaka Tanaka on 2022/06/10.
//  Copyright © 2022 Yoshitaka. All rights reserved.
//

import UIKit
import RxSwift
import RxCocoa

class GameViewGameResultTableViewCell: UITableViewCell {

    @IBOutlet private weak var gameResultLabel: UILabel! {
        didSet {
            gameResultLabel.text = String(localized: "試合結果を記録")
            gameResultLabel.numberOfLines = 0
            gameResultLabel.font = .preferredFont(forTextStyle: .body)
            gameResultLabel.adjustsFontForContentSizeCategory = true
        }
    }
    @IBOutlet private weak var gameResultSwitch: UISwitch!

    private var disposeBag = DisposeBag()

    static let identifier = "GameViewGameResultTableViewCell"
    static func nib() -> UINib {
        return UINib(nibName: "GameViewGameResultTableViewCell", bundle: nil)
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        disposeBag = DisposeBag()
    }

    func render(delegate: GameViewPlayerTableDelegate, gameResult: Bool) {
        gameResultSwitch.setOn(gameResult, animated: false)
        gameResultSwitch.accessibilityLabel = String(localized: "試合結果を記録")
        gameResultSwitch.accessibilityHint = String(localized: "オフでは勝敗・スコア・順位を表示しません。保存済みの結果は保持します")

        gameResultSwitch.rx.controlEvent(.valueChanged)
            .withLatestFrom(gameResultSwitch.rx.value)
            .subscribe(onNext: { isOn in
                delegate.gameResultSwitchChanged(isOn: isOn)
            }).disposed(by: disposeBag)
    }
}
