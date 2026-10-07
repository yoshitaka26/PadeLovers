import UIKit
import RxSwift

final class RandomNumberTableViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    let viewModel = RandomNumberTableViewModel()
    private let disposeBag = DisposeBag()
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let countButton = UIButton(type: .system)
    private let createButton = UIButton(type: .system)
    private let previousButton = UIButton(type: .system)
    private let nextButton = UIButton(type: .system)
    private let currentButton = UIButton(type: .system)
    private let progressLabel = UILabel()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private var selectedCount = 6
    private var previousIdleSetting = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemGroupedBackground
        tableView.register(NumberedMatchCell.self, forCellReuseIdentifier: "match")
        tableView.dataSource = self
        tableView.delegate = self
        tableView.estimatedRowHeight = 150
        selectedCount = viewModel.playerNumber.value
        countButton.showsMenuAsPrimaryAction = true
        countButton.configuration = .tinted()
        updateCountMenu()
        createButton.configuration = .filled()
        createButton.setTitle(String(localized: "対戦表を作成"), for: .normal)
        createButton.addTarget(self, action: #selector(createTable), for: .touchUpInside)
        let settings = UIStackView(arrangedSubviews: [countButton, createButton])
        settings.spacing = 12
        settings.distribution = .fillEqually
        progressLabel.font = .preferredFont(forTextStyle: .footnote)
        progressLabel.adjustsFontForContentSizeCategory = true
        progressLabel.textColor = .secondaryLabel
        progressLabel.numberOfLines = 0
        let status = UIStackView(arrangedSubviews: [spinner, progressLabel])
        status.spacing = 8
        let top = UIStackView(arrangedSubviews: [settings, status])
        top.axis = .vertical
        top.spacing = 10
        var previousConfiguration = UIButton.Configuration.tinted()
        previousConfiguration.title = String(localized: "前の試合")
        previousButton.configuration = previousConfiguration
        previousButton.addTarget(self, action: #selector(previousMatch), for: .touchUpInside)
        var nextConfiguration = UIButton.Configuration.filled()
        nextConfiguration.title = String(localized: "次の試合")
        nextButton.configuration = nextConfiguration
        nextButton.addTarget(self, action: #selector(nextMatch), for: .touchUpInside)
        var currentConfiguration = UIButton.Configuration.plain()
        currentConfiguration.subtitle = String(localized: "現在の試合を表示")
        currentConfiguration.titleAlignment = .center
        currentConfiguration.titlePadding = 4
        currentButton.configuration = currentConfiguration
        currentButton.addTarget(self, action: #selector(scrollToCurrent), for: .touchUpInside)
        currentButton.accessibilityHint = String(localized: "現在の試合まで一覧を移動します")
        let actions = UIStackView(arrangedSubviews: [previousButton, nextButton])
        actions.spacing = 12
        actions.distribution = .fillEqually
        let bottom = UIStackView(arrangedSubviews: [currentButton, actions])
        bottom.axis = .vertical
        bottom.spacing = 8
        let dock = UIView()
        dock.backgroundColor = .secondarySystemGroupedBackground
        let separator = UIView()
        separator.backgroundColor = .separator
        for child in [top, tableView, dock] {
            child.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(child)
        }
        for child in [bottom, separator] {
            child.translatesAutoresizingMaskIntoConstraints = false
            dock.addSubview(child)
        }
        NSLayoutConstraint.activate([
            top.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            top.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 20),
            top.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -20),
            tableView.topAnchor.constraint(equalTo: top.bottomAnchor, constant: 4),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: dock.topAnchor),
            dock.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            dock.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            dock.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            separator.topAnchor.constraint(equalTo: dock.topAnchor),
            separator.leadingAnchor.constraint(equalTo: dock.leadingAnchor),
            separator.trailingAnchor.constraint(equalTo: dock.trailingAnchor),
            separator.heightAnchor.constraint(equalToConstant: 0.5),
            bottom.topAnchor.constraint(equalTo: dock.topAnchor, constant: 8),
            bottom.leadingAnchor.constraint(equalTo: top.leadingAnchor),
            bottom.trailingAnchor.constraint(equalTo: top.trailingAnchor),
            bottom.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8),
            previousButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 50),
            currentButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
            settings.heightAnchor.constraint(greaterThanOrEqualToConstant: 48)
        ])
        viewModel.reloadView.subscribe(onNext: { [weak self] in
            self?.tableView.reloadData()
            self?.updateControls()
            self?.scrollToCurrent()
        }).disposed(by: disposeBag)
        viewModel.isGenerating.subscribe(onNext: { [weak self] _ in self?.updateControls() }).disposed(by: disposeBag)
        viewModel.errorAlert.subscribe(onNext: { [weak self] in
            let alert = UIAlertController(title: String(localized: "対戦表を作成できませんでした"), message: String(localized: "もう一度お試しください。"), preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: String(localized: "閉じる"), style: .cancel))
            self?.present(alert, animated: true)
        }).disposed(by: disposeBag)
        if viewModel.numberTables.value.isEmpty {
            viewModel.generate(playerCount: selectedCount)
        } else {
            updateControls()
            tableView.reloadData()
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        scrollToCurrent()
        ScreenshotConfiguration.markReady(.rotation)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        previousIdleSetting = UIApplication.shared.isIdleTimerDisabled
        UIApplication.shared.isIdleTimerDisabled = true
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        UIApplication.shared.isIdleTimerDisabled = previousIdleSetting
    }

    private func updateCountMenu() {
        countButton.setTitle(String(localized: "\(selectedCount)人 ▾"), for: .normal)
        countButton.accessibilityLabel = String(localized: "参加人数、\(selectedCount)人")
        countButton.menu = UIMenu(title: String(localized: "参加人数"), children: (4...16).map { count in
            UIAction(title: String(localized: "\(count)人"), state: count == selectedCount ? .on : .off) { [weak self] _ in
                self?.selectedCount = count
                self?.updateCountMenu()
            }
        })
    }

    private func updateControls() {
        let busy = viewModel.isGenerating.value
        let total = viewModel.numberTables.value.count
        let current = viewModel.onMatchNumber.value
        countButton.isEnabled = !busy
        createButton.isEnabled = !busy
        previousButton.isEnabled = !busy && current > 0
        nextButton.isEnabled = !busy && current + 1 < total
        currentButton.isEnabled = !busy && total > 0
        currentButton.configuration?.title = total > 0 ? String(localized: "第\(current + 1)試合 / 全\(total)試合") : String(localized: "対戦表を準備中")
        currentButton.configuration?.subtitle = busy ? String(localized: "作成中…") : String(localized: "現在の試合を表示")
        let isLast = total > 0 && current + 1 == total
        nextButton.configuration?.title = isLast ? String(localized: "最後の試合") : String(localized: "次の試合")
        progressLabel.text = busy ? String(localized: "\(selectedCount)人の対戦表を作成中…") : String(localized: "\(viewModel.playerNumber.value)人・1コート・全\(total)試合")
        if busy { spinner.startAnimating() } else { spinner.stopAnimating() }
        tableView.isUserInteractionEnabled = !busy
    }

    @objc private func createTable() {
        guard !viewModel.numberTables.value.isEmpty else {
            viewModel.generate(playerCount: selectedCount)
            return
        }
        let alert = UIAlertController(title: String(localized: "対戦表を作り直しますか？"), message: String(localized: "\(selectedCount)人で新しく作成し、第1試合から始めます。現在の対戦表は置き換わります。"), preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: String(localized: "キャンセル"), style: .cancel))
        alert.addAction(UIAlertAction(title: String(localized: "作り直す"), style: .default) { [weak self] _ in
            guard let self else { return }
            self.viewModel.generate(playerCount: self.selectedCount)
        })
        present(alert, animated: true)
    }

    @objc private func previousMatch() { viewModel.move(to: viewModel.onMatchNumber.value - 1) }
    @objc private func nextMatch() { viewModel.move(to: viewModel.onMatchNumber.value + 1) }
    @objc private func scrollToCurrent() {
        guard !viewModel.numberTables.value.isEmpty else { return }
        tableView.scrollToRow(at: IndexPath(row: viewModel.onMatchNumber.value, section: 0), at: .top, animated: false)
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { viewModel.numberTables.value.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "match", for: indexPath)
        let match = viewModel.numberTables.value[indexPath.row]
        let current = viewModel.onMatchNumber.value
        let state = indexPath.row == current ? String(localized: "現在の試合") : (indexPath.row < current ? String(localized: "通過済み") : String(localized: "予定"))
        let waiting = (1...viewModel.playerNumber.value).filter { !match.contains(number: $0) }
        let teams = String(localized: "\(match.pair1.player1)・\(match.pair1.player2)   vs   \(match.pair2.player1)・\(match.pair2.player2)")
        if let card = cell as? NumberedMatchCell {
            card.heading.text = String(localized: "第\(indexPath.row + 1)試合  ·  \(state)")
            card.heading.textColor = indexPath.row == current ? view.tintColor : .secondaryLabel
            card.teams.text = teams
            card.waiting.text = String(localized: "休み  \(waiting.isEmpty ? String(localized: "なし") : waiting.map(String.init).joined(separator: String(localized: "・")))")
        }
        var background = UIBackgroundConfiguration.listGroupedCell()
        background.backgroundColor = indexPath.row == current ? view.tintColor.withAlphaComponent(0.10) : .secondarySystemGroupedBackground
        cell.backgroundConfiguration = background
        cell.accessoryType = indexPath.row == current ? .checkmark : .disclosureIndicator
        cell.isAccessibilityElement = true
        cell.accessibilityLabel = String(localized: "第\(indexPath.row + 1)試合、\(state)、\(match.pair1.player1)番と\(match.pair1.player2)番 対 \(match.pair2.player1)番と\(match.pair2.player2)番、休み \(waiting.map(String.init).joined(separator: String(localized: "、")))")
        cell.accessibilityTraits = .button
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard indexPath.row != viewModel.onMatchNumber.value else { return }
        let alert = UIAlertController(title: String(localized: "第\(indexPath.row + 1)試合に移動しますか？"), message: nil, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: String(localized: "キャンセル"), style: .cancel))
        alert.addAction(UIAlertAction(title: String(localized: "移動"), style: .default) { [weak self] _ in self?.viewModel.move(to: indexPath.row) })
        present(alert, animated: true)
    }
}

private final class NumberedMatchCell: UITableViewCell {
    let heading = UILabel()
    let teams = UILabel()
    let waiting = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        heading.font = .preferredFont(forTextStyle: .subheadline)
        teams.font = .preferredFont(forTextStyle: .title2)
        teams.textColor = .label
        waiting.font = .preferredFont(forTextStyle: .subheadline)
        waiting.textColor = .secondaryLabel
        for label in [heading, teams, waiting] {
            label.numberOfLines = 0
            label.adjustsFontForContentSizeCategory = true
        }
        let stack = UIStackView(arrangedSubviews: [heading, teams, waiting])
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 18),
            stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -18)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}
