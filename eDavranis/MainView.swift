import SwiftUI
import FirebaseAuth
import FirebaseFirestore

struct MainView: View {
    @StateObject private var viewModel = MainViewModel()
    @StateObject private var adManager = InterstitialAdManager() // Reklam Yöneticisi
    
    @State private var searchText = ""
    @State private var classText = ""
    @State private var oldClassText = ""
    
    @State private var onlyMine = false
    @State private var myStudentNos: Set<String> = []
    
    @State private var teacherName = ""
    @State private var pendingParentRequests = 0
    
    // --- ŞİFRE DEĞİŞTİRME STATES ---
    @State private var showingPasswordPopup = false
    @State private var currentPassword = "" // Mevcut şifre alanı eklendi
    @State private var newPassword = ""
    @State private var confirmPassword = ""
    @State private var isPasswordLoading = false
    @State private var passwordAlertMessage = ""
    @State private var showingPasswordAlert = false
    
    enum SortType { case defaultSort, name, studentClass, positive, negative }
    @State private var currentSort: SortType = .defaultSort
    
    private var isDemo: Bool {
        Auth.auth().currentUser?.email?.lowercased() == "demo@edavranis.com"
    }
    private var isParentAdmin: Bool {
        Auth.auth().currentUser?.email?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased() == "bilisim@bilisim.com"
    }
    
    var filteredStudents: [Student] {
        var result = viewModel.students
        if onlyMine {
            result = result.filter { myStudentNos.contains($0.studentNo ?? "") }
        }
        let isSearching = !searchText.isEmpty || !classText.isEmpty
        
        if !searchText.isEmpty {
            result = result.filter { student in
                let nameMatch = student.name?.localizedCaseInsensitiveContains(searchText) ?? false
                let noMatch = student.studentNo?.localizedCaseInsensitiveContains(searchText) ?? false
                return nameMatch || noMatch
            }
        }
        
        if !classText.isEmpty {
            result = result.filter { student in
                student.studentClass?.localizedCaseInsensitiveContains(classText) ?? false
            }
        }
        
        result.sort { s1, s2 in
            switch currentSort {
            case .defaultSort:
                let t1 = s1.positiveCount + s1.negativeCount
                let t2 = s2.positiveCount + s2.negativeCount
                if t1 != t2 { return t1 > t2 }
                return (s1.name ?? "") < (s2.name ?? "")
            case .name: return (s1.name ?? "") < (s2.name ?? "")
            case .studentClass:
                let c1 = Int(s1.studentClass?.filter { $0.isNumber } ?? "") ?? 0
                let c2 = Int(s2.studentClass?.filter { $0.isNumber } ?? "") ?? 0
                if c1 != c2 { return c1 < c2 }
                return (s1.name ?? "") < (s2.name ?? "")
            case .positive:
                if s1.positiveCount != s2.positiveCount { return s1.positiveCount > s2.positiveCount }
                return (s1.name ?? "") < (s2.name ?? "")
            case .negative:
                if s1.negativeCount != s2.negativeCount { return s1.negativeCount > s2.negativeCount }
                return (s1.name ?? "") < (s2.name ?? "")
            }
        }
        
        if !isSearching {
            return Array(result.prefix(20))
        }
        return result
    }
    
