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
    private var waitingPlayers: [Player] = []

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        screenVisible = true
        startElapsedUpdates()
        ScreenshotConfiguration.markReady(.matches)
        if ScreenshotConfiguration.scenario == .swap, presentedViewController == nil {
            openReplacement(courtID: 0, playerID: 9)
        }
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
            self.tableView.sectionFooterHeight = UITableView.automaticDimension
            self.tableView.estimatedSectionFooterHeight = 100
            self.tableView.separatorStyle = .none
            self.tableView.backgroundColor = .systemGroupedBackground
            self.tableView.bounces = false
            NotificationCenter.default.addObserver(self, selector: #selector(self.startElapsedUpdates), name: UIApplication.didBecomeActiveNotification, object: nil)
            NotificationCenter.default.addObserver(self, selector: #selector(self.stopElapsedUpdates), name: UIApplication.willResignActiveNotification, object: nil)
            self.viewModel.loadGameData.onNext(())
        }).disposed(by: disposeBag)
        rxViewWillAppear.subscribe(onNext: { [weak self] in
            guard let self = self else { return }
            self.viewModel.loadGameData.onNext(())
            UIApplication.shared.isIdleTimerDisabled = true
        }).disposed(by: disposeBag)
        rxViewWillDisappear.subscribe(onNext: { [weak self] in
            guard self != nil else { return }
            UIApplication.shared.isIdleTimerDisabled = false
        }).disposed(by: disposeBag)
        viewModel.reloadTableView.subscribe(onNext: { [weak self] in
            guard let self = self else { return }
            let storage = CoreDataManager.shared
            self.waitingPlayers = storage.loadAllPlayers(uuidString: self.viewModel.padelID.value)
                .filter { $0.isPlaying && $0.onGame == nil }.sorted { $0.playerID < $1.playerID }
            self.tableView.reloadData()
        }).disposed(by: disposeBag)
        viewModel.askToOrganizeNewGames.subscribe(onNext: { [weak self] in
            guard let self = self else { return }
            self.confirmationAlertView(withTitle: String(localized: "複数コート空いています"), message: String(localized: "全コートで試合を組みますか？"), cancelString: String(localized: "キャンセル"), confirmString: "OK") {
                self.viewModel.organizeGame.onNext(())
            }
        }).disposed(by: disposeBag)
        viewModel.showResultModalView.subscribe(onNext: { [weak self] game in
            guard let self = self else { return }
            let editor = ScoreEntryViewController(game: game, justFinished: true)
            editor.onClosed = { [weak self] in self?.offerNextMatch() }
            let navigation = UINavigationController(rootViewController: editor)
            navigation.sheetPresentationController?.detents = [.large()]
            self.present(navigation, animated: true)
        }).disposed(by: disposeBag)
        viewModel.messageAlert.subscribe(onNext: { [weak self] messageType in
            guard let self = self else { return }
            switch messageType {
            case .lessPlayersError:
                self.warningAlertView(withTitle: String(localized: "プレイヤーが不足しています"), message: String(localized: "試合設定で参加者を4人以上にしてください。"))
            case .pairingUnavailable:
                self.warningAlertView(withTitle: String(localized: "試合を作成できません"), message: String(localized: "参加可能なプレイヤーが4人以上いるか、固定ペアの2人が参加できるか確認してください。"))
            case .noCourtError:
                self.warningAlertView(withTitle: String(localized: "コートが空いていません"))
            case let .gameEndAlert(courtID):
                self.confirmationAlertView(withTitle: String(localized: "本当に試合を終了しますか？"), message: String(localized: "試合回数と対戦履歴に加算します。取消は「交代・組み直し」から行えます。"), cancelString: String(localized: "キャンセル"), confirmString: String(localized: "試合終了")) {
                    self.viewModel.endGameAfterAlert.onNext(courtID)
                }
            case .gameEnd:
                self.offerNextMatch()
            }
        }).disposed(by: disposeBag)
    }
    private func offerNextMatch() {
        viewModel.loadGameData.onNext(())
        guard CoreDataManager.shared.returnEmptyCourtNum(uuidString: viewModel.padelID.value) > 0 else { return }
        let alert = UIAlertController(title: String(localized: "試合が終了しました"), message: String(localized: "空いているコートに次の組み合わせを作れます。"), preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: String(localized: "あとで"), style: .cancel))
        alert.addAction(UIAlertAction(title: String(localized: "次の組み合わせ"), style: .default) { [weak self] _ in
            self?.viewModel.organizeGame.onNext(())
        })
        present(alert, animated: true)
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
        let alert = UIAlertController(title: title, message: String(localized: "選択してください"), preferredStyle: .actionSheet)
        let action1 = UIAlertAction(title: String(localized: "試合取り消し"), style: .destructive) { _ in
            self.viewModel.deleteGame.onNext(sender.tag)
            self.infoAlertViewWithTitle(title: String(localized: "試合を取り消しました"))
        }
        let action2 = UIAlertAction(title: String(localized: "組み合わせを作り直す"), style: .default) { _ in
            self.viewModel.reOrganaizeGame.onNext(sender.tag)
        }
        let action3 = UIAlertAction(title: String(localized: "プレイヤー交代"), style: .default) { _ in
            self.openReplacement(courtID: sender.tag, playerID: nil)
        }
        let actionRecord = UIAlertAction(title: String(localized: "PadeLogで試合を記録"), style: .default) { _ in
            self.openPadeLog(courtID: sender.tag)
        }
        let actionCancel = UIAlertAction(title: String(localized: "キャンセル"), style: .cancel)
        let actions = [actionRecord, action3, action2, action1, actionCancel]
        actions.forEach { alert.addAction($0) }
        
        alert.popoverPresentationController?.sourceView = sender
        alert.popoverPresentationController?.sourceRect = sender.bounds
        
        present(alert, animated: true, completion: nil)
    }
}

