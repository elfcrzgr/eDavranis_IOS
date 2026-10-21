import Foundation

/// LevelPlay SDK'nın init sürecinin tamamlanıp tamamlanmadığını
/// uygulama genelinde takip eden basit bir singleton.
/// SDK hazır olmadan `loadAd()` çağrılırsa Code=625 hatası alınıyordu,
/// bu yapı sayesinde tüm reklam yükleme çağrıları "init success" callback'ine kadar bekletiliyor.
final class AdsManager {
    static let shared = AdsManager()
    private init() {}

    /// SDK init tamamlandıysa true olur. Bu andan sonra oluşturulan
    /// reklam nesneleri loadAd()'i hemen çağırabilir.
    private(set) var isSDKReady = false

    static let readyNotification = Notification.Name("LevelPlaySDKReady")

    /// LevelPlay.initWith(...) başarı callback'inde çağrılır.
    func markReady() {
        guard !isSDKReady else { return } // birden fazla çağrılırsa tekrar post etme
        isSDKReady = true
        NotificationCenter.default.post(name: AdsManager.readyNotification, object: nil)
    }
}
