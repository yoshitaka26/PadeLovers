//
//  GameTableViewController.swift
//  PadeLovers
//
//  Created by Yoshitaka on 2020/10/27.
//  Copyright © 2020 Yoshitaka. All rights reserved.
//

import UIKit

final class GameDataTableViewController: BaseTableViewController {
    private var viewModel = GameDataTableViewModel()
    private var elapsedTimer: Timer?
    private var screenVisible = false

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        screenVisible = true
        startElapsedUpdates()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        screenVisible = false
        stopElapsedUpdates()
    }

    @objc private func startElapsedUpdates() {
        guard screenVisible else { return }
        stopElapsedUpdates()
        updateElapsedTimes()
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.updateElapsedTimes() }
        timer.tolerance = 0.2
        RunLoop.main.add(timer, forMode: .common)
        elapsedTimer = timer
    }

    @objc private func stopElapsedUpdates() {
        elapsedTimer?.invalidate()
        elapsedTimer = nil
    }

    private func updateElapsedTimes() {
        let now = Date()
        tableView.visibleCells.compactMap { $0 as? GameTableViewCell }.forEach { $0.updateElapsedTime(now: now) }
    }

    deinit {
        elapsedTimer?.invalidate()
        NotificationCenter.default.removeObserver(self)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard let hint = tableView.tableHeaderView as? UILabel else { return }
        let width = tableView.bounds.width
        let height = max(44, hint.sizeThatFits(CGSize(width: max(1, width - 32), height: .greatestFiniteMagnitude)).height + 16)
        if hint.frame.width != width || hint.frame.height != height {
            hint.frame = CGRect(x: 0, y: 0, width: width, height: height)
            tableView.tableHeaderView = hint
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        setup()
    }

    private func setup() {
        tabBarController?.navigationItem.title = String(localized: "Game view match")
        tabBarController?.navigationItem.hidesBackButton = true
        tabBarController?.navigationItem.leftBarButtonItem = nil
        tabBarController?.navigationItem.rightBarButtonItem = nil
        tabBarItem.title = String(localized: "Game view match")
    }
    
    override func bind() {
        rxViewDidLoad.subscribe(onNext: { [weak self] in
            guard let self = self else { return }
            self.viewModel.setPadelID.onNext(())
            self.navigationController?.isNavigationBarHidden = false
            self.tableView.register(GameTableViewCell.self, forCellReuseIdentifier: "GameCell")
            self.tableView.rowHeight = UITableView.automaticDimension
            self.tableView.estimatedRowHeight = 320
            self.tableView.separatorStyle = .none
            self.tableView.backgroundColor = .systemGroupedBackground
            self.tableView.bounces = false
            // 案内は画面全体に1か所だけ置き、各選手のアイコンは省く。
            let hint = UILabel()
            hint.text = "名前をタップして変更・交代・入れ替え"
            hint.font = .preferredFont(forTextStyle: .footnote)
            hint.adjustsFontForContentSizeCategory = true
            hint.textColor = .secondaryLabel
            hint.numberOfLines = 0
            hint.textAlignment = .center
            hint.frame = CGRect(x: 0, y: 0, width: self.tableView.bounds.width, height: 44)
            self.tableView.tableHeaderView = hint
            NotificationCenter.default.addObserver(self, selector: #selector(self.startElapsedUpdates), name: UIApplication.didBecomeActiveNotification, object: nil)
            NotificationCenter.default.addObserver(self, selector: #selector(self.stopElapsedUpdates), name: UIApplication.willResignActiveNotification, object: nil)
            self.viewModel.loadGameData.onNext(())
        }).disposed(by: disposeBag)
        rxViewWillAppear.subscribe(onNext: { [weak self] in
            guard let self = self else { return }
            self.viewModel.loadGameData.onNext(())
            self.viewModel.assistGameOrganize.onNext(())
            UIApplication.shared.isIdleTimerDisabled = true
        }).disposed(by: disposeBag)
        rxViewWillDisappear.subscribe(onNext: { [weak self] in
            guard self != nil else { return }
            UIApplication.shared.isIdleTimerDisabled = false
        }).disposed(by: disposeBag)
        viewModel.reloadTableView.subscribe(onNext: { [weak self] in
            guard let self = self else { return }
            self.tableView.reloadData()
        }).disposed(by: disposeBag)
        viewModel.askToOrganizeNewGames.subscribe(onNext: { [weak self] in
            guard let self = self else { return }
            self.confirmationAlertView(withTitle: "複数コート空いています", message: "全コートで試合を組みますか？", cancelString: "キャンセル", confirmString: "OK") {
                self.viewModel.organizeGame.onNext(())
            }
        }).disposed(by: disposeBag)
        viewModel.showResultModalView.subscribe(onNext: { [weak self] game in
            guard let self = self else { return }
            let storyboard = UIStoryboard(name: "RecordScore", bundle: nil)
            let modalVC = storyboard.instantiateViewController(identifier: "RecordScore")
            if let recordVC = modalVC as? RecordScoreViewController {
                recordVC.delegate = self
                recordVC.gameData = game
                self.openReplaceWindow(windowNavigation: modalVC, modalSize: CGSize(width: 400, height: 600))
            }
        }).disposed(by: disposeBag)
        viewModel.messageAlert.subscribe(onNext: { [weak self] messageType in
            guard let self = self else { return }
            switch messageType {
            case .lessPlayersError:
                guard let vc = self.tabBarController?.viewControllers?[0] as? GameViewSettingViewController else { return }
                vc.scrollToPlayersCount()
                self.tabBarController?.selectedViewController = vc
                self.warningAlertView(withTitle: "プレイヤが不足しています")
            case .pairingUnavailable:
                self.warningAlertView(withTitle: "試合を作成できません", message: "参加可能なプレイヤーが4人以上いるか、固定ペアの2人が参加できるか確認してください。")
            case .noCourtError:
                self.warningAlertView(withTitle: "コートが空いていません")
            case let .gameEndAlert(courtID):
                self.confirmationAlertView(withTitle: "本当に試合を終了しますか？", message: "出場回数と対戦履歴に加算します。取消は「交代・組み直し」から行えます。", cancelString: "キャンセル", confirmString: "試合終了") {
                    self.viewModel.endGameAfterAlert.onNext(courtID)
                }
            case .gameEnd:
                self.infoAlertViewWithTitle(title: "試合を終了しました") {
                    self.viewModel.assistGameOrganize.onNext(())
                }
            }
        }).disposed(by: disposeBag)
    }
    private func openReplacement(courtID: Int, playerID: Int16?) {
        guard let id = UserDefaultsUtil.shared.padelID else { return }
        let controller = QuickPlayerReplacementViewController(sessionID: id, courtID: courtID, selectedPlayerID: playerID)
        controller.onReplaced = { [weak self] in self?.viewModel.loadGameData.onNext(()) }
        let navigation = UINavigationController(rootViewController: controller)
        navigation.sheetPresentationController?.detents = [.large()]
        navigation.sheetPresentationController?.prefersGrabberVisible = true
        present(navigation, animated: true)
    }

    @objc
    func actionButtonPressed(_ sender: UIButton) {
        viewModel.actionButtonPressed.onNext(sender.tag)
    }
    @objc
    func moveToChangePlayerView(_ sender: UIButton) {
        var title = ""
        viewModel.onCourts.value.forEach {
            guard $0.courtID == sender.tag else { return }
            title = $0.name ?? ""
        }
        let alert = UIAlertController(title: title, message: "選択してください", preferredStyle: .actionSheet)
        let action1 = UIAlertAction(title: "試合取り消し", style: .destructive) { _ in
            self.viewModel.deleteGame.onNext(sender.tag)
            self.infoAlertViewWithTitle(title: "試合を取り消しました")
        }
        let action2 = UIAlertAction(title: "組み合わせを作り直す", style: .default) { _ in
            self.viewModel.reOrganaizeGame.onNext(sender.tag)
        }
        let action3 = UIAlertAction(title: "プレイヤー交代", style: .default) { _ in
            self.openReplacement(courtID: sender.tag, playerID: nil)
        }
        let actionCancel = UIAlertAction(title: "キャンセル", style: .cancel)
        let actions = [action3, action2, action1, actionCancel]
        actions.forEach { alert.addAction($0) }
        
        alert.popoverPresentationController?.sourceView = sender
        alert.popoverPresentationController?.sourceRect = sender.bounds
        
        present(alert, animated: true, completion: nil)
    }
}

extension GameDataTableViewController {
    
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        viewModel.onCourts.value.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        
        let cell = tableView.dequeueReusableCell(withIdentifier: "GameCell", for: indexPath) as! GameTableViewCell
        
        cell.playerChangeButton.addTarget(self, action: #selector(GameDataTableViewController.moveToChangePlayerView), for: .touchUpInside)
        cell.gameFinishButton.addTarget(self, action: #selector(GameDataTableViewController.actionButtonPressed), for: .touchUpInside)
        let courtID = Int(viewModel.onCourts.value[indexPath.row].courtID)
        cell.onSelectPlayer = { [weak self] playerID in self?.openReplacement(courtID: courtID, playerID: playerID) }
        let court = viewModel.onCourts.value[indexPath.row]
        cell.setGameCell(court: court)
        cell.onRenameCourt = { [weak self] in
            self?.presentCourtNameEditor(court: court) { [weak self] in self?.viewModel.loadGameData.onNext(()) }
        }
        return cell
    }
}

extension GameDataTableViewController: ReplacePlayerViewControllerDelegate {
    func returnFromReplacePlayerViewController() {
        viewModel.loadGameData.onNext(())
    }
}
extension GameDataTableViewController: RecordScoreViewControllerDelegate {
    func returnFromRecordScoreViewController() {
        viewModel.loadGameData.onNext(())
    }
}
