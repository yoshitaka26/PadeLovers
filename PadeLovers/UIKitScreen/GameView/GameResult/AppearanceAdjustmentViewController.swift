import UIKit

final class AppearanceAdjustmentViewController: UITableViewController {
    /// 画面記録（モーダルを閉じたら背面の画面を記録し直す）
    private let analyticsScreen = AnalyticsScreenUIKitTracker("appearance_adjustment")
    private let player: Player
    private let storage: CoreDataManager
    private let originalCount: Int16
    private let completedCount: Int
    private let history: [AppearanceAdjustment]?
    private let countField = UITextField()
    var onSaved: (() -> Void)?

    init(player: Player, completedCount: Int, storage: CoreDataManager) {
        self.player = player
        self.storage = storage
        self.originalCount = player.counts
        self.completedCount = completedCount
        self.history = storage.appearanceAdjustments(for: player)?.reversed()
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
        title = String(localized: "試合回数を変更")
        navigationItem.prompt = player.name ?? String(localized: "選手")
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: String(localized: "キャンセル"), style: .plain, target: self, action: #selector(close))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: String(localized: "保存"), style: .done, target: self, action: #selector(save))
        navigationItem.rightBarButtonItem?.isEnabled = history != nil
        isModalInPresentation = true
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 70
        tableView.keyboardDismissMode = .onDrag
        countField.text = String(originalCount)
        countField.keyboardType = .numberPad
        countField.accessibilityLabel = String(localized: "試合回数")
        countField.addAction(UIAction { [weak self] _ in self?.countField.selectAll(nil) }, for: .editingDidBegin)

    }
    override func numberOfSections(in tableView: UITableView) -> Int { 2 }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        section == 0 ? 2 : max(1, history?.count ?? 0)
    }
    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        section == 0 ? String(localized: "試合回数") : String(localized: "変更履歴")
    }
    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        section == 0 ? String(localized: "0〜999回で変更できます。次の組み合わせの出場優先度に反映されます。終了した試合・勝敗・順位・プレイ時間は変わりません。") : String(localized: "この画面で保存した変更を表示します。試合終了時に増えた回数は含みません。")
    }
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        cell.selectionStyle = .none
        if indexPath.section == 0 && indexPath.row == 0 {
            let field = countField
            field.font = .preferredFont(forTextStyle: .body)
            field.adjustsFontForContentSizeCategory = true
            field.borderStyle = .roundedRect
            field.translatesAutoresizingMaskIntoConstraints = false
            cell.contentView.addSubview(field)
            NSLayoutConstraint.activate([
                field.leadingAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.leadingAnchor),
                field.trailingAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.trailingAnchor),
                field.topAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.topAnchor),
                field.bottomAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.bottomAnchor),
                field.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
            ])
        } else {
            var config = cell.defaultContentConfiguration()
            config.textProperties.numberOfLines = 0
            config.secondaryTextProperties.numberOfLines = 0
            if indexPath.section == 0 {
                config.text = String(localized: "実際に終了した試合：\(completedCount)試合")
                config.secondaryText = String(localized: "現在の試合回数：\(originalCount)回")
            } else if let history, !history.isEmpty {
                let entry = history[indexPath.row]
                config.text = String(localized: "\(entry.before)回 → \(entry.after)回")
                config.secondaryText = entry.date.formatted(date: .numeric, time: .standard) + (entry.note.isEmpty ? "" : "\n\(entry.note)")
            } else {
                config.text = history == nil ? String(localized: "変更履歴を読み込めません") : String(localized: "変更履歴はありません")
                config.secondaryText = history == nil ? String(localized: "履歴を保護するため保存できません。") : nil
            }
            cell.contentConfiguration = config
        }
        return cell
    }
    @objc private func close() { dismiss(animated: true) }
    @objc private func save() {
        view.endEditing(true)
        guard let count = Int((countField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)),
              storage.adjustAppearances(for: player, expectedCount: originalCount, count: count, note: "") else {
            let alert = UIAlertController(title: String(localized: "保存できません"), message: String(localized: "0〜999の回数を入力してください。回数や試合が変更された場合は、開き直して確認してください。"), preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: String(localized: "閉じる"), style: .cancel))
            present(alert, animated: true)
            return
        }
        NotificationCenter.default.post(name: .updateDataNotificationByEditData, object: nil)
        dismiss(animated: true, completion: onSaved)
    }
}
