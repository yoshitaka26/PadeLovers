//
//  CrashReportingManager.swift
//  PadeLovers
//
//  個人情報（選手名・名簿名・コート名）を含めず、処理段階と件数だけを Crashlytics に残す。
//  設計: DevDocs/Crashlytics共通設計.md
//

import Foundation
#if canImport(FirebaseCrashlytics)
import FirebaseCore
import FirebaseCrashlytics
#endif

final class CrashReportingManager {
    static let shared = CrashReportingManager()
    private init() {}

    /// FirebaseApp.configure() の直後に1回呼ぶ。収集の有効・無効と共通の custom key を設定する。
    func configure() {
        #if canImport(FirebaseCrashlytics)
        guard isFirebaseConfigured else { return }
        // 自動テストの操作を本番のクラッシュ集計へ混ぜない（Analytics と同じ判定）。
        Crashlytics.crashlytics().setCrashlyticsCollectionEnabled(NSClassFromString("XCTestCase") == nil)
        #endif
        #if DEBUG
        setValue("debug", forKey: "build_configuration")
        #else
        setValue("release", forKey: "build_configuration")
        #endif
    }

    /// 後続の致命的・非致命的レポートへ診断用の値を付与する。
    func setValue(_ value: Any, forKey key: String) {
        #if canImport(FirebaseCrashlytics)
        guard isFirebaseConfigured else { return }
        Crashlytics.crashlytics().setCustomValue(value, forKey: key)
        #endif
    }

    /// クラッシュ直前の処理段階を追えるよう、個人情報を含まない短いログだけを残す。
    func log(_ message: String) {
        #if canImport(FirebaseCrashlytics)
        guard isFirebaseConfigured else { return }
        Crashlytics.crashlytics().log(message)
        #endif
    }

    /// 捕捉できたエラーを非致命的イベントとして記録する。
    /// metadata には件数や処理段階だけを渡し、選手名・名簿名は含めない。
    func record(error: Error, operation: String, metadata: [String: Any] = [:]) {
        #if canImport(FirebaseCrashlytics)
        guard isFirebaseConfigured else { return }
        let crashlytics = Crashlytics.crashlytics()
        crashlytics.setCustomValue(operation, forKey: "non_fatal_operation")
        metadata.forEach { crashlytics.setCustomValue($1, forKey: $0) }
        crashlytics.log("Non-fatal error: \(operation)")
        crashlytics.record(error: error)
        #endif
    }

    #if canImport(FirebaseCrashlytics)
    /// Debug ビルドでは FirebaseApp.configure() を呼ばないため、未設定のまま SDK に触れないようにする。
    private var isFirebaseConfigured: Bool { FirebaseApp.app() != nil }
    #endif
}
