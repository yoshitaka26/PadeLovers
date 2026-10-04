import Foundation
import RxSwift
import RxCocoa

final class RandomNumberTableViewModel: BaseViewModel {
    let playerNumber = BehaviorRelay<Int>(value: 6)
    let numberTables = BehaviorRelay<[Match]>(value: [])
    let onMatchNumber = BehaviorRelay<Int>(value: 0)
    let isGenerating = BehaviorRelay<Bool>(value: false)
    let reloadView = PublishSubject<Void>()
    let errorAlert = PublishSubject<Void>()
    private let scheduler = SerialDispatchQueueScheduler(qos: .userInitiated)

    func generate(playerCount: Int) {
        guard !isGenerating.value, (4...16).contains(playerCount) else { return }
        isGenerating.accept(true)
        // 総当たりの評価は人数に応じて重くなるため、UIスレッドから分離する。
        Observable.deferred {
            Observable.just(RandomNumberTableManager.shared.generateTable(playerNumber: playerCount))
        }
        .subscribe(on: scheduler)
        .observe(on: MainScheduler.instance)
        .subscribe(onNext: { [weak self] matches in
            guard let self else { return }
            if let matches, !matches.isEmpty {
                self.playerNumber.accept(playerCount)
                self.numberTables.accept(matches)
                self.onMatchNumber.accept(0)
            } else {
                self.errorAlert.onNext(())
            }
            self.isGenerating.accept(false)
            self.reloadView.onNext(())
        }).disposed(by: disposeBag)
    }

    func move(to index: Int) {
        guard !isGenerating.value, numberTables.value.indices.contains(index) else { return }
        onMatchNumber.accept(index)
        reloadView.onNext(())
    }
}
