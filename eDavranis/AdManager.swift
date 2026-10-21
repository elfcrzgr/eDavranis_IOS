import SwiftUI
import Combine
import IronSource

// MARK: - SABİT BANNER GÖRÜNÜMÜ
struct BannerAdView: UIViewRepresentable {
    var adUnitID: String = "xaytt1r35qcwzokl"

    func makeUIView(context: Context) -> UIView {
        let containerView = UIView()
        containerView.backgroundColor = .clear

        let banner = LPMBannerAdView(adUnitId: adUnitID)
        banner.setDelegate(context.coordinator)

        containerView.addSubview(banner)

        banner.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            banner.centerXAnchor.constraint(equalTo: containerView.centerXAnchor),
            banner.centerYAnchor.constraint(equalTo: containerView.centerYAnchor),
            banner.widthAnchor.constraint(equalToConstant: 320),
            banner.heightAnchor.constraint(equalToConstant: 50)
        ])

        context.coordinator.bannerAd = banner
        context.coordinator.adUnitID = adUnitID

        // DÜZELTME BURADA: Doğrudan yüklemek yerine Coordinator'ın güvenli "hazır olunca yükle" metodunu tetikliyoruz
        context.coordinator.loadWhenReady()

        return containerView
    }

    func updateUIView(_ uiView: UIView, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    class Coordinator: NSObject, LPMBannerAdViewDelegate {
        var bannerAd: LPMBannerAdView?
        var adUnitID: String = ""
        private var readyObserver: NSObjectProtocol?
        private var retryCount = 0

        func loadWhenReady() {
            if AdsManager.shared.isSDKReady {
                performLoad()
            } else {
                readyObserver = NotificationCenter.default.addObserver(
                    forName: AdsManager.readyNotification,
                    object: nil,
                    queue: .main
                ) { [weak self] _ in
                    self?.performLoad()
                }
            }
        }

        private func performLoad() {
            guard let banner = bannerAd else { return }
            if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
               let rootVC = windowScene.windows.first?.rootViewController {
                banner.loadAd(with: rootVC)
            } else {
                retryLoading()
            }
        }

        private func retryLoading() {
            guard retryCount < 5 else { return }
            retryCount += 1
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
                self?.performLoad()
            }
        }

        deinit {
            if let observer = readyObserver {
                NotificationCenter.default.removeObserver(observer)
            }
        }

        func didLoadAd(with adInfo: LPMAdInfo) {
            print("Banner başarıyla yüklendi: \(adUnitID)")
        }
        
        func didFailToLoadAd(withAdUnitId adUnitId: String, error: Error) {
            print("Banner yüklenemedi: \(error.localizedDescription), tekrar deneniyor...")
            retryLoading()
        }
        
        func didClickAd(with adInfo: LPMAdInfo) {}
        func didLeaveApp(with adInfo: LPMAdInfo) {}
        func didDisplayAd(with adInfo: LPMAdInfo) {}
        func didFailToDisplayAd(with adInfo: LPMAdInfo, error: Error) {}
        func didExpandAd(with adInfo: LPMAdInfo) {}
        func didCollapseAd(with adInfo: LPMAdInfo) {}
    }
}

// MARK: - GEÇİŞ REKLAMI (INTERSTITIAL) YÖNETİCİSİ
class InterstitialAdManager: NSObject, ObservableObject, LPMInterstitialAdDelegate {
    private var interstitialAd: LPMInterstitialAd?
    @Published var clickCount = 0
    private let adUnitID = "mc7gtp32ec8d5ftb"
    private var readyObserver: NSObjectProtocol?

    override init() {
        super.init()
        interstitialAd = LPMInterstitialAd(adUnitId: adUnitID)
        interstitialAd?.setDelegate(self)
        
        // SDK'nın hazır olmasını bekleyerek güvenli yükleme
        if AdsManager.shared.isSDKReady {
            loadAd()
        } else {
            readyObserver = NotificationCenter.default.addObserver(
                forName: AdsManager.readyNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.loadAd()
            }
        }
    }

    func loadAd() {
        interstitialAd?.loadAd()
    }

    func showAdIfReady() {
        clickCount += 1

        if clickCount % 3 == 0 {
            guard let interstitialAd = interstitialAd, interstitialAd.isAdReady() else {
                print("Geçiş reklamı henüz hazır değil, arka planda yükleniyor...")
                loadAd()
                return
            }

            if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
               let rootVC = windowScene.windows.first?.rootViewController {
                interstitialAd.showAd(viewController: rootVC, placementName: nil)
            }
        }
    }

    // MARK: - LPMInterstitialAdDelegate
    func didLoadAd(with adInfo: LPMAdInfo) {
        print("Geçiş Reklamı (Interstitial) hazır.")
    }
    
    func didFailToLoadAd(withAdUnitId adUnitId: String, error: Error) {
        print("Geçiş reklamı yüklenemedi: \(error.localizedDescription)")
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            self.loadAd()
        }
    }
    
    func didDisplayAd(with adInfo: LPMAdInfo) {}
    func didFailToDisplayAd(with adInfo: LPMAdInfo, error: Error) {}
    func didClickAd(with adInfo: LPMAdInfo) {}
    
    func didCloseAd(with adInfo: LPMAdInfo) {
        loadAd()
    }

    deinit {
        if let observer = readyObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }
}
