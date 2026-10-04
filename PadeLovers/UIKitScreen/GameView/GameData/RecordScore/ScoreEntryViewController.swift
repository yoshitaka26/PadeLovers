import UIKit

final class ScoreEntryViewController: UITableViewController {
    private let storage: CoreDataManager
    private let game: Game
    private let justFinished: Bool
    private let playTime: String?
    private var drafts: [[String]]
    private let players: [Player]
    var onSaved: (() -> Void)?

    init(game: Game, justFinished: Bool, storage: CoreDataManager = .shared) {
        self.storage = storage
        self.game = game
        self.justFinished = justFinished
        let recorded = MatchResultSummary.sets(game.score)
        // 既存の3列はそのまま保持し、末尾の未使用セットだけを表示から省く。
        if let score = game.score, !recorded.isEmpty {
            var values = [[score.score1A, score.score1B], [score.score2A, score.score2B], [score.score3A, score.score3B]]
            while values.count > 1 && values.last == [0, 0] { values.removeLast() }
            drafts = values.map { $0.map(String.init) }
        } else { drafts = [["0", "0"]] }
        if let saved = game.score?.playTime { playTime = saved }
        else if justFinished, let start = game.startAt { playTime = String(Int(max(0, Date().timeIntervalSince(start)) / 60)) }
        else { playTime = nil }
        players = game.padelID.map { storage.loadAllPlayers(uuidString: $0.uuidString) } ?? []
        super.init(style: .insetGrouped)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "スコアを記録"
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: justFinished ? "あとで入力" : "キャンセル", style: .plain, target: self, action: #selector(close))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "保存", style: .done, target: self, action: #selector(save))
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 70
        tableView.keyboardDismissMode = .onDrag
        isModalInPresentation = true
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (controller: ScoreEntryViewController, _: UITraitCollection) in
            controller.tableView.reloadData()
        }
    }
    @objc private func close() { dismiss(animated: true) }
    override func numberOfSections(in tableView: UITableView) -> Int { drafts.count + 2 }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if section == 0 { return 1 }
        if section == drafts.count + 1 { return (drafts.count < 3 ? 1 : 0) + (drafts.count > 1 ? 1 : 0) }
        return 2
    }
    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        if section > 0 && section <= drafts.count { return "第\(section)セット" }
        return nil
    }
    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        if section == 0 { return justFinished ? "試合は終了済みです。スコアはあとから試合結果で入力できます。" : "保存するまで元のスコアは変わりません。" }
        if section == drafts.count + 1 { return "最大3セット。数字をタップして直接入力できます。0〜99に対応し、練習試合の同点も記録できます。" }
        return nil
    }
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        if indexPath.section == 0 {
            var config = cell.defaultContentConfiguration()
            config.text = "チームA：\(MatchResultSummary.teamNames(game: game, players: players, teamA: true))\n\nチームB：\(MatchResultSummary.teamNames(game: game, players: players, teamA: false))"
            config.textProperties.font = .preferredFont(forTextStyle: .body)
            config.textProperties.numberOfLines = 0
            config.secondaryTextProperties.numberOfLines = 0
            cell.contentConfiguration = config
            cell.selectionStyle = .none
        } else if indexPath.section <= drafts.count {
            let set = indexPath.section - 1, team = indexPath.row
            let label = UILabel()
            label.text = team == 0 ? "チームA" : "チームB"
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
            field.accessibilityLabel = "第\(set + 1)セット・\(label.text ?? "")のスコア"
            let stepper = UIStepper()
            stepper.maximumValue = 99
            stepper.value = Double(drafts[set][team]) ?? 0
            stepper.accessibilityLabel = "第\(set + 1)セット・\(label.text ?? "")のスコアを増減"
            field.addAction(UIAction { [weak self, weak field, weak stepper] _ in
                guard let self, let field, self.drafts.indices.contains(set) else { return }
                self.drafts[set][team] = field.text ?? ""
                if let value = Double(field.text ?? ""), (0...99).contains(value) { stepper?.value = value }
            }, for: .editingChanged)
            field.addAction(UIAction { [weak field] _ in field?.selectAll(nil) }, for: .editingDidBegin)
            stepper.addAction(UIAction { [weak self, weak field, weak stepper] _ in
                guard let self, let stepper, self.drafts.indices.contains(set) else { return }
                self.drafts[set][team] = String(Int(stepper.value))
                field?.text = self.drafts[set][team]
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
            config.text = adds ? "セットを追加" : "最後のセットを外す"
            config.image = UIImage(systemName: adds ? "plus.circle" : "minus.circle")
            config.textProperties.color = adds ? .tintColor : .systemRed
            cell.contentConfiguration = config
            cell.accessibilityTraits = .button
        }
        return cell
    }
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard indexPath.section == drafts.count + 1 else { return }
        view.endEditing(true)
        if drafts.count < 3 && indexPath.row == 0 { drafts.append(["0", "0"]); tableView.reloadData() }
        else {
            let alert = UIAlertController(title: "最後のセットを外しますか？", message: "保存すると、このセットのスコアは記録から外れます。", preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "キャンセル", style: .cancel))
            alert.addAction(UIAlertAction(title: "外す", style: .destructive) { [weak self] _ in self?.drafts.removeLast(); self?.tableView.reloadData() })
            present(alert, animated: true)
        }
    }
    @objc private func save() {
        view.endEditing(true)
        let values = drafts.map { $0.compactMap { Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) } }
        guard storage.saveResult(game: game, sets: values, playTime: playTime) else {
            let alert = UIAlertController(title: "保存できません", message: "各セットに0〜99のスコアを入力してください。両方0のセットは外してください。試合が変更・削除された場合も保存できません。", preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "閉じる", style: .cancel))
            present(alert, animated: true)
            return
        }
        onSaved?()
        dismiss(animated: true)
    }
}
