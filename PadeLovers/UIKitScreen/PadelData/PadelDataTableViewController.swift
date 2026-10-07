//
//  PadelDataTableViewController.swift
//  PadeLovers
//
//  Created by Yoshitaka on 2021/07/03.
//  Copyright © 2021 Yoshitaka. All rights reserved.
//

import UIKit
import RxSwift
import RxCocoa

final class PadelDataTableViewController: BaseTableViewController {
    private let coreDataManager = CoreDataManager.shared
    private var padelData: [Padel] = []
    var onOpen: ((UUID) -> Void)?

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // タブを再表示したときも、新しい試合と削除済みの試合を反映する。
        padelData = coreDataManager.loadAllPadelNew()
        tableView.reloadData()
    }
    
    override func bind() {
        rxViewDidLoad.subscribe(onNext: { [weak self] in
            guard let self = self else { return }
            self.navigationController?.navigationBar.isHidden = false
            self.navigationController?.navigationBar.tintColor = .darkGray
            self.navigationItem.leftBarButtonItem = self.createBarButtonItem(image: UIImage.named("chevron.backward.circle"), select: #selector(self.back))
            self.navigationItem.rightBarButtonItem = self.editButtonItem
            self.tableView.tableFooterView = UIView()
            self.tableView.allowsSelection = true
        }).disposed(by: disposeBag)
    }

    func editTableView(isEdit: Bool) {
        tableView.isEditing = isEdit
    }

    @objc
    func back() {
        self.navigationController?.popViewController(animated: true)
    }
    override func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        guard let padelID = padelData[indexPath.row].padelID else { return }
        guard coreDataManager.deletePadel(uuidString: padelID.uuidString) else {
            infoAlertViewWithTitle(title: String(localized: "試合データの削除に失敗しました"))
            return
        }
        padelData.remove(at: indexPath.row)
        tableView.deleteRows(at: [indexPath], with: .automatic)
        infoAlertViewWithTitle(title: String(localized: "試合データを削除しました"))
    }
    
    override func numberOfSections(in tableView: UITableView) -> Int {
        return 1
    }
    
    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        return String(localized: "試合データの管理")
    }
    
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return padelData.count
    }
    
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "PadelDataCell", for: indexPath)
        let firstLabel = cell.contentView.viewWithTag(1) as! UILabel
        let secondLabel = cell.contentView.viewWithTag(2) as! UILabel
        let dateFormatter = DateFormatter()
        dateFormatter.calendar = Calendar(identifier: .gregorian)
        dateFormatter.dateStyle = .short
        dateFormatter.timeStyle = .short
        guard let date = padelData[indexPath.row].date else { return cell }
        let dateString = dateFormatter.string(from: date)
        firstLabel.text = dateString
        secondLabel.text = String(localized: "試合数\(padelData[indexPath.row].gameCounts)")
        cell.accessoryType = .disclosureIndicator
        cell.accessibilityHint = String(localized: "保存した試合を開きます")
        return cell
    }
    
    override func tableView(_ tableView: UITableView, leadingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard indexPath.section != 0 else { return nil }
        tableView.cellForRow(at: indexPath)?.isEditing = true
        return nil
    }
    
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard !tableView.isEditing, let id = padelData[indexPath.row].padelID else { return }
        onOpen?(id)
    }
    override func tableView(_ tableView: UITableView, editingStyleForRowAt indexPath: IndexPath) -> UITableViewCell.EditingStyle {
        if tableView.isEditing {
            return .delete
        }
        return .none
    }
}
