//
//  GameViewSettingViewController.swift
//  PadeLovers
//
//  Created by Yoshitaka Tanaka on 2022/06/10.
//  Copyright © 2022 Yoshitaka. All rights reserved.
//

import UIKit
import SwiftUI
import RxSwift
import RxCocoa

final class GameViewSettingViewController: UIViewController {

    @IBOutlet private weak var tableView: UITableView! {
        didSet {
            tableView.allowsSelection = true
            tableView.register(GameViewCourtTableViewCell.nib(), forCellReuseIdentifier: GameViewCourtTableViewCell.identifier)
            tableView.register(GameViewGameResultTableViewCell.nib(), forCellReuseIdentifier: GameViewGameResultTableViewCell.identifier)
            tableView.register(GameViewPairingTableViewCell.nib(), forCellReuseIdentifier: GameViewPairingTableViewCell.identifier)
            tableView.register(GameViewPlayerCountTableViewCell.nib(), forCellReuseIdentifier: GameViewPlayerCountTableViewCell.identifier)
            tableView.register(GameViewPlayerTableViewCell.nib(), forCellReuseIdentifier: GameViewPlayerTableViewCell.identifier)

            tableView.rx
                .setDataSource(self)
                .disposed(by: disposeBag)

            viewModel.reloadTable
                .drive(onNext: { [weak self] _ in
                    guard let self = self else { return }
                    self.reloadSettings()
                })
                .disposed(by: disposeBag)

            tableView.rx.itemSelected.subscribe(onNext: { [weak self] indexPath in
                guard let self else { return }
                self.tableView.deselectRow(at: indexPath, animated: true)
                if GameViewSettingSection(rawValue: indexPath.section) == .pairingSection {
                    self.openFixedPairs()
                } else if GameViewSettingSection(rawValue: indexPath.section) == .courtSection {
                    let court = self.viewModel.courtList.value[indexPath.row]
                    self.presentCourtNameEditor(court: court) { [weak self] in self?.reloadSettings() }
                } else if GameViewSettingSection(rawValue: indexPath.section) == .playerSection, indexPath.row > 0 {
                    let player = self.viewModel.playerList.value[indexPath.row - 1]
                    self.presentPlayerNameEditor(player: player) { [weak self] in self?.tableView.reloadData() }
                }
            }).disposed(by: disposeBag)

            let longPressRecognizer = UILongPressGestureRecognizer(target: self, action: #selector(cellLongPressed))
            longPressRecognizer.delegate = self
            longPressRecognizer.minimumPressDuration = 1.5
            tableView.addGestureRecognizer(longPressRecognizer)
        }
    }

    private var fixedPairs: [[Int16]] = []
    private var pausedPairs: Set<String> = []
    private var fixedPairsReadable = true

    private func reloadSettings() {
        let id = UserDefaultsUtil.shared.padelID ?? ""
        let storage = CoreDataManager.shared
        if let pairs = storage.loadFixedPairs(uuidString: id), let paused = storage.loadPausedFixedPairs(uuidString: id) {
            fixedPairs = pairs
            pausedPairs = paused
            fixedPairsReadable = true
        } else {
            fixedPairs = []
            fixedPairsReadable = false
        }
        tableView.reloadData()
    }

    private func setFixedPair(_ pair: [Int16], enabled: Bool) {
        guard let id = UserDefaultsUtil.shared.padelID else { return }
        let storage = CoreDataManager.shared
        let key = CoreDataManager.fixedPairKey(pair)
        if let current = storage.loadFixedPairs(uuidString: id),
           var paused = storage.loadPausedFixedPairs(uuidString: id),
           current.contains(where: { CoreDataManager.fixedPairKey($0) == key }) {
            if enabled { paused.remove(key) } else { paused.insert(key) }
            if storage.saveFixedPairs(current, uuidString: id, pausedPairs: paused) {
                NotificationCenter.default.post(name: .updateDataNotificationByEditPair, object: nil)
                reloadSettings()
                return
            }
        }
        reloadSettings()
        let alert = UIAlertController(title: "固定ペアを変更できません", message: "設定を読み直して、もう一度お試しください。", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "閉じる", style: .cancel))
        present(alert, animated: true)
    }

    private let disposeBag = DisposeBag()
    private var viewModel: GameViewSettingViewModel!

