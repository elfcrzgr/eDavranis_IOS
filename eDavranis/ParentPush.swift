import Foundation
import UIKit
import UserNotifications
import FirebaseAuth
import FirebaseFirestore
import FirebaseMessaging

enum ParentPush {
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
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, _ in
            guard granted else { return }
            DispatchQueue.main.async {
                UIApplication.shared.registerForRemoteNotifications()
            }
        }
        saveCurrentToken()
    }

    static func saveCurrentToken() {
        Messaging.messaging().token { token, _ in
            guard let token else { return }
            save(token: token)
        }
    }

    static func save(token: String) {
        guard UserDefaults.standard.string(forKey: "userRole") == "parent" else { return }
        let schoolID = UserDefaults.standard.string(forKey: "schoolID") ?? ""
        guard !schoolID.isEmpty, let uid = Auth.auth().currentUser?.uid, !token.isEmpty else { return }
        Firestore.firestore().collection("Schools").document(schoolID)
            .collection("Parents").document(uid)
            .setData([
                "fcmToken": token,
                "fcmTokens": FieldValue.arrayUnion([token]),
                "platform": "ios"
            ], merge: true)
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

        guard !schoolID.isEmpty, !uid.isEmpty else {
            finish()
            return
        }

        Messaging.messaging().token { token, _ in
            guard let token, !token.isEmpty else {
                finish()
                return
            }
            let parent = Firestore.firestore().collection("Schools").document(schoolID)
                .collection("Parents").document(uid)
            parent.getDocument { doc, _ in
                var update: [String: Any] = [
                    "fcmTokens": FieldValue.arrayRemove([token])
                ]
                if doc?.data()?["fcmToken"] as? String == token {
                    update["fcmToken"] = FieldValue.delete()
                }
                parent.updateData(update) { _ in finish() }
            }
        }
    }
}
