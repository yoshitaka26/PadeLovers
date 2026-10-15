//
//  AppDelegate.swift
//  PadeLovers
//
//  Created by Yoshitaka on 2020/10/27.
//  Copyright © 2020 Yoshitaka. All rights reserved.
//

import UIKit
import CoreData
import FirebaseCore
import FirebaseAnalytics

class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // Override point for customization after application launch.
        // 撮影モードのときだけ、画面を作る前に固定データへ差し替える
        ScreenshotConfiguration.prepareDeterministicState()
        UINavigationBar.appearance().titleTextAttributes = [
            NSAttributedString.Key.foregroundColor: UIColor.label
        ]

        #if !DEBUG
        FirebaseApp.configure()
        // 自動テストの操作を本番の利用実績へ混ぜない。
        Analytics.setAnalyticsCollectionEnabled(NSClassFromString("XCTestCase") == nil)
        #endif
        // Firebase 未初期化（Debug）のときは内部で何もしない。
        CrashReportingManager.shared.configure()
        // レビュー依頼の「最低起動回数」判定に使う
        ReviewRequestCoordinator.shared.recordLaunch()

        // UserDefaultsセットアップ
        UserDefaultsUtil.shared.appLastLaunchDate = Date()
        UserDefaultsUtil.shared.appLaunchCount += 1

        // プレイヤーデータのマイグレーション
        if !UserDefaultsUtil.shared.playerDataMigratedToCoreData {
            CommonDataBrain.shared.migrateToCoreData()
        }

        return true
    }
    
    // MARK: UISceneSession Lifecycle
    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        // Called when a new scene session is being created.
        // Use this method to select a configuration to create the new scene with.
        return UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }
    func application(_ application: UIApplication, didDiscardSceneSessions sceneSessions: Set<UISceneSession>) {
        // Called when the user discards a scene session.
        // If any sessions were discarded while the application was not running, this will be called shortly after application:didFinishLaunchingWithOptions.
        // Use this method to release any resources that were specific to the discarded scenes, as they will not return.
    }
}
