import UIKit

extension UIViewController {
    func presentPlayerNameEditor(player: Player, onSaved: @escaping () -> Void) {
        let alert = UIAlertController(title: String(localized: "名前を変更"), message: String(localized: "このセッション内の名前を変更します。元の名簿は変更しません。"), preferredStyle: .alert)
        alert.addTextField { field in
            field.text = player.name
            field.placeholder = String(localized: "プレイヤーの名前")
            field.accessibilityLabel = String(localized: "プレイヤーの名前")
            field.clearButtonMode = .whileEditing
            field.autocapitalizationType = .none
            field.returnKeyType = .done
            field.enablesReturnKeyAutomatically = true
        }
        alert.addAction(UIAlertAction(title: String(localized: "キャンセル"), style: .cancel))
        alert.addAction(UIAlertAction(title: String(localized: "保存"), style: .default) { [weak self, weak alert] _ in
            guard let self else { return }
            let name = alert?.textFields?.first?.text ?? ""
            guard CoreDataManager.shared.renamePlayer(player, to: name) else {
                let error = UIAlertController(title: String(localized: "名前を保存できません"), message: String(localized: "空白だけの名前は使えません。入力内容と選手の状態をご確認ください。"), preferredStyle: .alert)
                error.addAction(UIAlertAction(title: String(localized: "閉じる"), style: .cancel))
                error.addAction(UIAlertAction(title: String(localized: "入力し直す"), style: .default) { [weak self] _ in
                    self?.presentPlayerNameEditor(player: player, onSaved: onSaved)
                })
                self.present(error, animated: true)
                return
            }
            NotificationCenter.default.post(name: .updateDataNotificationByEditData, object: nil)
            onSaved()
        })
        present(alert, animated: true) {
            // 仮の名前をすぐ置き換えられるよう、初期値を全選択する。
            alert.textFields?.first?.selectAll(nil)
        }
    }
    func presentCourtNameEditor(court: Court, onSaved: @escaping () -> Void) {
        let alert = UIAlertController(title: String(localized: "コート名を変更"), message: String(localized: "このセッションのコート名を変更します。進行中の試合はそのままです。"), preferredStyle: .alert)
        alert.addTextField { field in
            field.text = court.name
            field.placeholder = String(localized: "コートの名前")
            field.accessibilityLabel = String(localized: "コートの名前")
            field.clearButtonMode = .whileEditing
            field.autocapitalizationType = .none
            field.returnKeyType = .done
            field.enablesReturnKeyAutomatically = true
        }
        alert.addAction(UIAlertAction(title: String(localized: "キャンセル"), style: .cancel))
        alert.addAction(UIAlertAction(title: String(localized: "保存"), style: .default) { [weak self, weak alert] _ in
            guard let self else { return }
            let name = alert?.textFields?.first?.text ?? ""
            guard CoreDataManager.shared.renameCourt(court, to: name) else {
                let error = UIAlertController(title: String(localized: "名前を保存できません"), message: String(localized: "空白だけの名前は使えません。入力内容とコートの状態をご確認ください。"), preferredStyle: .alert)
                error.addAction(UIAlertAction(title: String(localized: "閉じる"), style: .cancel))
                error.addAction(UIAlertAction(title: String(localized: "入力し直す"), style: .default) { [weak self] _ in
                    self?.presentCourtNameEditor(court: court, onSaved: onSaved)
                })
                self.present(error, animated: true)
                return
            }
            NotificationCenter.default.post(name: .updateDataNotificationByEditData, object: nil)
            onSaved()
        })
        present(alert, animated: true) {
            // 仮の名前をすぐ置き換えられるよう、初期値を全選択する。
            alert.textFields?.first?.selectAll(nil)
        }
    }
}
