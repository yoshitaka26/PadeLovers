import UIKit

final class QuickPlayerReplacementViewController: UITableViewController {
    /// 画面記録（モーダルを閉じたら背面の画面を記録し直す）
    private let analyticsScreen = AnalyticsScreenUIKitTracker("player_replacement")
    private let sessionID: String
    private let courtID: Int
    private var source: Player?
    private var sourceGame: Game?
    private var choosingSource = false
    private var sections: [(String, [Player])] = []
    var onReplaced: (() -> Void)?

    init(sessionID: String, courtID: Int, selectedPlayerID: Int16?) {
        self.sessionID = sessionID
        self.courtID = courtID
        super.init(style: .insetGrouped)
        let storage = CoreDataManager.shared
        sourceGame = storage.loadOnGames(uuidString: sessionID).first { Int($0.court?.courtID ?? -1) == courtID }
        source = (sourceGame?.players?.allObjects as? [Player])?.first { $0.playerID == selectedPlayerID }
        choosingSource = source == nil
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        analyticsScreen.viewDidAppear()
        ScreenshotConfiguration.markReady(.swap)
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        analyticsScreen.viewDidDisappear(of: self)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = String(localized: "選手の操作")
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: String(localized: "名前を変更"), style: .plain, target: self, action: #selector(renameSource))
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: String(localized: "閉じる"), style: .plain, target: self, action: #selector(close))
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 64
        rebuild()
    }

    @objc private func close() { dismiss(animated: true) }

    @objc private func renameSource() {
        guard let source, !choosingSource else { return }
        presentPlayerNameEditor(player: source) { [weak self] in
            self?.rebuild()
            self?.onReplaced?()
        }
    }

    private func rebuild() {
        navigationItem.rightBarButtonItem?.isEnabled = source != nil && !choosingSource
        let storage = CoreDataManager.shared
        let current = storage.loadPlayersOfGameByCourtID(uuidString: sessionID, courtID: courtID)
        sections = [(String(localized: "操作する選手"), choosingSource ? current : source.map { [$0] } ?? [])]
        if !choosingSource, let source {
            let candidates = storage.loadPlayingPlayers(uuidString: sessionID).filter { $0 != source }
            sections += [
                (String(localized: "待機中の選手と交代"), candidates.filter { $0.onGame == nil }),
                (String(localized: "同じ試合で入れ替え"), candidates.filter { $0.onGame == sourceGame }),
                (String(localized: "別コートと入れ替え"), candidates.filter { $0.onGame != nil && $0.onGame != sourceGame })
            ]
        }
        tableView.reloadData()
    }

    override func numberOfSections(in tableView: UITableView) -> Int { sections.count }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if section == 1 { return max(1, sections[section].1.count + (sections[section].1.isEmpty ? 0 : 1)) }
        return max(1, sections[section].1.count)
    }
    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? { sections[section].0 }
    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        if section == 0 { return choosingSource ? String(localized: "名前変更・交代する選手をタップしてください。") : String(localized: "相手をタップすると反映します。別コート・固定ペアに影響する場合は確認します。") }
        return nil
    }
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        var config = cell.defaultContentConfiguration()
        config.textProperties.numberOfLines = 0
        config.secondaryTextProperties.numberOfLines = 0
        let players = sections[indexPath.section].1
        if players.isEmpty {
            config.text = indexPath.section == 1 ? String(localized: "待機中の選手はいません") : String(localized: "該当する選手はいません")
            config.textProperties.color = .secondaryLabel
            cell.selectionStyle = .none
        } else if indexPath.section == 1 && indexPath.row == players.count {
            config.text = String(localized: "待機中からおまかせ")
            config.secondaryText = String(localized: "試合回数の少ない人を優先")
            config.image = UIImage(systemName: "shuffle")
            cell.accessibilityTraits = .button
        } else {
            let player = players[indexPath.row]
            config.text = player.name ?? String(localized: "選手")
            config.secondaryText = String(localized: "\(location(player))・出場\(player.counts)回")
            config.image = UIImage(systemName: indexPath.section == 0 ? "person.crop.circle.fill" : "arrow.left.arrow.right")
            cell.accessoryType = indexPath.section == 0 ? .disclosureIndicator : .none
            cell.accessibilityTraits = .button
        }
        cell.contentConfiguration = config
        return cell
    }

    private func location(_ player: Player) -> String {
        guard let game = player.onGame else { return String(localized: "待機中") }
        let team = [game.driveA, game.backA].contains(player.playerID) ? String(localized: "チームA") : String(localized: "チームB")
        return String(localized: "\(game.court?.name ?? String(localized: "コート"))・\(team)")
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let players = sections[indexPath.section].1
        guard !players.isEmpty else { return }
        if indexPath.section == 0 {
            if choosingSource {
                source = players[indexPath.row]
                sourceGame = source?.onGame
                choosingSource = false
            } else { choosingSource = true }
            rebuild()
            return
        }
        let target: Player
        if indexPath.row == players.count {
            let minimum = players.map(\.counts).min()
            guard let random = players.filter({ $0.counts == minimum }).randomElement() else { return }
            target = random
        } else { target = players[indexPath.row] }
        selectTarget(target)
    }

    private func selectTarget(_ target: Player) {
        guard let source, let game = sourceGame else { return }
        let targetGame = target.onGame
        guard let pairs = CoreDataManager.shared.loadActiveFixedPairs(uuidString: sessionID) else {
            showError(String(localized: "固定ペアの設定を読み込めませんでした。交換は行っていません。"))
            return
        }
        let affectsPair = pairs.contains { $0.contains(source.playerID) || $0.contains(target.playerID) }
        let otherCourt = targetGame != nil && targetGame != game
        let apply = { [weak self] in
            guard let self else { return }
            guard GameOrganizeManager.shared.replacePlayer(source: source, target: target, expectedSourceGame: game, expectedTargetGame: targetGame) else {
                self.showError(String(localized: "試合の状態が変わったか、保存できませんでした。画面を閉じて選び直してください。"))
                return
            }
            UISelectionFeedbackGenerator().selectionChanged()
            self.onReplaced?()
            self.dismiss(animated: true)
        }
        if affectsPair || otherCourt {
            let message = String(localized: "\(source.name ?? String(localized: "選手"))（\(location(source))）と\(target.name ?? String(localized: "選手"))（\(location(target))）を入れ替えます。")
                + (affectsPair ? String(localized: "\nこの試合では固定ペアより手動の入れ替えを優先します。保存した固定ペアは変更しません。") : "")
            let alert = UIAlertController(title: String(localized: "入れ替えを確認"), message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: String(localized: "キャンセル"), style: .cancel))
            alert.addAction(UIAlertAction(title: String(localized: "入れ替える"), style: .default) { _ in apply() })
            present(alert, animated: true)
        } else { apply() }
    }

    private func showError(_ text: String) {
        let alert = UIAlertController(title: String(localized: "入れ替えできません"), message: text, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: String(localized: "閉じる"), style: .cancel))
        present(alert, animated: true)
    }
}
