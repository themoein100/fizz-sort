//
//  AppDelegate.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import UIKit
import UserNotifications

@main
class AppDelegate: UIResponder, UIApplicationDelegate, UNUserNotificationCenterDelegate {



    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // First, so the launch itself is counted.
        GameAnalytics.shared.configure()

        // One-time migration of existing star data into the economy store
        EconomyStore.shared.migrateFromProgressStoreIfNeeded()

        UNUserNotificationCenter.current().delegate = self

        // Players who already allowed notifications re-register every launch,
        // so a changed token never leaves them unreachable. Never prompts.
        PushNotificationManager.shared.registerForRemoteNotificationsIfAllowed()

        // Asks the Worker what this build is allowed to do — ad switches, the
        // latest published version, the store and privacy links. The answer is
        // cached, so this is a refresh rather than something the game waits on.
        //
        RemoteConfigManager.shared.fetchRemoteConfig()

        // Gather consent before the SDK requests ad inventory. If ads are not
        // allowed, gameplay remains fully usable.
        AdConsentService.shared.gatherConsent { canRequestAds in
            guard canRequestAds else { return }
            AdsService.shared.start()
        }

        return true
    }

    // MARK: Push notifications

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        PushNotificationManager.shared.didRegister(deviceToken: deviceToken)
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        PushNotificationManager.shared.didFailToRegister(error: error)
    }

    func applicationDidBecomeActive(_ application: UIApplication) {
        PushNotificationManager.shared.clearBadge()
    }

    func applicationDidEnterBackground(_ application: UIApplication) {
        AdsService.shared.recordBackgrounding()
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .badge]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse) async {
        guard response.actionIdentifier == UNNotificationDefaultActionIdentifier else { return }
        GameAnalytics.shared.pushOpened()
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
