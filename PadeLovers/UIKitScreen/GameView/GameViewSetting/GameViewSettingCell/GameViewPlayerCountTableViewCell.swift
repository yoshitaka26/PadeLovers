//
//  GameViewPlayerCountTableViewCell.swift
//  PadeLovers
//
//  Created by Yoshitaka Tanaka on 2022/06/10.
//  Copyright © 2022 Yoshitaka. All rights reserved.
//

import UIKit
import RxSwift
import RxCocoa

class GameViewPlayerCountTableViewCell: UITableViewCell {

    @IBOutlet private weak var playingPlayerTitleLabel: UILabel! {
        didSet {
            playingPlayerTitleLabel.text = String(localized: "Playing Player")
        }
    }

    @IBOutlet private weak var playerCountLabel: UILabel! {
        didSet {
            playingPlayerCount
                .subscribe(onNext: { [weak self] count in
                    guard let self = self else { return }
                    self.playerCountLabel.text = count > 0 ? String(localized: "\(count)人") : String(localized: "\(abs(count))不足しています")
                    self.playerCountLabel.textColor = count > 0 ? .label : .red

                })
                .disposed(by: disposeBag)
        }
    }

    private let disposeBag = DisposeBag()
    private var playingPlayerCount = PublishRelay<Int>()

    static let identifier = "GameViewPlayerCountTableViewCell"
    static func nib() -> UINib {
        return UINib(nibName: "GameViewPlayerCountTableViewCell", bundle: nil)
    }

    func render(minPlayerCount: Int) {
        self.playingPlayerCount.accept(minPlayerCount)
    }
}
