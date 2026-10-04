import UIKit
import PDFKit

final class FinalResultsViewController: UITableViewController {
    private let report: FinalResultsReport
    private var leaders: [FinalResultsReport.Row] { report.rows.filter { ($0.rank ?? Int.max) <= 3 } }
    init(report: FinalResultsReport) {
        self.report = report
        super.init(style: .insetGrouped)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "最終結果"
        navigationItem.leftBarButtonItem = UIBarButtonItem(systemItem: .close, primaryAction: UIAction { [weak self] _ in self?.dismiss(animated: true) })
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "PDF", style: .plain, target: self, action: #selector(openPDF))
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 100
    }
    override func numberOfSections(in tableView: UITableView) -> Int { 3 }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        section == 0 ? 1 : (section == 1 ? max(1, leaders.count) : report.rows.count)
    }
    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        section == 1 ? "表彰台" : (section == 2 ? "全員の成績" : nil)
    }
    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        section == 0 ? report.note + "\n開いた時点の記録を集計しています。" : (section == 2 ? report.rules : nil)
    }
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        cell.selectionStyle = .none
        var config = cell.defaultContentConfiguration()
        config.textProperties.numberOfLines = 0
        config.secondaryTextProperties.numberOfLines = 0
        config.directionalLayoutMargins.top = 20
        config.directionalLayoutMargins.bottom = 20
        if indexPath.section == 0 {
            config.text = "今日のプレーに、拍手！"
            config.textProperties.font = .preferredFont(forTextStyle: .title2)
            config.image = UIImage(systemName: "hands.clap.fill")
            config.secondaryText = "\(report.completed)試合の記録を振り返りましょう"
        } else if indexPath.section == 1 && leaders.isEmpty {
            config.text = "順位はまだありません"
            config.secondaryText = "試合結果を記録すると、ここに上位選手が並びます。"
        } else {
            let row = indexPath.section == 1 ? leaders[indexPath.row] : report.rows[indexPath.row]
            config.text = "\(row.rank.map { "\($0)位" } ?? "順位なし")  \(row.name)"
            config.secondaryText = "\(row.wins)勝  \(row.losses)敗  \(row.draws)分  ·  \(row.matches)試合\nプレイ時間 \(row.time)"
            if indexPath.section == 1 {
                config.textProperties.font = .preferredFont(forTextStyle: .title2)
                config.image = UIImage(systemName: row.rank == 1 ? "trophy.fill" : "medal.fill")
                let color: UIColor = row.rank == 1 ? .systemOrange : (row.rank == 2 ? .systemGray : .systemBrown)
                config.imageProperties.tintColor = color
                var background = UIBackgroundConfiguration.listGroupedCell()
                background.backgroundColor = color.withAlphaComponent(0.12)
                cell.backgroundConfiguration = background
            }
        }
        cell.contentConfiguration = config
        return cell
    }
    @objc private func openPDF() {
        let data = report.pdfData()
        let preview = UIViewController()
        preview.title = "結果PDF"
        let pdfView = PDFView()
        pdfView.autoScales = true
        pdfView.document = PDFDocument(data: data)
        preview.view = pdfView
        preview.navigationItem.rightBarButtonItem = UIBarButtonItem(title: "保存・共有", primaryAction: UIAction { [weak preview] _ in
            guard let preview else { return }
            do {
                let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                let url = directory.appendingPathComponent("PadeLovers-試合結果.pdf")
                try data.write(to: url, options: .atomic)
                let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
                activity.popoverPresentationController?.barButtonItem = preview.navigationItem.rightBarButtonItem
                activity.completionWithItemsHandler = { _, _, _, _ in try? FileManager.default.removeItem(at: directory) }
                preview.present(activity, animated: true)
            } catch {
                let alert = UIAlertController(title: "PDFを保存できません", message: "空き容量を確認して、もう一度お試しください。", preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "閉じる", style: .cancel))
                preview.present(alert, animated: true)
            }
        })
        navigationController?.pushViewController(preview, animated: true)
    }
}
