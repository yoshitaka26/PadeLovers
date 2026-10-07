//
//  PlayerReplaseViewController.swift
//  PadeLovers
//
//  Created by Yoshitaka on 2020/10/30.
//  Copyright © 2020 Yoshitaka. All rights reserved.
//

import UIKit

protocol ReplacePlayerViewControllerDelegate: AnyObject {
    func returnFromReplacePlayerViewController()
}

final class ReplacePlayerViewController: BaseViewController {
    weak var delegate: ReplacePlayerViewControllerDelegate?
    var courtID: Int = 0
    
    private var viewModel = ReplacePlayerViewModel()

    @IBOutlet private weak var currentPlayerPicker: UIPickerView!
    @IBOutlet private weak var waitingPlayerPicker: UIPickerView!
    @IBOutlet private weak var finishButton: UIButton!
    
    override func bind() {
        rxViewDidLoad.subscribe(onNext: { [weak self] in
            guard let self = self else { return }
            self.currentPlayerPicker.tag = 0
            self.currentPlayerPicker.delegate = self
            self.currentPlayerPicker.dataSource = self
            self.waitingPlayerPicker.tag = 1
            self.waitingPlayerPicker.delegate = self
            self.waitingPlayerPicker.dataSource = self
            self.finishButton.layer.cornerRadius = self.finishButton.frame.size.height / 4
            self.viewModel.loadData.onNext((self.courtID))
        }).disposed(by: disposeBag)
        finishButton.rx.tap.subscribe(onNext: { [weak self] _ in
            guard let self = self else { return }
            self.viewModel.picker1SelectedRow.accept(self.currentPlayerPicker.selectedRow(inComponent: 0))
            self.viewModel.picker2SelectedRow.accept(self.waitingPlayerPicker.selectedRow(inComponent: 0))
            self.viewModel.okAction.onNext(())
        }).disposed(by: disposeBag)
        viewModel.pushWith.subscribe(onNext: { [weak self] type in
            guard let self = self else { return }
            switch type {
            case .samePlayersSelected:
                self.infoAlertViewWithTitle(title: String(localized: "同じプレイヤーを選択してます"))
            case .noReplacePlayer:
                self.infoAlertViewWithTitle(title: String(localized: "試合待ちプレイヤーがいません"))
            case let .replacedPlayerByRandom(replacedPlayer):
                guard let name = replacedPlayer.name else { return }
                self.infoAlertViewWithTitle(title: String(localized: "\(name)とチェンジしました")) {
                    self.delegate?.returnFromReplacePlayerViewController()
                    self.dismiss(animated: true, completion: nil)
                }
            case .replacedPlayerFromWaiting:
                self.warningAlertView(withTitle: String(localized: "プレイヤーをチェンジしました"), action: {
                    self.delegate?.returnFromReplacePlayerViewController()
                    self.dismiss(animated: true, completion: nil)
                })
            case .replacedPlayerOnSameGame:
                self.warningAlertView(withTitle: String(localized: "同じ試合内で\nポジション変更しました"), action: {
                    self.delegate?.returnFromReplacePlayerViewController()
                    self.dismiss(animated: true, completion: nil)
                })
            case .replacePlayerFromAnotherGame:
                let row2 = self.viewModel.picker2SelectedRow.value - 1
                let playersForeReplace = self.viewModel.playersForReplace.value
                guard let player2 = playersForeReplace[row2].name else { return }
                self.confirmationAlertView(withTitle: String(localized: "\(player2)は試合中です"), message: String(localized: "他の試合と入れ替えますか？"), cancelString: String(localized: "キャンセル"), confirmString: "OK") {
                    self.viewModel.replacePlayerFromAnotherGame.onNext(())
                    self.delegate?.returnFromReplacePlayerViewController()
                    self.dismiss(animated: true, completion: nil)
                }
            }
        }).disposed(by: disposeBag)
    }
}

extension ReplacePlayerViewController: UIPickerViewDelegate, UIPickerViewDataSource {
    func numberOfComponents(in pickerView: UIPickerView) -> Int {
        return 1
    }
    
    func pickerView(_ pickerView: UIPickerView, numberOfRowsInComponent component: Int) -> Int {
        guard let source = self.viewModel.playersForPickerView.value else { return 0 }
        switch pickerView.tag {
        case 0:
            guard let players = source[pickerView.tag] else { return 0 }
            return players.count
        default:
            guard let players = source[pickerView.tag] else { return 0 }
            return players.count + 1
        }

    }
    
    func pickerView(_ pickerView: UIPickerView, titleForRow row: Int, forComponent component: Int) -> String? {
        if row == 0 {
            switch pickerView.tag {
            case 0:
                guard let source = self.viewModel.playersForPickerView.value else { return "" }
                guard let players = source[pickerView.tag] else { return "" }
                return players[row].name
            default:
                return String(localized: "ランダム")
            }
        } else {
            switch pickerView.tag {
            case 0:
                guard let source = self.viewModel.playersForPickerView.value else { return "" }
                guard let players = source[pickerView.tag] else { return "" }
                return players[row].name

            default:
                guard let source = self.viewModel.playersForPickerView.value else { return "" }
                guard let players = source[pickerView.tag] else { return "" }
                return players[row - 1].name
            }
        }
    }
}