    static func make(groupID: String?, padelId: String?) -> GameViewSettingViewController {
        let viewController = UIStoryboard(name: "GameViewSetting", bundle: nil).instantiateInitialViewController() as! GameViewSettingViewController // swiftlint:disable:this force_unwrapping
        viewController.viewModel = GameViewSettingViewModel(padelId: padelId, groupID: groupID, coreDataManager: CoreDataManager.shared)
        return viewController
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 60
        bind()
    }
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        setup()
    }

    private func openFixedPairs() {
        guard let id = UserDefaultsUtil.shared.padelID else { return }
        present(UIHostingController(rootView: SessionFixedPairsView(sessionID: id)), animated: true)
    }

    private func setup() {
        tabBarController?.navigationItem.title = String(localized: "Game view setting")
        tabBarController?.navigationItem.leftBarButtonItem = self.createBarButtonItem(image: UIImage.named("questionmark.circle"), select: #selector(self.questionBarButtonItem))
        tabBarController?.navigationItem.rightBarButtonItem = nil
        tabBarController?.tabBarItem.title = String(localized: "Game view setting")
    }

    private func bind() {
        // swiftlint:disable force_unwrapping
        rx.viewWillAppear
            .bind(to: viewModel.viewWillAppear)
            .disposed(by: disposeBag)

        rx.viewWillDisappear
            .bind(to: viewModel.viewWillDisappear)
            .disposed(by: disposeBag)

        viewModel.presentScreen
            .drive(onNext: { [unowned self] screen in
                switch screen {
                case .playerDataEdit(let playerId):
                    let modalVC = UIStoryboard(name: "EditData", bundle: nil).instantiateInitialViewController() as! EditDataViewController
                    modalVC.playerID = playerId
                    self.openReplaceWindow(windowNavigation: modalVC, modalSize: CGSize(width: 400, height: 600))
                case .pairing(let pairing):
                    let modalVC = UIStoryboard(name: "FixedPair", bundle: nil).instantiateInitialViewController() as! FixedPairViewController
                    modalVC.pairing = pairing.checkPairingType()
                    self.present(modalVC, animated: true)
                default:
                    self.presentScreen(screen)
                }
            })
            .disposed(by: disposeBag)

        viewModel.pushScreen
            .drive(onNext: { [unowned self] screen in
                let navigationController = self.tabBarController?.parent as? UINavigationController
                navigationController?.pushScreen(screen)
            })
            .disposed(by: disposeBag)

        NotificationCenter.default.rx.notification(.updateDataNotificationByEditPair, object: nil)
            .subscribe(onNext: { [weak self] _ in
                guard let self = self else { return }
                self.viewModel.handelPairingSetNotification()
            })
            .disposed(by: disposeBag)

        NotificationCenter.default.rx.notification(.updateDataNotificationByEditData, object: nil)
            .subscribe(onNext: { [weak self] _ in
                guard let self = self else { return }
                self.viewModel.handlePlayerDataEditNotification()
            })
            .disposed(by: disposeBag)
        // swiftlint:enable force_unwrapping
    }
}

extension GameViewSettingViewController {
    @objc
    func questionBarButtonItem() {
        viewModel.handleQuestionBarButtonItem()
    }
    func scrollToPlayersCount() {
        tableView.scrollToRow(at: IndexPath(row: 0, section: 4), at: .top, animated: false)
    }
}

