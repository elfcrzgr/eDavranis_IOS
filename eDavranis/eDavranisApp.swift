import SwiftUI
import FirebaseCore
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

    var body: some Scene {
        WindowGroup {
            ContentView()
                .onAppear {
                    requestTrackingAuthorization()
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
