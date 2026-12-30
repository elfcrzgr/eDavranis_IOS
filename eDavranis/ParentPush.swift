import Foundation
import UIKit
import UserNotifications
import FirebaseAuth
import FirebaseFirestore
import FirebaseMessaging

enum ParentPush {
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
}
