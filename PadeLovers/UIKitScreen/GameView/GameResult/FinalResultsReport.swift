import UIKit

struct FinalResultsReport {
    struct Row {
        let name: String
        let rank: Int?
        let wins: Int
        let losses: Int
        let draws: Int
        let matches: Int
        let time: String
    }
    let createdAt: Date
    let completed: Int
    let missing: Int
    let ongoing: Int
    let rows: [Row]
    var note: String { String(localized: "終了 \(completed)試合 · 結果未入力 \(missing)試合 · 進行中 \(ongoing)試合") }
    let rules = String(localized: "勝利数順・同数は同順位。未入力の結果と進行中の試合は順位に含めません。時間は終了試合の記録分です。")

    init(players: [Player], games: [Game], ongoing: Int, storage: CoreDataManager, createdAt: Date = Date()) {
        self.createdAt = createdAt
        completed = games.count
        missing = MatchResultSummary.unrecordedGames(games, storage: storage).count
        self.ongoing = ongoing
        rows = MatchResultSummary.standings(players: players, games: games, storage: storage).map { standing in
            let matches = games.filter { [$0.driveA, $0.backA, $0.driveB, $0.backB].contains(standing.player.playerID) }
            return Row(name: standing.player.name ?? String(localized: "選手"), rank: standing.rank, wins: standing.wins, losses: standing.losses, draws: standing.draws, matches: matches.count, time: MatchResultSummary.playTimeSummary(matches, storage: storage).replacingOccurrences(of: String(localized: "合計プレイ時間："), with: ""))
        }
    }

    // PDFは固定の用紙色・文字色にし、ダークモードでも印刷可能にする。
    func pdfData() -> Data {
        let bounds = CGRect(x: 0, y: 0, width: 595, height: 842)
        return UIGraphicsPDFRenderer(bounds: bounds).pdfData { context in
            let body = UIFont.systemFont(ofSize: 11)
            let ink = UIColor(white: 0.12, alpha: 1)
            func draw(_ text: String, _ rect: CGRect, font: UIFont = .systemFont(ofSize: 11), color: UIColor = UIColor(white: 0.12, alpha: 1)) {
                (text as NSString).draw(in: rect, withAttributes: [.font: font, .foregroundColor: color])
            }
            var page = 0
            var y: CGFloat = 0
            func beginPage() {
                context.beginPage()
                page += 1
                UIColor.white.setFill()
                context.cgContext.fill(bounds)
                draw(String(localized: "PadeLovers  最終結果"), CGRect(x: 36, y: 30, width: 523, height: 34), font: .boldSystemFont(ofSize: 24))
                draw(createdAt.formatted(date: .numeric, time: .shortened), CGRect(x: 36, y: 70, width: 523, height: 20))
                draw(note, CGRect(x: 36, y: 96, width: 523, height: 32))
                draw(rules, CGRect(x: 36, y: 130, width: 523, height: 44), font: .systemFont(ofSize: 10))
                draw(String(localized: "順位 / 選手"), CGRect(x: 44, y: 184, width: 205, height: 20), font: .boldSystemFont(ofSize: 11))
                draw(String(localized: "勝 - 敗 - 引分"), CGRect(x: 262, y: 184, width: 96, height: 20), font: .boldSystemFont(ofSize: 11))
                draw(String(localized: "試合"), CGRect(x: 366, y: 184, width: 40, height: 20), font: .boldSystemFont(ofSize: 11))
                draw(String(localized: "プレイ時間"), CGRect(x: 419, y: 184, width: 132, height: 20), font: .boldSystemFont(ofSize: 11))
                draw("\(page)", CGRect(x: 280, y: 807, width: 50, height: 20))
                y = 211
            }
            beginPage()
            if rows.isEmpty { draw(String(localized: "記録された選手はまだいません"), CGRect(x: 44, y: y, width: 500, height: 30)) }
            for row in rows {
                let name = "\(row.rank.map { String(localized: "\($0)位") } ?? "—")  \(row.name)"
                let nameHeight = (name as NSString).boundingRect(with: CGSize(width: 205, height: CGFloat.greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: body], context: nil).height
                let timeHeight = (row.time as NSString).boundingRect(with: CGSize(width: 132, height: CGFloat.greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: body], context: nil).height
                let height = max(48, ceil(max(nameHeight, timeHeight)) + 20)
                if y + height > 780 { beginPage() }
                let isWinner = row.rank == 1
                (isWinner ? UIColor(red: 1, green: 0.94, blue: 0.76, alpha: 1) : UIColor(white: 0.96, alpha: 1)).setFill()
                context.cgContext.fill(CGRect(x: 36, y: y, width: 523, height: height - 4))
                draw(name, CGRect(x: 44, y: y + 8, width: 205, height: height - 16), color: ink)
                draw("\(row.wins) - \(row.losses) - \(row.draws)", CGRect(x: 262, y: y + 8, width: 96, height: height - 16))
                draw("\(row.matches)", CGRect(x: 366, y: y + 8, width: 40, height: height - 16))
                draw(row.time, CGRect(x: 419, y: y + 8, width: 132, height: height - 16))
                y += height
            }
        }
    }
}
