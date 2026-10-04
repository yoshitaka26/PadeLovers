import UIKit

final class MatchResultsViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let sessionID: String
    private let storage: CoreDataManager
    private let mode = UISegmentedControl(items: ["試合", "順位・選手"])
    private let summary = UILabel()
    private let table = UITableView(frame: .zero, style: .insetGrouped)
    private var games: [Game] = []
    private let filter = UISegmentedControl(items: ["すべて", "未入力"])
    private let batchButton = UIButton(type: .system)
    private let shareButton = UIButton(type: .system)
    private let actions = UIStackView()
    private let controls = UIStackView()
    private var shownGames: [Game] { filter.selectedSegmentIndex == 1 ? MatchResultSummary.unrecordedGames(games, storage: storage) : games }
    private var players: [Player] = []
    private var standings: [MatchResultSummary.Standing] = []

    init(sessionID: String, storage: CoreDataManager = .shared) {
        self.storage = storage
        self.sessionID = sessionID
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemGroupedBackground
        mode.selectedSegmentIndex = 0
        mode.addTarget(self, action: #selector(changeMode), for: .valueChanged)
        summary.font = .preferredFont(forTextStyle: .subheadline)
        summary.adjustsFontForContentSizeCategory = true
        summary.textColor = .secondaryLabel
        summary.numberOfLines = 0
        filter.selectedSegmentIndex = 0
        filter.addTarget(self, action: #selector(changeMode), for: .valueChanged)
        batchButton.setTitle("未入力をまとめて記録", for: .normal)
        batchButton.addTarget(self, action: #selector(startBatch), for: .touchUpInside)
        shareButton.setTitle("結果を共有", for: .normal)
        shareButton.addTarget(self, action: #selector(shareResults), for: .touchUpInside)
        for button in [batchButton, shareButton] {
            button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
            var configuration = UIButton.Configuration.plain()
            configuration.title = button.title(for: .normal)
            configuration.titleLineBreakMode = .byWordWrapping
            button.configuration = configuration
            button.titleLabel?.adjustsFontForContentSizeCategory = true
        }
        actions.addArrangedSubview(batchButton)
        actions.addArrangedSubview(shareButton)
        updateActionLayout()
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (controller: MatchResultsViewController, _: UITraitCollection) in
            controller.updateActionLayout()
            controller.table.reloadData()
        }
        actions.distribution = .fillEqually
        [mode, summary, filter, actions].forEach { controls.addArrangedSubview($0) }
        controls.axis = .vertical
        controls.spacing = 12
        controls.isLayoutMarginsRelativeArrangement = true
        controls.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 12, leading: 20, bottom: 4, trailing: 20)
        // 操作部もスクロールさせ、大きい文字で結果一覧が画面外へ押し出されるのを防ぐ。
        table.translatesAutoresizingMaskIntoConstraints = false
        table.tableHeaderView = controls
        view.addSubview(table)
        NSLayoutConstraint.activate([
            table.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            table.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            table.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            table.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        table.dataSource = self
        table.delegate = self
        table.rowHeight = UITableView.automaticDimension
        table.estimatedRowHeight = 140
        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: .updateDataNotificationByEditData, object: nil)
    }
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let width = table.bounds.width
        guard width > 0 else { return }
        let size = controls.systemLayoutSizeFitting(CGSize(width: width, height: 0), withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel)
        if abs(controls.frame.height - size.height) > 0.5 || controls.frame.width != width {
            controls.frame = CGRect(x: 0, y: 0, width: width, height: size.height)
            table.tableHeaderView = controls
        }
    }

    private func updateActionLayout() {
        actions.axis = traitCollection.preferredContentSizeCategory.isAccessibilityCategory ? .vertical : .horizontal
        view.setNeedsLayout()
    }
    deinit { NotificationCenter.default.removeObserver(self) }
    override func viewWillAppear(_ animated: Bool) { super.viewWillAppear(animated); reload() }
    @objc private func changeMode() { table.setContentOffset(.zero, animated: false); render() }
    @objc private func reload() {
        guard UUID(uuidString: sessionID) != nil else { return }
        games = storage.loadGamesForResult(uuidString: sessionID).sorted { $0.gameID > $1.gameID }
        players = storage.loadAllPlayers(uuidString: sessionID).filter { player in player.isPlaying || player.counts > 0 || !(storage.appearanceAdjustments(for: player)?.isEmpty ?? true) || games.contains { [$0.driveA, $0.backA, $0.driveB, $0.backB].contains(player.playerID) } }
        render()
    }
    private func render() {
        standings = MatchResultSummary.standings(players: players, games: games, storage: storage)
        let recorded = games.filter { MatchResultSummary.outcome($0, storage: storage) != nil }.count
        summary.text = "終了 \(games.count)試合　記録済み \(recorded)　未入力 \(games.count - recorded)"
        filter.isHidden = mode.selectedSegmentIndex != 0
        batchButton.isHidden = mode.selectedSegmentIndex != 0 || recorded == games.count
        batchButton.isEnabled = recorded < games.count
        shareButton.isEnabled = !games.isEmpty
        if mode.selectedSegmentIndex == 0 && shownGames.isEmpty {
            var empty = UIContentUnavailableConfiguration.empty()
            empty.image = UIImage(systemName: "sportscourt")
            empty.text = games.isEmpty ? "まだ終了した試合はありません" : "未入力の試合はありません"
            empty.secondaryText = games.isEmpty ? "試合が終わると、ここで結果を確認・入力できます。" : "すべての試合を記録済みです。"
            let emptyView = UIContentUnavailableView(configuration: empty)
            emptyView.frame = CGRect(x: 0, y: 0, width: table.bounds.width, height: 260)
            table.tableFooterView = emptyView
        } else { table.tableFooterView = nil }
        table.reloadData()
        view.setNeedsLayout()
    }
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { mode.selectedSegmentIndex == 0 ? shownGames.count : players.count }
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        cell.accessoryType = .disclosureIndicator
        let content = UIStackView()
        content.axis = .vertical
        content.spacing = 12
        var spoken: [String] = []
        if mode.selectedSegmentIndex == 0 {
            let game = shownGames[indexPath.row]
            let sets = MatchResultSummary.sets(game.score)
            let quick = storage.quickResult(for: game)
            let outcome = MatchResultSummary.outcome(game, storage: storage)
            let number = games.count - (games.firstIndex(of: game) ?? 0)
            let time = storage.recordedPlayTime(game).map { "記録時間 \($0)分" } ?? "時間未記録"
            content.addArrangedSubview(resultLabel("第\(number)試合  ·  \(time)", style: .subheadline, color: .secondaryLabel))
            spoken.append("第\(number)試合、\(time)")
            for teamA in [true, false] {
                let name = MatchResultSummary.teamNames(game: game, players: players, teamA: teamA)
                let wins = MatchResultSummary.wins(sets)
                let score: String
                if let quick, quick.kind == .games { score = String(teamA ? quick.a : quick.b) }
                else if quick == nil && !sets.isEmpty { score = String(teamA ? wins.a : wins.b) }
                else if let outcome { score = outcome == 0 ? "引分" : (outcome == (teamA ? 1 : -1) ? "勝ち" : "負け") }
                else { score = "—" }
                let names = UIStackView(arrangedSubviews: [
                    resultLabel(teamA ? "チームA" : "チームB", style: .caption1, color: .secondaryLabel),
                    resultLabel(name, style: .headline)
                ])
                names.axis = .vertical
                names.spacing = 4
                let value = resultLabel(score, style: .title2)
                value.setContentHuggingPriority(.required, for: .horizontal)
                value.setContentCompressionResistancePriority(.required, for: .horizontal)
                let row = UIStackView(arrangedSubviews: [names, value])
                row.axis = traitCollection.preferredContentSizeCategory.isAccessibilityCategory ? .vertical : .horizontal
                row.alignment = row.axis == .vertical ? .leading : .center
                row.spacing = 12
                content.addArrangedSubview(row)
                spoken.append("\(teamA ? "チームA" : "チームB")、\(name)、\(score)")
            }
            let detail: String
            if outcome == nil { detail = "結果を記録" }
            else if quick?.kind == .games { detail = "ゲーム数" + (outcome == 0 ? " · 引き分け" : "") }
            else if quick == nil {
                detail = "獲得セット数  ·  " + sets.map { "\($0[0])–\($0[1])" }.joined(separator: " / ")
            } else { detail = "勝敗のみ" }
            content.addArrangedSubview(resultLabel(detail, style: .subheadline, color: outcome == nil ? .tintColor : .secondaryLabel))
            spoken.append(detail)
            cell.accessibilityHint = outcome == nil ? "結果を入力" : "結果を修正"
        } else {
            let standing = standings[indexPath.row]
            let player = standing.player
            let matches = games.filter { [$0.driveA, $0.backA, $0.driveB, $0.backB].contains(player.playerID) }
            let rank = standing.rank.map { "\($0)位" } ?? "順位なし"
            let heading = "\(rank)  \(player.name ?? "選手")"
            content.addArrangedSubview(resultLabel(heading, style: .headline))
            let stats = UIStackView(arrangedSubviews: [
                resultMetric("\(standing.wins)", caption: "勝利"),
                resultMetric("\(standing.losses)", caption: "敗戦"),
                resultMetric("\(standing.draws)", caption: "引き分け")
            ])
            stats.axis = traitCollection.preferredContentSizeCategory.isAccessibilityCategory ? .vertical : .horizontal
            stats.spacing = 12
            stats.distribution = .fillEqually
            content.addArrangedSubview(stats)
            let time = MatchResultSummary.playTimeSummary(matches, storage: storage).replacingOccurrences(of: "合計プレイ時間：", with: "プレイ時間 ")
            let activity = "終了 \(matches.count)試合  ·  \(time)"
            content.addArrangedSubview(resultLabel(activity, style: .subheadline, color: .secondaryLabel))
            spoken = [heading, "\(standing.wins)勝、\(standing.losses)敗、\(standing.draws)引き分け", activity]
            if standing.missing > 0 {
                let missing = "結果未入力 \(standing.missing)試合"
                content.addArrangedSubview(resultLabel(missing, style: .subheadline, color: .secondaryLabel))
                spoken.append(missing)
            }
            let adjustment = "組み合わせ用 \(player.counts)回  ·  補正・履歴"
            content.addArrangedSubview(resultLabel(adjustment, style: .subheadline, color: .tintColor))
            spoken.append(adjustment)
            cell.accessibilityHint = "出場回数の補正と変更履歴"
        }
        content.translatesAutoresizingMaskIntoConstraints = false
        cell.contentView.addSubview(content)
        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.trailingAnchor),
            content.topAnchor.constraint(equalTo: cell.contentView.topAnchor, constant: 20),
            content.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor, constant: -20)
        ])
        cell.isAccessibilityElement = true
        cell.accessibilityTraits = .button
        cell.accessibilityLabel = spoken.joined(separator: "、")
        return cell
    }

    private func resultLabel(_ text: String, style: UIFont.TextStyle, color: UIColor = .label) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = .preferredFont(forTextStyle: style)
        label.adjustsFontForContentSizeCategory = true
        label.textColor = color
        label.numberOfLines = 0
        return label
    }

    private func resultMetric(_ value: String, caption: String) -> UIView {
        let stack = UIStackView(arrangedSubviews: [resultLabel(value, style: .title2), resultLabel(caption, style: .caption1, color: .secondaryLabel)])
        stack.axis = .vertical
        stack.spacing = 2
        return stack
    }

    func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        mode.selectedSegmentIndex == 1 ? "勝利数が多い順、同数は同順位です（1位・1位・3位）。記録のない選手には順位を付けません。出場数が異なる場合も勝利数で比較します。\nこのセッションの終了試合を集計しています。プレイ時間は組み合わせ作成から終了までの記録時間（分単位）の合計です。途中交代がある場合は、終了時の選手に試合全体の時間を計上します。進行中の試合と時間未記録の試合は合計に含みません。勝敗だけ・ゲーム数・セット別の記録を共通で集計します。" : nil
    }
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard mode.selectedSegmentIndex == 0 else {
            let player = standings[indexPath.row].player
            let completed = games.filter { [$0.driveA, $0.backA, $0.driveB, $0.backB].contains(player.playerID) }.count
            let editor = AppearanceAdjustmentViewController(player: player, completedCount: completed, storage: storage)
            editor.onSaved = { [weak self] in self?.reload() }
            present(UINavigationController(rootViewController: editor), animated: true)
            return
        }
        openEditor(game: shownGames[indexPath.row], batch: false)
    }

    @objc private func startBatch() {
        reload()
        guard let game = MatchResultSummary.unrecordedGames(games, storage: storage).last else { return }
        openEditor(game: game, batch: true)
    }

    private func openEditor(game: Game, batch: Bool) {
        let editor = ScoreEntryViewController(game: game, justFinished: false, storage: storage)
        editor.savesAndContinues = batch
        editor.navigationItem.prompt = "第\(games.count - (games.firstIndex(of: game) ?? 0))試合"
        editor.onSaved = { [weak self] in
            guard let self else { return }
            self.reload()
            guard batch else { return }
            if let next = MatchResultSummary.unrecordedGames(self.games, storage: self.storage).last {
                self.openEditor(game: next, batch: true)
            } else {
                let alert = UIAlertController(title: "すべて記録しました", message: "順位・選手で成績を確認できます。", preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "順位を見る", style: .default) { [weak self] _ in
                    self?.mode.selectedSegmentIndex = 1
                    self?.render()
                })
                self.present(alert, animated: true)
            }
        }
        let navigation = UINavigationController(rootViewController: editor)
        navigation.sheetPresentationController?.detents = [.large()]
        present(navigation, animated: true)
    }

    @objc private func shareResults() {
        reload()
        let text = MatchResultSummary.shareText(players: players, games: games, storage: storage)
        let preview = UIViewController()
        preview.title = "共有内容"
        let textView = UITextView()
        textView.text = text
        textView.isEditable = false
        textView.font = .preferredFont(forTextStyle: .body)
        textView.adjustsFontForContentSizeCategory = true
        preview.view = textView
        let navigation = UINavigationController(rootViewController: preview)
        preview.navigationItem.leftBarButtonItem = UIBarButtonItem(systemItem: .close, primaryAction: UIAction { [weak navigation] _ in navigation?.dismiss(animated: true) })
        preview.navigationItem.rightBarButtonItem = UIBarButtonItem(title: "共有", primaryAction: UIAction { [weak preview] _ in
            guard let preview else { return }
            let activity = UIActivityViewController(activityItems: [text], applicationActivities: nil)
            activity.popoverPresentationController?.barButtonItem = preview.navigationItem.rightBarButtonItem
            preview.present(activity, animated: true)
        })
        present(navigation, animated: true)
    }
}
