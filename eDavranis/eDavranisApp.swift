import SwiftUI
import UIKit
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore // Firestore import edilmeli
import FirebaseMessaging
import UserNotifications
import IronSource
import AppTrackingTransparency

class AppDelegate: NSObject, UIApplicationDelegate, MessagingDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
        FirebaseApp.configure()
        Messaging.messaging().delegate = self
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        return .portrait
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Messaging.messaging().apnsToken = deviceToken
        ParentPush.saveCurrentToken()
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("ParentPush: APNs kaydı başarısız: \(error.localizedDescription)")
    }

    func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
        guard let fcmToken else { return }
        ParentPush.save(token: fcmToken)
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .badge])
    }
}

@main
struct eDavranisApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @Environment(\.scenePhase) private var scenePhase // Yaşam döngüsünü dinlemek için
    
 

    var body: some Scene {
        WindowGroup {
            ContentView()
                .onAppear {
                    requestTrackingAuthorization()
                }
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .active {
                guncelleOgretmenAktivite()
                if UserDefaults.standard.string(forKey: "userRole") == "parent" {
                    ParentPush.saveCurrentToken()
                }
            }
        }
    }

    private func guncelleOgretmenAktivite() {
        guard UserDefaults.standard.string(forKey: "userRole") != "parent" else { return }
        let schoolID = UserDefaults.standard.string(forKey: "schoolID") ?? ""
        guard !schoolID.isEmpty,
              let email = Auth.auth().currentUser?.email?.lowercased().trimmingCharacters(in: .whitespaces) else { return }

        let defaults = UserDefaults.standard
        let lastPing = defaults.double(forKey: "last_active_ping")
        let now = Date().timeIntervalSince1970

        if now - lastPing > 30 * 60 { // 30 dakika
            Firestore.firestore().collection("Schools").document(schoolID)
                .collection("Teachers").document(email)
                .updateData(["lastActiveAt": FieldValue.serverTimestamp()]) { error in
                    if error == nil {
                        defaults.set(now, forKey: "last_active_ping")
                    }
                }
        }
    }

    private func requestTrackingAuthorization() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            ATTrackingManager.requestTrackingAuthorization { status in
                DispatchQueue.main.async {
                    initLevelPlay()
                    print("Tracking izin durumu: \(status.rawValue)")
                }
            }
        }
    }

    private func initLevelPlay() {
        let requestBuilder = LPMInitRequestBuilder(appKey: "276e5522d")
        let initRequest = requestBuilder.build()

        LevelPlay.initWith(initRequest) { config, error in
            if let error = error {
                print("LevelPlay init hatası: \(error.localizedDescription)")
            } else {
                print("LevelPlay başarıyla başlatıldı.")
                AdsManager.shared.markReady()
            }
        }
    }
}
