import UIKit

final class CommonDataViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let viewModel = CommonDataViewModel()
    private let mode = UISegmentedControl(items: [String(localized: "メンバー"), String(localized: "コート")])
    private let rosterButton = UIButton(type: .system)
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private var showsCourts: Bool { mode.selectedSegmentIndex == 1 }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemGroupedBackground
        mode.selectedSegmentIndex = 0
        mode.addTarget(self, action: #selector(refresh), for: .valueChanged)
        rosterButton.configuration = .tinted()
        rosterButton.showsMenuAsPrimaryAction = true
        let controls = UIStackView(arrangedSubviews: [mode, rosterButton])
        controls.axis = .vertical
        controls.spacing = 12
        tableView.dataSource = self
        tableView.delegate = self
        tableView.estimatedRowHeight = 60
        for child in [controls, tableView] {
            child.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(child)
        }
        NSLayoutConstraint.activate([
            controls.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            controls.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 20),
            controls.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -20),
            rosterButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
            tableView.topAnchor.constraint(equalTo: controls.bottomAnchor, constant: 8),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        refresh()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refresh()
    }

    @objc private func refresh() {
        viewModel.reload()
        rosterButton.isHidden = showsCourts
        rosterButton.setTitle(viewModel.selectedGroup?.name ?? String(localized: "名簿を選択"), for: .normal)
        rosterButton.accessibilityHint = String(localized: "名簿を切り替えます")
        rosterButton.menu = UIMenu(title: String(localized: "名簿を選択"), children: viewModel.groups.map { group in
            UIAction(title: group.name ?? String(localized: "名簿"), state: group == viewModel.selectedGroup ? .on : .off) { [weak self] _ in
                self?.viewModel.select(group)
                self?.refresh()
            }
        })
        tableView.reloadData()
    }

    func numberOfSections(in tableView: UITableView) -> Int { showsCourts ? 1 : 2 }
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if showsCourts { return UserDefaultsUtil.shared.courtNames.count }
        if section == 0 { return 1 }
        return viewModel.members.count + (viewModel.emptySlot == nil ? 0 : 1)
    }
    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        if showsCourts { return String(localized: "コート名") }
        return section == 0 ? nil : String(localized: "登録メンバー · \(viewModel.members.count)人")
    }
    func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        if showsCourts { return String(localized: "新しく始める試合のコート名に使います。") }
        guard section == 1 else { return nil }
        return String(localized: "1つの名簿に最大21人。ここでの変更は、すでに始めた試合には反映されません。")
    }
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .value1, reuseIdentifier: nil)
        var config = cell.defaultContentConfiguration()
        config.textProperties.numberOfLines = 0
        config.secondaryTextProperties.numberOfLines = 0
        if showsCourts {
            config.text = UserDefaultsUtil.shared.courtNames[indexPath.row]
            config.secondaryText = String(localized: "コート\(indexPath.row + 1)")
        } else if indexPath.section == 0 {
            config.text = String(localized: "名簿名")
            config.secondaryText = viewModel.selectedGroup?.name
        } else if indexPath.row < viewModel.members.count {
            config.text = viewModel.members[indexPath.row].name
        } else {
            config.text = String(localized: "メンバーを追加")
            config.textProperties.color = view.tintColor
        }
        cell.contentConfiguration = config
        cell.accessoryType = .disclosureIndicator
        cell.accessibilityTraits = .button
        cell.accessibilityHint = String(localized: "タップして編集")
        return cell
    }
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if showsCourts {
            let index = indexPath.row
            editName(title: String(localized: "コート名を変更"), value: UserDefaultsUtil.shared.courtNames[index]) { text in
                var names = UserDefaultsUtil.shared.courtNames
                guard names.indices.contains(index) else { return false }
                names[index] = text
                UserDefaultsUtil.shared.courtNames = names
                return true
            }
        } else if indexPath.section == 0 {
            editName(title: String(localized: "名簿名を変更"), value: viewModel.selectedGroup?.name ?? "") { [weak self] text in
                self?.viewModel.renameGroup(text) ?? false
            }
        } else {
            let member = indexPath.row < viewModel.members.count ? viewModel.members[indexPath.row] : viewModel.emptySlot
            guard let member else { return }
            editName(title: member.name?.isEmpty == false ? String(localized: "名前を変更") : String(localized: "メンバーを追加"), value: member.name ?? "") { [weak self] text in
                self?.viewModel.renamePlayer(member, text: text) ?? false
            }
        }
    }
    private func editName(title: String, value: String, save: @escaping (String) -> Bool) {
        let alert = UIAlertController(title: title, message: String(localized: "1〜30文字で入力してください。"), preferredStyle: .alert)
        alert.addTextField { field in
            field.text = value
            field.placeholder = String(localized: "名前")
            field.clearButtonMode = .whileEditing
        }
        alert.addAction(UIAlertAction(title: String(localized: "キャンセル"), style: .cancel))
        alert.addAction(UIAlertAction(title: String(localized: "保存"), style: .default) { [weak self, weak alert] _ in
            let text = (alert?.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty, text.count <= 30, save(text) else { self?.showError(); return }
            self?.refresh()
        })
        present(alert, animated: true)
    }
    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard !showsCourts, indexPath.section == 1, indexPath.row < viewModel.members.count else { return nil }
        let member = viewModel.members[indexPath.row]
        let action = UIContextualAction(style: .destructive, title: String(localized: "名簿から外す")) { [weak self] _, _, completion in
            guard let self else { completion(false); return }
            let alert = UIAlertController(title: String(localized: "\(member.name ?? String(localized: "メンバー"))を名簿から外しますか？"), message: String(localized: "開始済みの試合と記録は残ります。"), preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: String(localized: "キャンセル"), style: .cancel) { _ in completion(false) })
            alert.addAction(UIAlertAction(title: String(localized: "名簿から外す"), style: .destructive) { [weak self] _ in
                guard let self else { completion(false); return }
                let saved = self.viewModel.removePlayer(member)
                completion(saved)
                if saved { self.refresh() } else { self.showError() }
            })
            self.present(alert, animated: true)
        }
        let config = UISwipeActionsConfiguration(actions: [action])
        config.performsFirstActionWithFullSwipe = false
        return config
    }
    private func showError() {
        let alert = UIAlertController(title: String(localized: "保存できません"), message: String(localized: "1〜30文字の名前を入力して、もう一度お試しください。"), preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: String(localized: "閉じる"), style: .cancel))
        present(alert, animated: true)
    }
}
