import SwiftUI
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore // Firestore import edilmeli
import IronSource
import AppTrackingTransparency

class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
        FirebaseApp.configure()
        return true
    }
}

@main
struct eDavranisApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @Environment(\.scenePhase) private var scenePhase // Yaşam döngüsünü dinlemek için
    
    // Uygulamanızın mevcut okul ID'sini nasıl tuttuğunuza göre burayı ayarlayın.
    // Sabit ise doğrudan, UserDefaults ise oradan çekin.
    let schoolID = UserDefaults.standard.string(forKey: "schoolID") ?? "mms"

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
            }
        }
    }

    private func guncelleOgretmenAktivite() {
        guard let email = Auth.auth().currentUser?.email?.lowercased().trimmingCharacters(in: .whitespaces) else { return }
        
        let defaults = UserDefaults.standard
        let lastPing = defaults.double(forKey: "last_active_ping")
        let now = Date().timeIntervalSince1970

        if now - lastPing > 30 * 60 { // 30 dakika
            let db = Firestore.firestore()
            db.collection("Schools").document(schoolID)
              .collection("Teachers").document(email)
              .updateData([
                  "lastActiveAt": FieldValue.serverTimestamp()
              ]) { error in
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