    var body: some View {
        NavigationView {
            ZStack { // Ortadaki Popup için en dış katman ZStack
                
                VStack(spacing: 0) {
                    // --- ÜST KISIM (HOŞ GELDİNİZ VE ÇIKIŞ) ---
                    HStack {
                        Text("E-Davranış")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(Color(hex: "#66BB6A"))
                        
                        Spacer()
                        
                        VStack(alignment: .trailing, spacing: 4) {
                            if teacherName.isEmpty {
                                Text("Hoş Geldiniz")
                                    .font(.system(size: 13))
                                    .foregroundColor(.gray)
                                    .italic()
                            } else {
                                Button(action: {
                                    currentPassword = ""
                                    newPassword = ""
                                    confirmPassword = ""
                                    withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                                        showingPasswordPopup = true
                                    }
                                }) {
                                    HStack(spacing: 0) {
                                        Text("Hoş Geldiniz, ")
                                            .font(.system(size: 13))
                                            .foregroundColor(.gray)
                                            .italic()
                                        Text(teacherName)
                                            .font(.system(size: 16, weight: .bold))
                                            .foregroundColor(Color(hex: "#202124"))
                                            .underline(true, color: Color(hex: "#1A73E8"))
                                    }
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                            
                            // MainView.swift içerisindeki Çıkış Yap butonu aksiyonunu bununla yenile:
                            Button(action: {
                                // 1. Firebase oturumu varsa kapat
                                try? Auth.auth().signOut()
                                
                                // 2. Yerel mod hafıza kilitlerini tamamen temizle
                                UserDefaults.standard.set("", forKey: "schoolID")
                                UserDefaults.standard.set("", forKey: "savedEmail")
                                UserDefaults.standard.set("", forKey: "selectedLocalClassID")
                                
                                // Kök ekrana (ContentView/LoginView) çıkış yapıldığını bildiriyoruz
                                NotificationCenter.default.post(name: NSNotification.Name("RefreshMainView"), object: nil)
                                NotificationCenter.default.post(name: NSNotification.Name("UserLoggedOut"), object: nil)
                            }) {
                                Text("Çıkış Yap")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(Color(hex: "#D93025"))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color(hex: "#FCE8E6"))
                                    .cornerRadius(6)
                            }
                            if isParentAdmin {
                                NavigationLink(destination: ParentRequestsAdminView()) {
                                    Text(pendingParentRequests > 0 ? "Veli Başvuruları (\(pendingParentRequests))" : "Veli Başvuruları")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(Color(hex: "#1A73E8"))
                                }
                            }
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 10)
                    .background(Color.white)
                    .onAppear(perform: listenPendingRequests)
                    
                    // --- ARAMA VE SIRALAMA ÇUBUĞU ---
                    HStack {
                        Image(systemName: "magnifyingglass").foregroundColor(.gray)
                        
                        TextField("", text: $searchText, prompt: Text("İsim / No Ara").foregroundColor(.gray.opacity(0.8)))
                            .foregroundColor(.black)
                            .autocapitalization(.none)
                            .disableAutocorrection(true)
                            .submitLabel(.done)
                            .onSubmit { hideKeyboard() }
                        
                        Divider().frame(height: 24)
                        
                        TextField("", text: $classText, prompt: Text("Sınıf").foregroundColor(.gray.opacity(0.8)))
                            .foregroundColor(.black)
                            .frame(width: 70)
                            .multilineTextAlignment(.center)
                            .autocapitalization(.none)
                            .submitLabel(.done)
                            .onSubmit { hideKeyboard() }
                            .onChange(of: classText) { oldValue, newValue in
                                if newValue.count > oldClassText.count {
                                    if newValue == "9" || newValue == "10" || newValue == "11" || newValue == "12" {
                                        classText = newValue + "-"
                                    }
                                }
                                oldClassText = classText
                            }
                        
                        Menu {
                            Button {
                                if onlyMine {
                                    onlyMine = false              // tekrar basınca kapanır
                                } else {
                                    onlyMine = true
                                    currentSort = .defaultSort    // diğer sıralamalar iptal
                                    loadMyRecords()
                                }
                            } label: {
                                if onlyMine { Label("Benim Kayıtlarım", systemImage: "checkmark") } else { Text("Benim Kayıtlarım") }
                            }
                            Button { onlyMine = false; currentSort = .name } label: {
                                if !onlyMine && currentSort == .name { Label("Ada Göre (A-Z)", systemImage: "checkmark") } else { Text("Ada Göre (A-Z)") }
                            }
                            Button { onlyMine = false; currentSort = .studentClass } label: {
                                if !onlyMine && currentSort == .studentClass { Label("Sınıfa Göre", systemImage: "checkmark") } else { Text("Sınıfa Göre") }
                            }
                            Button { onlyMine = false; currentSort = .positive } label: {
                                if !onlyMine && currentSort == .positive { Label("En Çok Olumlu", systemImage: "checkmark") } else { Text("En Çok Olumlu") }
                            }
                            Button { onlyMine = false; currentSort = .negative } label: {
                                if !onlyMine && currentSort == .negative { Label("En Çok Olumsuz", systemImage: "checkmark") } else { Text("En Çok Olumsuz") }
                            }
                        } label: {
                            Image(systemName: "line.3.horizontal.decrease.circle.fill")
                                .font(.system(size: 26))
                                .foregroundColor(Color(hex: "#1A73E8"))
                        }
                        
                    }
                    .padding()
                    .background(Color.white)
                    .cornerRadius(12)
                    .shadow(color: Color.black.opacity(0.05), radius: 5, x: 0, y: 2)
                    .padding(.horizontal)
                    .padding(.bottom, 10)
                    
                    // --- ÖĞRENCİ LİSTESİ ---
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            if filteredStudents.isEmpty {
                                Text("Öğrenci bulunamadı.")
                                    .foregroundColor(.gray)
                                    .padding(.top, 40)
                            } else {
                                ForEach(filteredStudents) { student in
                                    NavigationLink(destination: StudentDetailView(student: student, adManager: adManager)) {
                                        StudentRowView(student: student)
                                    }
                                    .buttonStyle(PlainButtonStyle())
                                    .simultaneousGesture(TapGesture().onEnded {
                                        adManager.showAdIfReady()
                                    })
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 10)
                    }
                    .simultaneousGesture(DragGesture().onChanged { _ in
                        hideKeyboard()
                    })
                    
                    // --- ANA LİSTE ALT BANNER REKLAMI ---
                    BannerAdView(adUnitID: "xaytt1r35qcwzokl")
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Color(hex: "#F8F9FA"))
                        .shadow(color: Color.black.opacity(0.05), radius: 3, y: -2)
                }
                .background(
                    Color(hex: "#F8F9FA")
                        .edgesIgnoringSafeArea(.all)
                        .onTapGesture { hideKeyboard() }
                )
                
                // --- KUSURSUZ ŞİFRE DEĞİŞTİRME POPUP VIEW ---
                if showingPasswordPopup {
                    ZStack {
                        Color.black.opacity(0.4)
                            .edgesIgnoringSafeArea(.all)
                            .onTapGesture {
                                if !isPasswordLoading { withAnimation { showingPasswordPopup = false } }
                            }
                        
                        VStack(spacing: 18) {
                            Image(systemName: "lock.shield.fill")
                                .font(.system(size: 38))
                                .foregroundColor(Color(hex: "#1A73E8"))
                                .padding(.top, 10)
                            
                            Text("Şifre Güncelleme")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(Color(hex: "#202124"))
                            
                            if isDemo {
                                Text("Demo hesabında şifre değiştirilemez.")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(Color(hex: "#D93025"))
                                    .multilineTextAlignment(.center)
                                    .padding(10)
                                    .frame(maxWidth: .infinity)
                                    .background(Color(hex: "#FCE8E6"))
                                    .cornerRadius(8)
                                    .padding(.horizontal, 10)
                            }
                            
                            VStack(alignment: .leading, spacing: 12) {
                                // Mevcut Şifre Giriş Kutusu
                                SecureField("", text: $currentPassword, prompt: Text("Mevcut Şifreniz").foregroundColor(.gray))
                                    .padding()
                                    .background(Color(hex: "#F1F3F4"))
                                    .cornerRadius(10)
                                    .foregroundColor(.black)
                                
                                Divider().padding(.vertical, 2)
                                
                                SecureField("", text: $newPassword, prompt: Text("Yeni Şifre").foregroundColor(.gray))
                                    .padding()
                                    .background(Color(hex: "#F1F3F4"))
                                    .cornerRadius(10)
                                    .foregroundColor(.black)
                                
                                SecureField("", text: $confirmPassword, prompt: Text("Yeni Şifre (Tekrar)").foregroundColor(.gray))
                                    .padding()
                                    .background(Color(hex: "#F1F3F4"))
                                    .cornerRadius(10)
                                    .foregroundColor(.black)
                            }
                            .padding(.horizontal, 10)
                            .disabled(isDemo)
                            .opacity(isDemo ? 0.5 : 1)
                            
                            HStack(spacing: 12) {
                                Button("İptal") {
                                    withAnimation { showingPasswordPopup = false }
                                }
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.gray)
                                .frame(maxWidth: .infinity)
                                .frame(height: 48)
                                .background(Color(hex: "#F1F3F4"))
                                .cornerRadius(10)
                                .disabled(isPasswordLoading)
                                
                                Button(action: updatePasswordWithReauth) {
                                    ZStack {
                                        if isPasswordLoading {
                                            ProgressView().tint(.white)
                                        } else {
                                            Text("Güncelle").font(.system(size: 15, weight: .bold))
                                        }
                                    }
                                }
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 48)
                                .background(Color(hex: isDemo ? "#BDC1C6" : "#1A73E8"))
                                .cornerRadius(10)
                                .disabled(isPasswordLoading || isDemo)
                            }
                            .padding(.horizontal, 10)
                        }
                        .padding(24)
                        .background(Color.white)
                        .cornerRadius(20)
                        .shadow(color: Color.black.opacity(0.15), radius: 15)
                        .padding(.horizontal, 35)
                    }
                    .zIndex(10)
                }
                
            }
            .navigationBarHidden(true)
            .onAppear {
                viewModel.fetchStudents()
                fetchTeacherName()
                if onlyMine { loadMyRecords() }
            }
            