extension GameDataTableViewController {
    /// この対戦の4人を PadeLog（パデルの試合記録アプリ）に渡し、試合作成を開く。
    /// 連携仕様は PadeLog 側の `MatchPrefill`（padelog://new-match、a_right / a_left / b_right / b_left）。
    /// ドライブ（右）・レベス（左）のポジションを、PadeLog の右・左の枠にそのまま対応させる。
    /// PadeLog が入っていなければ App Store の製品ページを開く。
    func openPadeLog(courtID: Int) {
        guard let court = viewModel.onCourts.value.first(where: { Int($0.courtID) == courtID }),
              let game = court.onGame else { return }
        let players = game.fetchAllPlayers()
        let keys: [(PositionType, String)] = [(.driveA, "a_right"), (.backA, "a_left"), (.driveB, "b_right"), (.backB, "b_left")]
        var components = URLComponents()
        components.scheme = "padelog"
        components.host = "new-match"
        var items = [URLQueryItem(name: "source", value: "padelovers")]
        if let name = court.name, !name.isEmpty { items.append(URLQueryItem(name: "title", value: name)) }
        for (position, key) in keys {
            if let name = players[position]?.name, !name.isEmpty { items.append(URLQueryItem(name: key, value: name)) }
        }
        components.queryItems = items
        guard let url = components.url else { return }
        UIApplication.shared.open(url) { opened in
            guard !opened, let store = URL(string: "https://apps.apple.com/app/id1586424565") else { return }
            UIApplication.shared.open(store)
        }
    }

    override func numberOfSections(in tableView: UITableView) -> Int { 2 }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        section == 1 ? String(localized: "待機中の選手（\(waitingPlayers.count)人）") : nil
    }

    override func tableView(_ tableView: UITableView, viewForFooterInSection section: Int) -> UIView? {
        guard section == 1 else { return nil }
        let footer = UITableViewHeaderFooterView(reuseIdentifier: nil)
        var configuration = UIListContentConfiguration.plainFooter()
        configuration.text = String(localized: "参加がオンで、試合に入っていない選手です。固定ペアの相方が休憩中・試合中でも出場できます。次の出場を確約する順番ではありません。")
        configuration.textProperties.numberOfLines = 0
        footer.contentConfiguration = configuration
        return footer
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        section == 0 ? viewModel.onCourts.value.count : max(1, waitingPlayers.count)
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        
        if indexPath.section == 1 {
            let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
            var config = cell.defaultContentConfiguration()
            if waitingPlayers.isEmpty { config.text = String(localized: "待機中の選手はいません") }
            else {
                let player = waitingPlayers[indexPath.row]
                config.text = player.name ?? String(localized: "選手")
                config.secondaryText = String(localized: "試合回数 \(player.counts)回")
            }
            config.textProperties.numberOfLines = 0
            cell.contentConfiguration = config
            cell.selectionStyle = .none
            return cell
        }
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
