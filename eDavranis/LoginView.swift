import SwiftUI
import FirebaseAuth
import FirebaseFirestore

struct LoginView: View {
    @AppStorage("savedEmail") private var email = ""
    @AppStorage("schoolID") private var schoolCode = ""
    @AppStorage("isPremium") private var isPremium = false // Premium kontrolü
    
    @State private var password = ""
    @State private var isLoading = false
    @State private var errorMessage = ""
    @State private var showAlert = false
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // BAŞLIK
                Text("E-Davranış")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(Color(hex: "#66BB6A"))
                    .padding(.top, 60)
                    .padding(.bottom, 20)
                
                // GİRDİ ALANLARI
                VStack(spacing: 16) {
                    TextField("E-posta", text: $email)
                        .modifier(LoginFieldStyle())
                        .keyboardType(.emailAddress)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                    
                    SecureField("Şifre", text: $password)
                        .modifier(LoginFieldStyle())
                    
                    TextField("Okul Kodu", text: $schoolCode)
                        .modifier(LoginFieldStyle())
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                }
                
                // GİRİŞ YAP BUTONU
                Button(action: performLogin) {
                    Text(isLoading ? "GİRİŞ YAPILIYOR..." : "GİRİŞ YAP")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 55)
                        .background(Color(hex: "#66BB6A"))
                        .cornerRadius(12)
                }
                .disabled(isLoading)
                .padding(.top, 8)
                
                // VEYA ÇİZGİSİ
                HACizgisi()
                
                // DEMO GİRİŞ BUTONU
                Button(action: demoLogin) {
                    Text("🚀 SİSTEMİ DEMO OLARAK DENE")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 55)
                        .background(Color(hex: "#F5A623"))
                        .cornerRadius(28)
                }
                
                // İLETİŞİM MAİLİ
                Button(action: openMailApp) {
                    Text("Kurumsal kayıt ve detaylı bilgi için tıklayınız")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Color(hex: "#1A73E8"))
                        .padding(.top, 16)
                }
            }
            .padding(24)
        }
        .background(
            LinearGradient(
                colors: [Color.white, Color(hex: "#F1F3F6")],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        )
        .preferredColorScheme(.light)
        .alert(isPresented: $showAlert) {
            Alert(title: Text("Uyarı"), message: Text(errorMessage), dismissButton: .default(Text("Tamam")))
        }
    }
    
    private func HACizgisi() -> some View {
        HStack {
            VStack { Divider().background(Color.gray) }
            Text("Veya").foregroundColor(Color(hex: "#5F6368")).font(.system(size: 12))
            VStack { Divider().background(Color.gray) }
        }
        .padding(.vertical, 8)
    }
    
    // MARK: - FONKSİYONLAR
    private func performLogin() {
        guard !email.isEmpty, !password.isEmpty, !schoolCode.isEmpty else {
            errorMessage = "Lütfen tüm alanları doldurun!"
            showAlert = true
            return
        }
        schoolCode = schoolCode.lowercased()
            .trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: "/", with: "")
        guard !schoolCode.isEmpty else {
            loginFailed()
            return
        }
        isLoading = true

        Auth.auth().signIn(withEmail: email, password: password) { result, error in
            guard error == nil, let userEmail = result?.user.email else {
                loginFailed()
                return
            }

            // Bu kullanıcı bu okulun öğretmeni mi?
            Firestore.firestore()
                .collection("Schools").document(schoolCode)
                .collection("Teachers").document(userEmail)
                .getDocument(source: .server) { doc, _ in
                    guard doc?.exists == true else {
                        try? Auth.auth().signOut()
                        loginFailed()
                        return
                    }
                    isLoading = false
                    NotificationCenter.default.post(name: NSNotification.Name("LocalLoginSuccess"), object: nil)
                }
        }
    }

    private func loginFailed() {
        isLoading = false
        errorMessage = "Giriş başarısız. E-posta, şifre veya okul kodu hatalı olabilir."
        showAlert = true
    }
    
    private func demoLogin() {
        schoolCode = "demo-okul"
        email = "demo@edavranis.com"
        password = "123456"
        performLogin()
    }
    
    private func openMailApp() {
        let mailStr = "mailto:ferhat_coker@yahoo.com?subject=E-Davranis%20Sistemi%20Kayit%20Talebi"
        if let url = URL(string: mailStr) { UIApplication.shared.open(url) }
    }
}

private struct LoginFieldStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .foregroundColor(Color(hex: "#202124"))
            .padding()
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.white))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#DADCE0"), lineWidth: 1))
    }
}
