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
    private let storage: NumberedTableStorage
    private let generator: (Int) -> [Match]?

    init(storage: NumberedTableStorage = NumberedTableStorage(),
         generator: @escaping (Int) -> [Match]? = { RandomNumberTableManager.shared.generateTable(playerNumber: $0) }) {
        self.storage = storage
        self.generator = generator
        super.init()
        if let saved = storage.load() {
            playerNumber.accept(saved.playerCount)
            numberTables.accept(saved.matches)
            onMatchNumber.accept(saved.currentIndex)
        }
    }

    private let scheduler = SerialDispatchQueueScheduler(qos: .userInitiated)

    func generate(playerCount: Int) {
        guard !isGenerating.value, (4...16).contains(playerCount) else { return }
        isGenerating.accept(true)
        // 総当たりの評価は人数に応じて重くなるため、UIスレッドから分離する。
        let generator = self.generator
        Observable.deferred {
            Observable.just(generator(playerCount))
        }
        .subscribe(on: scheduler)
        .observe(on: MainScheduler.instance)
        .subscribe(onNext: { [weak self] matches in
            guard let self else { return }
            if let matches, self.storage.save(playerCount: playerCount, matches: matches, currentIndex: 0) {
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
        guard storage.save(playerCount: playerNumber.value, matches: numberTables.value, currentIndex: index) else {
            errorAlert.onNext(())
            return
        }
        onMatchNumber.accept(index)
        reloadView.onNext(())
    }
}