            .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("RefreshMainView"))) { _ in
                viewModel.fetchStudents()
            }
            .viewAlert(isPresented: $showingPasswordAlert) {
                Alert(
                    title: Text("Bilgi"),
                    message: Text(passwordAlertMessage),
                    dismissButton: .default(Text("Tamam"))
                )
            }
        }
    }
    


private func loadMyRecords() {
    guard let raw = Auth.auth().currentUser?.email?.trimmingCharacters(in: .whitespaces) else { return }
    let schoolID = UserDefaults.standard.string(forKey: "schoolID") ?? ""
    if schoolID.isEmpty { return }

    var emails = [raw]
    if raw.lowercased() != raw { emails.append(raw.lowercased()) }

    Firestore.firestore().collection("Schools").document(schoolID).collection("Behaviors")
        .whereField("teacherEmail", in: emails)
        .getDocuments { snap, _ in
            guard let docs = snap?.documents else { return }
            myStudentNos = Set(docs.compactMap { $0.data()["studentNo"] as? String })
        }
}

    private func listenPendingRequests() {
        guard isParentAdmin else { return }
        let schoolID = UserDefaults.standard.string(forKey: "schoolID") ?? ""
        guard !schoolID.isEmpty else { return }
        Firestore.firestore().collection("Schools").document(schoolID)
            .collection("ParentRequests")
            .whereField("status", isEqualTo: "pending")
            .addSnapshotListener { snap, _ in
                pendingParentRequests = snap?.documents.count ?? 0
            }
    }


    // --- GÜVENLİ ŞİFRE DEĞİŞTİRME MOTORU (RE-AUTHENTICATION DAHİL) ---
        private func updatePasswordWithReauth() {
            // Önce aktif kullanıcıyı ve e-postasını alıyoruz
            guard let user = Auth.auth().currentUser, let email = user.email else { return }
            
            // --- DEMO HESABI KORUMASI ---
            if email.lowercased() == "demo@edavranis.com" {
                passwordAlertMessage = "Demo hesabı üzerinden şifre değiştirme işlemi yapılamaz."
                showingPasswordAlert = true
                return // İşlemi burada kesiyoruz, aşağıdaki adımlara geçilmez.
            }
            
            let cleanCurrentPassword = currentPassword.trimmingCharacters(in: .whitespaces)
            let cleanNewPassword = newPassword.trimmingCharacters(in: .whitespaces)
            
            // 1. Kontroller
            if cleanCurrentPassword.isEmpty {
                passwordAlertMessage = "Lütfen mevcut şifrenizi girin."
                showingPasswordAlert = true
                return
            }
            if cleanNewPassword.isEmpty {
                passwordAlertMessage = "Lütfen yeni şifrenizi girin."
                showingPasswordAlert = true
                return
            }
            if cleanNewPassword.count < 6 {
                passwordAlertMessage = "Güvenliğiniz için yeni şifre en az 6 karakter olmalıdır."
                showingPasswordAlert = true
                return
            }
            if newPassword != confirmPassword {
                passwordAlertMessage = "Girdiğiniz yeni şifreler birbiriyle eşleşmiyor."
                showingPasswordAlert = true
                return
            }
            
            isPasswordLoading = true
            
            // Kullanıcının kimlik bilgilerini oluşturuyoruz
            let credential = EmailAuthProvider.credential(withEmail: email, password: cleanCurrentPassword)
            
            // ADIM 1: Mevcut şifreyle oturumu arka planda tazeliyoruz
            user.reauthenticate(with: credential) { authResult, error in
                if let error = error {
                    isPasswordLoading = false
                    passwordAlertMessage = "Mevcut şifreniz hatalı. Lütfen kontrol edip tekrar deneyin."
                    showingPasswordAlert = true
                    return
                }
                
                // ADIM 2: Oturum başarıyla tazelendi, şimdi yeni şifreyi kaydedebiliriz
                user.updatePassword(to: cleanNewPassword) { updateError in
                    isPasswordLoading = false
                    
                    if let updateError = updateError {
                        passwordAlertMessage = "Şifre güncellenemedi: \(updateError.localizedDescription)"
                        showingPasswordAlert = true
                    } else {
                        passwordAlertMessage = "Şifreniz başarıyla güncellendi! Artık yeni şifrenizle devam edebilirsiniz."
                        showingPasswordAlert = true
                        withAnimation {
                            showingPasswordPopup = false
                        }
                    }
                }
            }
        }
    
    private func fetchTeacherName() {
        guard let email = Auth.auth().currentUser?.email else { return }
        let schoolID = UserDefaults.standard.string(forKey: "schoolID") ?? ""
        if schoolID.isEmpty { return }
        
        Firestore.firestore().collection("Schools").document(schoolID).collection("Teachers").document(email).getDocument { doc, error in
            if let doc = doc, doc.exists {
                if let name = doc.data()?["name"] as? String {
                    self.teacherName = name
                } else {
                    self.teacherName = email
                }
            }
        }
    }
}

// Xcode'un yerel uyarısıyla çakışmaması için küçük bir isim değişikliği eklentisi
extension View {
    func viewAlert(isPresented: Binding<Bool>, content: () -> Alert) -> some View {
        self.alert(isPresented: isPresented, content: content)
    }
}

// MARK: - KLAVYEYİ KODLA GİZLEME EKLENTİSİ
extension View {
    func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default: (a, r, g, b) = (1, 1, 1, 0)
        }
        self.init(.sRGB, red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255, opacity: Double(a) / 255)
    }
}
