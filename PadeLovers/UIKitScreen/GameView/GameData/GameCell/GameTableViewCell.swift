import UIKit

final class GameTableViewCell: UITableViewCell {
    let playerChangeButton = UIButton(type: .system)
    let gameFinishButton = UIButton(type: .system)
    private let courtButton = UIButton(type: .system)
    private var courtName = ""
    var onRenameCourt: (() -> Void)?
    private let timeLabel = UILabel()
    private let header = UIStackView()
    private let timeBadge = UIStackView()
    private var createdAt: Date?
    private var hasGame = false
    private let fixedPairLabel = UILabel()
    var onSelectPlayer: ((Int16) -> Void)?
    private let emptyLabel = UILabel()
    private let teams = UIStackView()
    private let actions = UIStackView()
    private var playerRows: [UIStackView] = []

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        configureLayout()
    }

    required init?(coder: NSCoder) { super.init(coder: coder) }

    private func configureLayout() {
        selectionStyle = .none
        backgroundColor = .systemGroupedBackground
        let card = UIView()
        card.backgroundColor = .secondarySystemGroupedBackground
        card.layer.cornerRadius = 16
        card.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(card)
        actions.distribution = .fillEqually
        actions.spacing = 8
        actions.addArrangedSubview(playerChangeButton)
        actions.addArrangedSubview(gameFinishButton)
        let clock = UIImageView(image: UIImage(systemName: "clock"))
        clock.tintColor = .secondaryLabel
        clock.setContentHuggingPriority(.required, for: .horizontal)
        clock.isAccessibilityElement = false
        timeBadge.addArrangedSubview(clock)
        timeBadge.addArrangedSubview(timeLabel)
        timeBadge.spacing = 4
        timeBadge.alignment = .center
        timeBadge.isLayoutMarginsRelativeArrangement = true
        timeBadge.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 6, leading: 8, bottom: 6, trailing: 8)
        timeBadge.backgroundColor = .tertiarySystemFill
        timeBadge.layer.cornerRadius = 8
        timeBadge.setContentHuggingPriority(.required, for: .horizontal)
        header.addArrangedSubview(courtButton)
        header.addArrangedSubview(timeBadge)
        header.spacing = 8
        header.alignment = .center
        let content = UIStackView(arrangedSubviews: [header, teams, fixedPairLabel, emptyLabel, actions])
        content.axis = .vertical
        content.spacing = 12
        content.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(content)
        teams.axis = .vertical
        teams.spacing = 12
        for label in [timeLabel, fixedPairLabel, emptyLabel] {
            label.numberOfLines = 0
            label.font = .preferredFont(forTextStyle: .body)
            label.adjustsFontForContentSizeCategory = true
            label.textColor = .label
        }
        courtButton.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        courtButton.titleLabel?.adjustsFontForContentSizeCategory = true
        courtButton.titleLabel?.numberOfLines = 0
        courtButton.setTitleColor(.label, for: .normal)
        courtButton.contentHorizontalAlignment = .leading
        courtButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        courtButton.accessibilityHint = String(localized: "タップしてコート名を変更")
        courtButton.addAction(UIAction { [weak self] _ in self?.onRenameCourt?() }, for: .touchUpInside)
        timeLabel.setContentHuggingPriority(.required, for: .horizontal)
        courtButton.setContentHuggingPriority(.defaultLow, for: .horizontal)
        timeLabel.font = .preferredFont(forTextStyle: .subheadline)
        timeLabel.textColor = .secondaryLabel
        emptyLabel.textColor = .secondaryLabel
        fixedPairLabel.font = .preferredFont(forTextStyle: .caption1)
        fixedPairLabel.textColor = .secondaryLabel
        playerChangeButton.configuration = .tinted()
        playerChangeButton.configuration?.title = String(localized: "交代・組み直し")
        playerChangeButton.configuration?.image = UIImage(systemName: "arrow.left.arrow.right")
        playerChangeButton.configuration?.imagePadding = 8
        gameFinishButton.configuration = .filled()
        for button in [playerChangeButton, gameFinishButton] {
            button.configuration?.cornerStyle = .medium
            button.titleLabel?.adjustsFontForContentSizeCategory = true
            button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        }
        updateLayoutAxes()
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (cell: GameTableViewCell, _: UITraitCollection) in
            cell.updateLayoutAxes()
        }
        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            card.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8),
            card.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            card.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            content.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            content.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16),
            content.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            content.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16)
        ])
    }

    private func updateLayoutAxes() {
        let axis: NSLayoutConstraint.Axis = traitCollection.preferredContentSizeCategory.isAccessibilityCategory ? .vertical : .horizontal
        header.axis = axis
        header.alignment = axis == .vertical ? .leading : .center
        actions.axis = axis
        playerRows.forEach { $0.axis = axis }
    }

    private func showFixedPairs(game: Game) {
        guard let id = game.padelID?.uuidString else { return }
        let storage = CoreDataManager.shared
        guard let pairs = storage.loadFixedPairs(uuidString: id),
              let paused = storage.loadPausedFixedPairs(uuidString: id) else {
            fixedPairLabel.text = String(localized: "固定ペアの状態を読み込めません")
            fixedPairLabel.isHidden = false
            return
        }
        let teams = [Set([game.driveA, game.backA]), Set([game.driveB, game.backB])]
        let participants = teams[0].union(teams[1])
        let players = storage.loadAllPlayers(uuidString: id)
        let lines = pairs.filter { !participants.isDisjoint(with: $0) }.map { pair in
            let names = pair.map { id in players.first { $0.playerID == id }?.name ?? String(localized: "選手") }.joined(separator: String(localized: " ＋ "))
            if paused.contains(CoreDataManager.fixedPairKey(pair)) {
                return String(localized: "\(names)：固定を一時停止中（次の組み合わせから）")
            }
            let together = teams.contains(Set(pair))
            return together ? String(localized: "固定ペア：\(names)") : String(localized: "固定ペア：\(names)・この試合では別々")
        }
        fixedPairLabel.text = lines.joined(separator: "\n")
        fixedPairLabel.isHidden = lines.isEmpty
    }

    func setGameCell(court: Court) {
        courtName = court.name ?? String(localized: "コート")
        courtButton.setTitle(courtName, for: .normal)
        tag = Int(court.courtID)
        playerChangeButton.tag = tag
        gameFinishButton.tag = tag
        let game = court.onGame
        hasGame = game != nil
        createdAt = game?.startAt
        updateElapsedTime()
        teams.isHidden = game == nil
        fixedPairLabel.isHidden = true
        emptyLabel.isHidden = game != nil
        playerChangeButton.isHidden = game == nil
        emptyLabel.text = String(localized: "次の試合を待っています。参加者と固定ペアの条件を満たすと組み合わせを作れます。")
        gameFinishButton.configuration?.title = game == nil ? String(localized: "組み合わせを作る") : String(localized: "試合終了")
        gameFinishButton.accessibilityLabel = String(localized: "\(courtName)：\(game == nil ? String(localized: "組み合わせを作る") : String(localized: "試合終了"))")
        playerChangeButton.accessibilityLabel = String(localized: "\(courtName)：交代・組み直し")
        guard let game else {
            return
        }
        teams.arrangedSubviews.forEach { $0.removeFromSuperview() }
        playerRows.removeAll()
        let players = game.fetchAllPlayers()
        showFixedPairs(game: game)
        for (title, positions) in [(String(localized: "チームA"), [PositionType.driveA, .backA]), (String(localized: "チームB"), [.driveB, .backB])] {
            let label = UILabel()
            label.text = title
            label.font = .preferredFont(forTextStyle: .subheadline)
            label.adjustsFontForContentSizeCategory = true
            label.textColor = .secondaryLabel
            teams.addArrangedSubview(label)
            let row = UIStackView()
            row.axis = traitCollection.preferredContentSizeCategory.isAccessibilityCategory ? .vertical : .horizontal
            playerRows.append(row)
            row.distribution = .fillEqually
            row.spacing = 8
            for position in positions {
                guard let player = players[position] else { continue }
                let button = UIButton(type: .system)
                button.configuration = .plain()
                button.configuration?.title = player.name ?? String(localized: "選手")
                button.configuration?.baseForegroundColor = .label
                button.configuration?.cornerStyle = .fixed
                button.configuration?.background.cornerRadius = 10
                button.configuration?.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12)
                // 常時アイコンや説明文を増やさず、輪郭と押下状態で操作できることを伝える。
                button.configurationUpdateHandler = { button in
                    button.configuration?.background.backgroundColor = button.isHighlighted ? .tertiarySystemFill : .secondarySystemBackground
                    button.configuration?.background.strokeColor = button.isHighlighted ? .secondaryLabel : .separator.withAlphaComponent(0.5)
                    button.configuration?.background.strokeWidth = 1
                }
                button.configuration?.titleLineBreakMode = .byWordWrapping
                button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
                button.accessibilityLabel = String(localized: "\(title)、\(player.name ?? String(localized: "選手"))の操作：名前変更・交代・入れ替え")
                button.addAction(UIAction { [weak self] _ in self?.onSelectPlayer?(player.playerID) }, for: .touchUpInside)
                row.addArrangedSubview(button)
            }
            teams.addArrangedSubview(row)
        }
    }

    func updateElapsedTime(now: Date = Date()) {
        let text = hasGame ? Self.elapsedText(since: createdAt, now: now) : String(localized: "待機中")
        if timeLabel.text != text {
            timeLabel.text = text
            timeLabel.accessibilityLabel = hasGame ? String(localized: "組み合わせ作成から：\(text)") : text
        }
    }

    static func elapsedText(since date: Date?, now: Date) -> String {
        guard let date else { return String(localized: "作成時刻不明") }
        let minutes = Int(max(0, now.timeIntervalSince(date)) / 60)
        if minutes == 0 { return String(localized: "組み合わせ直後") }
        if minutes < 60 { return String(localized: "\(minutes)分経過") }
        let hours = minutes / 60
        let remainder = minutes % 60
        return remainder == 0 ? String(localized: "\(hours)時間経過") : String(localized: "\(hours)時間\(remainder)分経過")
    }
}
