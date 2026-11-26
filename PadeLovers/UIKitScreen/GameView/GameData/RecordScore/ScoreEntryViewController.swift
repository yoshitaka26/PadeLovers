import UIKit

final class ScoreEntryViewController: UITableViewController {
    /// 画面記録（モーダルを閉じたら背面の画面を記録し直す）
    private let analyticsScreen = AnalyticsScreenUIKitTracker("score_entry")
    private let storage: CoreDataManager
    private let game: Game
    private let justFinished: Bool
    private let playTime: String?
    private var drafts: [[String]]
    private var entryMode: Int
    private var selectedOutcome: Int?
    private let players: [Player]
    var onSaved: (() -> Void)?
    var onClosed: (() -> Void)?
    var savesAndContinues = false

    init(game: Game, justFinished: Bool, storage: CoreDataManager = .shared) {
        self.storage = storage
        self.game = game
        self.justFinished = justFinished
        let quick = storage.quickResult(for: game)
        let recorded = MatchResultSummary.sets(game.score)
        entryMode = quick.map { $0.kind == .outcome ? 0 : 1 } ?? (recorded.isEmpty ? 0 : 1)
        selectedOutcome = quick?.kind == .outcome ? quick?.outcome : nil
        // 既存の3列はそのまま保持し、末尾の未使用セットだけを表示から省く。
        if let quick, quick.kind == .games {
            drafts = [[String(quick.a), String(quick.b)]]
        } else if quick == nil, let score = game.score, !recorded.isEmpty {
            var values = [[score.score1A, score.score1B], [score.score2A, score.score2B], [score.score3A, score.score3B]]
            while values.count > 1 && values.last == [0, 0] { values.removeLast() }
            drafts = values.map { $0.map(String.init) }
        } else { drafts = [["0", "0"]] }
        if let saved = storage.recordedPlayTime(game) { playTime = saved }
        else if justFinished, let start = game.startAt { playTime = String(Int(max(0, Date().timeIntervalSince(start)) / 60)) }
        else { playTime = nil }
        players = game.padelID.map { storage.loadAllPlayers(uuidString: $0.uuidString) } ?? []
        super.init(style: .insetGrouped)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        analyticsScreen.viewDidAppear()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        analyticsScreen.viewDidDisappear(of: self)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = String(localized: "結果を記録")
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: justFinished ? String(localized: "あとで入力") : String(localized: "キャンセル"), style: .plain, target: self, action: #selector(close))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: savesAndContinues ? String(localized: "保存して次へ") : String(localized: "保存"), style: .done, target: self, action: #selector(save))
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 70
        tableView.keyboardDismissMode = .onDrag
        isModalInPresentation = true
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (controller: ScoreEntryViewController, _: UITraitCollection) in
            controller.tableView.reloadData()
        }
    }
    @objc private func close() { dismiss(animated: true, completion: onClosed) }
    override func numberOfSections(in tableView: UITableView) -> Int { entryMode == 1 ? drafts.count + 2 : 2 }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if section == 0 { return 2 }
        if entryMode == 0 { return 3 }
        if section == drafts.count + 1 { return (drafts.count < 3 ? 1 : 0) + (drafts.count > 1 ? 1 : 0) }
        return 2
    }
    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        if section == 1 && entryMode == 0 { return String(localized: "勝敗を選択") }
        if section == 1 && drafts.count == 1 { return String(localized: "ゲーム数") }
        if section > 0 && section <= drafts.count { return String(localized: "第\(section)セット") }
        return nil
    }
    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        if section == 0 { return justFinished ? String(localized: "試合は終了済みです。結果はあとから入力できます。") : String(localized: "保存するまで変更は反映されません。") }
        if entryMode == 0 { return String(localized: "勝敗だけで記録できます。ゲーム数は不要です。") }
        if section == drafts.count + 1 { return String(localized: "両チームのゲーム数を入力します。複数セット行った場合はセットを追加できます（最大3セット）。同数は引き分けです。") }
        return nil
    }
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        if indexPath.section == 0 && indexPath.row == 1 {
            let mode = UISegmentedControl(items: [String(localized: "勝敗だけ"), String(localized: "スコアを入力")])
            mode.selectedSegmentIndex = entryMode
            mode.addAction(UIAction { [weak self, weak mode] _ in
                guard let self, let mode else { return }
                self.view.endEditing(true)
                self.entryMode = mode.selectedSegmentIndex
                self.tableView.reloadData()
            }, for: .valueChanged)
            mode.translatesAutoresizingMaskIntoConstraints = false
            cell.contentView.addSubview(mode)
            NSLayoutConstraint.activate([
                mode.leadingAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.leadingAnchor),
                mode.trailingAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.trailingAnchor),
                mode.topAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.topAnchor),
                mode.bottomAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.bottomAnchor),
                mode.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
            ])
            cell.selectionStyle = .none
        } else if indexPath.section == 0 {
            var config = cell.defaultContentConfiguration()
            config.text = String(localized: "チームA：\(MatchResultSummary.teamNames(game: game, players: players, teamA: true))\n\nチームB：\(MatchResultSummary.teamNames(game: game, players: players, teamA: false))")
            config.textProperties.font = .preferredFont(forTextStyle: .body)
            config.textProperties.numberOfLines = 0
            config.secondaryTextProperties.numberOfLines = 0
            cell.contentConfiguration = config
            cell.selectionStyle = .none
        } else if entryMode == 0 {
            let outcomes = [1, -1, 0]
            var config = cell.defaultContentConfiguration()
            config.text = [String(localized: "チームAの勝ち"), String(localized: "チームBの勝ち"), String(localized: "引き分け")][indexPath.row]
            config.secondaryText = indexPath.row < 2 ? MatchResultSummary.teamNames(game: game, players: players, teamA: indexPath.row == 0) : nil
            config.secondaryTextProperties.numberOfLines = 0
            cell.contentConfiguration = config
            cell.accessoryType = selectedOutcome == outcomes[indexPath.row] ? .checkmark : .none
            cell.accessibilityTraits = selectedOutcome == outcomes[indexPath.row] ? [.button, .selected] : .button
        } else if indexPath.section <= drafts.count {
            let set = indexPath.section - 1, team = indexPath.row
            let isGameCount = drafts.count == 1
            let label = UILabel()
            label.text = team == 0 ? String(localized: "チームA") : String(localized: "チームB")
            label.font = .preferredFont(forTextStyle: .body)
            label.adjustsFontForContentSizeCategory = true
            let field = UITextField()
            field.text = drafts[set][team]
            field.keyboardType = .numberPad
            field.borderStyle = .roundedRect
            field.textAlignment = .center
            field.font = .preferredFont(forTextStyle: .title2)
            field.adjustsFontForContentSizeCategory = true
            field.widthAnchor.constraint(greaterThanOrEqualToConstant: 64).isActive = true
            field.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
            field.accessibilityLabel = isGameCount ? String(localized: "\(label.text ?? "")のゲーム数") : String(localized: "第\(set + 1)セット・\(label.text ?? "")のスコア")
            let stepper = UIStepper()
            stepper.maximumValue = 99
            stepper.value = Double(field.text ?? "") ?? 0
            stepper.accessibilityLabel = isGameCount ? String(localized: "\(label.text ?? "")のゲーム数を増減") : String(localized: "第\(set + 1)セット・\(label.text ?? "")のスコアを増減")
            field.addAction(UIAction { [weak self, weak field, weak stepper] _ in
                guard let self, let field, self.drafts.indices.contains(set) else { return }
                self.drafts[set][team] = field.text ?? ""
                if let value = Double(field.text ?? ""), (0...99).contains(value) { stepper?.value = value }
            }, for: .editingChanged)
            field.addAction(UIAction { [weak field] _ in field?.selectAll(nil) }, for: .editingDidBegin)
            stepper.addAction(UIAction { [weak self, weak field, weak stepper] _ in
                guard let self, let stepper, self.drafts.indices.contains(set) else { return }
                let value = String(Int(stepper.value))
                self.drafts[set][team] = value
                field?.text = value
            }, for: .valueChanged)
            let inputs = UIStackView(arrangedSubviews: [field, stepper])
            inputs.spacing = 16
            inputs.alignment = .center
            let row = UIStackView(arrangedSubviews: [label, inputs])
            row.axis = traitCollection.preferredContentSizeCategory.isAccessibilityCategory ? .vertical : .horizontal
            row.spacing = 16
            row.translatesAutoresizingMaskIntoConstraints = false
            cell.contentView.addSubview(row)
            NSLayoutConstraint.activate([
                row.topAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.topAnchor),
                row.bottomAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.bottomAnchor),
                row.leadingAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.leadingAnchor),
                row.trailingAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.trailingAnchor)
            ])
            cell.selectionStyle = .none
        } else {
            let adds = drafts.count < 3 && indexPath.row == 0
            var config = cell.defaultContentConfiguration()
            config.text = adds ? String(localized: "セットを追加") : String(localized: "最後のセットを外す")
            config.image = UIImage(systemName: adds ? "plus.circle" : "minus.circle")
            config.textProperties.color = adds ? .tintColor : .systemRed
            cell.contentConfiguration = config
            cell.accessibilityTraits = .button
        }
        return cell
    }
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if entryMode == 0 && indexPath.section == 1 {
            selectedOutcome = [1, -1, 0][indexPath.row]
            tableView.reloadSections(IndexSet(integer: 1), with: .none)
            return
        }
        guard entryMode == 1, indexPath.section == drafts.count + 1 else { return }
        view.endEditing(true)
        if drafts.count < 3 && indexPath.row == 0 { drafts.append(["0", "0"]); tableView.reloadData() }
        else {
            let alert = UIAlertController(title: String(localized: "最後のセットを外しますか？"), message: String(localized: "保存すると、このセットのスコアは記録から外れます。"), preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: String(localized: "キャンセル"), style: .cancel))
            alert.addAction(UIAlertAction(title: String(localized: "外す"), style: .destructive) { [weak self] _ in self?.drafts.removeLast(); self?.tableView.reloadData() })
            present(alert, animated: true)
        }
    }
    @objc private func save() {
        view.endEditing(true)
        let values = drafts.map { $0.compactMap { Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) } }
        let saved: Bool
        if entryMode == 0, let selectedOutcome {
            saved = storage.saveQuickResult(game: game, result: QuickMatchResult(kind: .outcome, a: selectedOutcome > 0 ? 1 : 0, b: selectedOutcome < 0 ? 1 : 0, playTime: playTime))
        } else if entryMode == 1, drafts.count == 1, values[0].count == 2 {
            let a = values[0][0], b = values[0][1]
            saved = storage.saveQuickResult(game: game, result: QuickMatchResult(kind: .games, a: a, b: b, playTime: playTime))
        } else if entryMode == 1 {
            saved = storage.saveResult(game: game, sets: values, playTime: playTime)
        } else { saved = false }
        guard saved else {
            let alert = UIAlertController(title: String(localized: "保存できません"), message: String(localized: "勝敗を選ぶか、0〜99のゲーム数を入力してください。複数セットでは両方0のセットを外してください。試合が変更・削除された場合も保存できません。"), preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: String(localized: "閉じる"), style: .cancel))
            present(alert, animated: true)
            return
        }
        // 閉じた画面の寿命に依存せず、次画面はdismiss完了後に開く。
        let savedCallback = onSaved
        let closed = onClosed
        dismiss(animated: true) {
            savedCallback?()
            closed?()
        }
    }
}
