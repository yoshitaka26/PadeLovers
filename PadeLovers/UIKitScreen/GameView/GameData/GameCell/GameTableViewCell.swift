import UIKit

final class GameTableViewCell: UITableViewCell {
    let playerChangeButton = UIButton(type: .system)
    let gameFinishButton = UIButton(type: .system)
    private let courtLabel = UILabel()
    private let timeLabel = UILabel()
    private let teamALabel = UILabel()
    private let teamBLabel = UILabel()
    private let emptyLabel = UILabel()
    private let teams = UIStackView()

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
        let content = UIStackView(arrangedSubviews: [courtLabel, timeLabel, teams, emptyLabel, playerChangeButton, gameFinishButton])
        content.axis = .vertical
        content.spacing = 12
        content.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(content)
        teams.axis = .vertical
        teams.spacing = 12
        teams.addArrangedSubview(teamALabel)
        teams.addArrangedSubview(teamBLabel)
        for label in [courtLabel, timeLabel, teamALabel, teamBLabel, emptyLabel] {
            label.numberOfLines = 0
            label.font = .preferredFont(forTextStyle: .body)
            label.adjustsFontForContentSizeCategory = true
            label.textColor = .label
        }
        courtLabel.font = .preferredFont(forTextStyle: .headline)
        courtLabel.accessibilityTraits = .header
        timeLabel.font = .preferredFont(forTextStyle: .subheadline)
        timeLabel.textColor = .secondaryLabel
        emptyLabel.textColor = .secondaryLabel
        playerChangeButton.configuration = .tinted()
        playerChangeButton.configuration?.title = "交代・組み直し"
        playerChangeButton.configuration?.image = UIImage(systemName: "arrow.left.arrow.right")
        playerChangeButton.configuration?.imagePadding = 8
        gameFinishButton.configuration = .filled()
        for button in [playerChangeButton, gameFinishButton] {
            button.configuration?.cornerStyle = .medium
            button.titleLabel?.adjustsFontForContentSizeCategory = true
            button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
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

    func setGameCell(court: Court) {
        courtLabel.text = court.name ?? "コート"
        tag = Int(court.courtID)
        playerChangeButton.tag = tag
        gameFinishButton.tag = tag
        let game = court.onGame
        teams.isHidden = game == nil
        emptyLabel.isHidden = game != nil
        playerChangeButton.isHidden = game == nil
        emptyLabel.text = "次の試合を待っています。参加者と固定ペアの条件を満たすと組み合わせを作れます。"
        gameFinishButton.configuration?.title = game == nil ? "組み合わせを作る" : "試合終了"
        gameFinishButton.accessibilityLabel = "\(courtLabel.text ?? "")：\(game == nil ? "組み合わせを作る" : "試合終了")"
        playerChangeButton.accessibilityLabel = "\(courtLabel.text ?? "")：交代・組み直し"
        guard let game else {
            timeLabel.text = "待機中"
            teamALabel.text = nil
            teamBLabel.text = nil
            return
        }
        let players = game.fetchAllPlayers()
        teamALabel.text = "チームA\n\(players[.driveA]?.name ?? "未設定") ・ \(players[.backA]?.name ?? "未設定")"
        teamBLabel.text = "チームB\n\(players[.driveB]?.name ?? "未設定") ・ \(players[.backB]?.name ?? "未設定")"
        if let date = game.startAt {
            timeLabel.text = "試合中・\(date.formatted(date: .omitted, time: .shortened))開始"
        } else {
            timeLabel.text = "試合中"
        }
    }
}
