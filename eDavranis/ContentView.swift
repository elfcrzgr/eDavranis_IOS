import SwiftUI
import FirebaseAuth

struct ContentView: View {
    @AppStorage("schoolID") private var schoolCode = ""
    @AppStorage("savedEmail") private var savedEmail = ""
    @State private var isUserLoggedIn = false
    
    var body: some View {
        Group {
            // Eğer Firebase ile kurumsal giriş yapılmışsa VEYA öğretmen yerel modu seçmişse ana ekrana al
            if isUserLoggedIn || (schoolCode.isEmpty && savedEmail == "local_teacher@user.com") {
                MainView()
            } else {
                LoginView()
            }
        }
        .onAppear {
            // İlk açılışta oturum kontrolü
            checkAuth()
        }
        // Sınıf yönetiminden gelen "Giriş Başarılı" sinyalini dinliyoruz
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("LocalLoginSuccess"))) { _ in
            self.isUserLoggedIn = true
        }
        
        // ContentView.swift içindeki Group veya ZStack'in en altına ekle:
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("UserLoggedOut"))) { _ in
            self.isUserLoggedIn = false
            // Hafıza temizlendiği için ContentView otomatik olarak LoginView'u ekrana basacak
        }
    }
    
    private func checkAuth() {
        if Auth.auth().currentUser != nil {
            self.isUserLoggedIn = true
        } else {
            self.isUserLoggedIn = false
        }
    }
}