extension GameViewSettingViewController: UITableViewDataSource {
    func numberOfSections(in tableView: UITableView) -> Int {
        return 5
    }
    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        if GameViewSettingSection(rawValue: section) == .courtSection { return "コート・名前をタップして変更" }
        if GameViewSettingSection(rawValue: section) == .playerSection { return "参加者・名前をタップして変更" }
        return GameViewSettingSection(rawValue: section)?.headerTitle
    }
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch GameViewSettingSection(rawValue: section) {
        case .gameResultSection:
            return 1
        case .courtSection:
            return viewModel.courtList.value.count
        case .pairingSection:
            return fixedPairs.count + 1
        case .playerSection:
            return viewModel.playerList.value.count + 1
        default:
            return 0
        }
    }
    func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        guard GameViewSettingSection(rawValue: section) == .pairingSection else { return nil }
        return "変更は次の組み合わせから反映します。"
    }

    // swiftlint:disable force_unwrapping
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch GameViewSettingSection(rawValue: indexPath.section) {
        case .gameResultSection:
            let cell = tableView.dequeueReusableCell(withIdentifier: GameViewGameResultTableViewCell.identifier, for: indexPath) as! GameViewGameResultTableViewCell
            cell.render(delegate: self, gameResult: viewModel.gameResult.value)
            return cell
        case .courtSection:
            let cell = tableView.dequeueReusableCell(withIdentifier: GameViewCourtTableViewCell.identifier, for: indexPath) as! GameViewCourtTableViewCell
            cell.render(delegate: self, court: viewModel.courtList.value[indexPath.row])
            return cell
        case .pairingSection:
            let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
            var config = cell.defaultContentConfiguration()
            config.textProperties.numberOfLines = 0
            config.secondaryTextProperties.numberOfLines = 0
            if indexPath.row < fixedPairs.count {
                let pair = fixedPairs[indexPath.row]
                let players = viewModel.playerList.value
                let names = pair.map { id in players.first { $0.playerID == id }?.name ?? "選手" }.joined(separator: " ＋ ")
                let enabled = !pausedPairs.contains(CoreDataManager.fixedPairKey(pair))
                config.text = names
                config.secondaryText = enabled ? "固定オン・2人とも候補のとき適用" : "固定オフ・登録は保持"
                config.image = UIImage(systemName: enabled ? "lock.fill" : "lock.open")
                config.imageProperties.tintColor = enabled ? .systemGreen : .secondaryLabel
                let toggle = UISwitch()
                toggle.isOn = enabled
                toggle.accessibilityLabel = "\(names)の固定"
                toggle.accessibilityHint = "次の組み合わせから反映。進行中の試合は変わりません。"
                toggle.addAction(UIAction { [weak self, weak toggle] _ in
                    guard let toggle else { return }
                    self?.setFixedPair(pair, enabled: toggle.isOn)
                }, for: .valueChanged)
                cell.accessoryView = toggle
            } else {
                config.text = fixedPairs.isEmpty ? "固定ペアを追加" : "固定ペアを追加・編集"
                config.secondaryText = fixedPairsReadable ? (fixedPairs.isEmpty ? "固定ペアはありません" : "相手の変更・登録の削除") : "設定を読み込めません"
                config.image = UIImage(systemName: "person.2.badge.plus")
                cell.accessoryType = .disclosureIndicator
            }
            cell.contentConfiguration = config
            return cell
        case .playerSection:
            if indexPath.row == 0 {
                let cell = tableView.dequeueReusableCell(withIdentifier: GameViewPlayerCountTableViewCell.identifier, for: indexPath) as! GameViewPlayerCountTableViewCell

                cell.render(minPlayerCount: viewModel.playingPlayerCounts.value)
                return cell
            } else {
                let cell = tableView.dequeueReusableCell(withIdentifier: GameViewPlayerTableViewCell.identifier, for: indexPath) as! GameViewPlayerTableViewCell
                cell.render(delegate: self, player: viewModel.playerList.value[indexPath.row - 1])
                return cell
            }
        default:
            // Never comes here
            return UITableViewCell()
        }
    }
    // swiftlint:enable force_unwrapping
}

extension GameViewSettingViewController: GameViewPlayerTableDelegate {
    func gameResultSwitchChanged(isOn: Bool) {
        viewModel.handleGameResultSwitchChanged(isOn: isOn)
    }

    func pairingSwitchChanged(pairing: Pairing, isOn: Bool) {
        viewModel.handlePairingSwitchChanged(pairing: pairing, isOn: isOn)
    }

    func courtSwitchChanged(courtId: Int16, isOn: Bool) {
        viewModel.handleCourtSwitchChanged(courtId: courtId, isOn: isOn)
    }

    func playerSwitchChanged(playerId: Int16, isPlaying: Bool) {
        viewModel.handlePlayerSwitchChanged(playerId: playerId, isPlaying: isPlaying)
    }
}

extension GameViewSettingViewController: UIGestureRecognizerDelegate {
    @objc
    func cellLongPressed(recognizer: UILongPressGestureRecognizer) {
        let point = recognizer.location(in: tableView)
        let indexPath = tableView.indexPathForRow(at: point)
        guard let index = indexPath, index.section == 3, index.row != 0 else { return }
        viewModel.handleLongPressedPlayerCell(index: index.row)
    }
}
