import Foundation
import UIKit
import UserNotifications
import FirebaseAuth
import FirebaseFirestore
import FirebaseMessaging

enum ParentPush {
    private static var latestToken: String?
    private static var isDeletingAccount = false

    static func beginAccountDeletion() {
        isDeletingAccount = true
    }

    static func endAccountDeletion() {
        isDeletingAccount = false
    }

    static func show(body: String) {
        let content = UNMutableNotificationContent()
        content.title = "E-Davranış"
        content.body = body
        content.sound = .default
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    static func start() {
        guard UserDefaults.standard.string(forKey: "userRole") == "parent" else { return }
        DispatchQueue.main.async {
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, error in
                if let error = error {
                    print("ParentPush: bildirim izni alınamadı: \(error.localizedDescription)")
                }
                if !granted {
                    print("ParentPush: bildirim izni verilmedi")
                }
                DispatchQueue.main.async {
                    UIApplication.shared.registerForRemoteNotifications()
                    saveCurrentToken()
                }
            }
        }
        saveCurrentToken()
    }

    static func saveCurrentToken() {
        if let latestToken, !latestToken.isEmpty {
            save(token: latestToken)
        }
        Messaging.messaging().token { token, error in
            if let error = error {
                print("ParentPush: FCM token alınamadı: \(error.localizedDescription)")
                return
            }
            guard let token, !token.isEmpty else {
                print("ParentPush: FCM token boş")
                return
            }
            save(token: token)
        }
    }

    static func save(token: String) {
        guard !token.isEmpty else { return }
        latestToken = token
        guard !isDeletingAccount else {
            print("ParentPush: hesap silinirken token yazılmadı")
            return
        }
        guard UserDefaults.standard.string(forKey: "userRole") == "parent" else {
            print("ParentPush: token önbelleğe alındı, veli oturumu henüz hazır değil")
            return
        }
        let schoolID = UserDefaults.standard.string(forKey: "schoolID") ?? ""
        guard !schoolID.isEmpty, let uid = Auth.auth().currentUser?.uid else {
            print("ParentPush: token önbelleğe alındı, okul veya oturum henüz hazır değil")
            return
        }
        // Pending parents may not have Parents/{uid} yet. Create is allowed when studentNos is absent.
        // After approval the same merge only updates fcmToken, fcmTokens, and platform.
        Firestore.firestore().collection("Schools").document(schoolID)
            .collection("Parents").document(uid)
            .setData([
                "fcmToken": token,
                "fcmTokens": FieldValue.arrayUnion([token]),
                "platform": "ios"
            ], merge: true) { error in
                if let error = error {
                    print("ParentPush: token kaydedilemedi: \(error.localizedDescription)")
                } else {
                    print("ParentPush: token kaydedildi")
                }
            }
    }

    static func removeCurrentDeviceToken(schoolID: String, uid: String, done: @escaping () -> Void) {
        var finished = false
        let finish = {
            DispatchQueue.main.async {
                guard !finished else { return }
                finished = true
                done()
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4, execute: finish)

        guard !isDeletingAccount, !schoolID.isEmpty, !uid.isEmpty else {
            finish()
            return
        }

        Messaging.messaging().token { token, error in
            if let error = error {
                print("ParentPush: silinecek FCM token alınamadı: \(error.localizedDescription)")
            }
            let resolved = (token?.isEmpty == false ? token : latestToken) ?? ""
            guard !resolved.isEmpty else {
                finish()
                return
            }
            let parent = Firestore.firestore().collection("Schools").document(schoolID)
                .collection("Parents").document(uid)
            parent.getDocument { doc, _ in
                var update: [String: Any] = [
                    "fcmTokens": FieldValue.arrayRemove([resolved])
                ]
                if doc?.data()?["fcmToken"] as? String == resolved {
                    update["fcmToken"] = FieldValue.delete()
                }
                parent.updateData(update) { updateError in
                    if let updateError = updateError {
                        print("ParentPush: token silinemedi: \(updateError.localizedDescription)")
                    }
                    finish()
                }
            }
        }
    }
}
