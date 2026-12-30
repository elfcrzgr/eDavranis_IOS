import SwiftUI
import FirebaseAuth

struct ContentView: View {
    @AppStorage("schoolID") private var schoolCode = ""
    @AppStorage("savedEmail") private var savedEmail = ""
    @AppStorage("userRole") private var userRole = "teacher"
    @State private var isUserLoggedIn = false

    var body: some View {
        Group {
            if isUserLoggedIn && userRole == "parent" {
                ParentView()
            } else if isUserLoggedIn || (schoolCode.isEmpty && savedEmail == "local_teacher@user.com") {
                MainView()
            } else {
                RootLoginView()
            }
        }
        .onAppear { isUserLoggedIn = Auth.auth().currentUser != nil }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("LocalLoginSuccess"))) { _ in
            userRole = "teacher"
            isUserLoggedIn = true
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("ParentLoginSuccess"))) { _ in
            userRole = "parent"
            isUserLoggedIn = true
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("UserLoggedOut"))) { _ in
            isUserLoggedIn = false
        }
    }
}
