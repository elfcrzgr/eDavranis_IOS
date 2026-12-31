import SwiftUI
import Combine
import FirebaseAuth
import FirebaseFirestore

private let demoParentEmail = "demo-veli@edavranis.com"

private func appError(_ text: String) -> NSError {
    NSError(domain: "veli", code: 1, userInfo: [NSLocalizedDescriptionKey: text])
}

// Kodu kullanır. Geçerliliği Firestore güvenlik kuralları denetler.
private func redeem(schoolID: String, code: String, done: @escaping (Error?) -> Void) {
    let clean = code.uppercased()
        .trimmingCharacters(in: .whitespaces)
        .replacingOccurrences(of: "/", with: "")
    let invalid = appError("Davet kodu geçersiz, kullanılmış veya süresi dolmuş.")
    guard !clean.isEmpty, !schoolID.isEmpty, let user = Auth.auth().currentUser else { return done(invalid) }

    let db = Firestore.firestore()
    let school = db.collection("Schools").document(schoolID)
    let codeRef = school.collection("InviteCodes").document(clean)

    codeRef.getDocument(source: .server) { doc, _ in
        guard let studentNo = doc?.data()?["studentNo"] as? String else { return done(invalid) }
        let batch = db.batch()
        batch.setData([
            "email": user.email ?? "",
            "studentNos": FieldValue.arrayUnion([studentNo]),
            "lastCode": clean
        ], forDocument: school.collection("Parents").document(user.uid), merge: true)
        batch.updateData(["usedBy": user.uid], forDocument: codeRef)
        batch.commit { error in done(error == nil ? nil : invalid) }
    }
}

private func removeStudent(schoolID: String, studentNo: String, done: @escaping (Error?) -> Void) {
    guard !schoolID.isEmpty, !studentNo.isEmpty, let uid = Auth.auth().currentUser?.uid else {
        return done(appError("Öğrenci kaldırılamadı."))
    }
    var values: [Any] = [studentNo]
    if let number = Int(studentNo) { values.append(number) }
    Firestore.firestore().collection("Schools").document(schoolID)
        .collection("Parents").document(uid)
        .updateData(["studentNos": FieldValue.arrayRemove(values)]) { error in
            done(error == nil ? nil : appError("Öğrenci kaldırılamadı."))
        }
}

private func deleteParent(schoolID: String, done: @escaping (Error?) -> Void) {
    guard !schoolID.isEmpty, let user = Auth.auth().currentUser, let email = user.email else {
        return done(appError("Oturum bulunamadı."))
    }
    // Firebase hesap silmek için yakın zamanda giriş ister
    guard let last = user.metadata.lastSignInDate, Date().timeIntervalSince(last) < 240 else {
        return done(appError("Güvenlik için çıkış yapıp tekrar giriş yapın, sonra hesabı silin."))
    }
    let school = Firestore.firestore().collection("Schools").document(schoolID)
    school.collection("Parents").document(user.uid).delete { error in
        if let error = error { return done(error) }
        // Aynı e-posta bu okulda öğretmense giriş hesabı silinmez
        school.collection("Teachers").document(email).getDocument(source: .server) { doc, _ in
            if doc?.exists == true { return done(nil) }
            user.delete { done($0) }
        }
    }
}

// MARK: - AÇILIŞ EKRANI
struct RootLoginView: View {
    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                ZStack(alignment: .top) {
                    AuthBackdrop(watermarkOpacity: 0.055)

                    VStack(spacing: 16) {
                        Spacer()

                        if UIImage(named: "edavranis_logo") != nil {
                            Image("edavranis_logo")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 140, height: 140)
                        } else {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 90))
                                .foregroundColor(Color(hex: "#66BB6A"))
                        }

                        Spacer()

                        NavigationLink(destination: LoginView()) {
                            startButton("ÖĞRETMEN GİRİŞİ", icon: "graduationcap.fill")
                        }
                        NavigationLink(destination: ParentLoginView()) {
                            startButton("VELİ GİRİŞİ", icon: "figure.2.and.child.holdinghands")
                        }
                    }
                    .padding(.horizontal, 32)
                    .frame(width: geo.size.width, height: geo.size.height * 0.85, alignment: .top)
                }
            }
        }
        .preferredColorScheme(.light)
    }

    private func startButton(_ title: String, icon: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
            Text(title)
        }
        .font(.system(size: 17, weight: .bold))
        .foregroundColor(.white)
        .frame(maxWidth: .infinity)
        .frame(height: 60)
        .background(Color(hex: "#66BB6A"))
        .cornerRadius(14)
    }
}

// MARK: - VELİ GİRİŞİ
struct ParentLoginView: View {
    @AppStorage("savedEmail") private var savedEmail = ""
    @AppStorage("schoolID") private var schoolID = ""
    @AppStorage("userRole") private var userRole = "teacher"

    @State private var email = ""
    @State private var password = ""
    @State private var school = ""
    @State private var code = ""
    @State private var isNew = false
    @State private var isLoading = false
    @State private var message = ""
    @State private var showAlert = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text("E-Davranış")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(Color(hex: "#66BB6A"))
                    .padding(.top, 30)
                Text(isNew ? "Veli hesabı oluşturun" : "Öğrencinizin davranışlarını takip edin")
                    .font(.system(size: 14))
                    .foregroundColor(Color(hex: "#5F6368"))
                    .padding(.bottom, 8)

                Group {
                    TextField("E-posta", text: $email)
                        .keyboardType(.emailAddress)
                        .modifier(FieldStyle())
                    SecureField("Şifre", text: $password)
                        .modifier(FieldStyle())
                    TextField("Okul Kodu", text: $school)
                        .modifier(FieldStyle())
                    if isNew {
                        TextField("Davet Kodu", text: $code)
                            .modifier(FieldStyle())
                    }
                }
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

                Button(action: submit) {
                    Text(isLoading ? "BEKLEYİN..." : (isNew ? "HESAP OLUŞTUR" : "GİRİŞ YAP"))
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 55)
                        .background(Color(hex: "#66BB6A"))
                        .cornerRadius(12)
                }
                .disabled(isLoading)
                .padding(.top, 8)

                Button {
                    isNew.toggle()
                } label: {
                    Text(isNew ? "Hesabım var, giriş yap" : "İlk kez giriyorum (davet kodum var)")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(Color(hex: "#66BB6A"))
                        .frame(maxWidth: .infinity)
                        .frame(height: 55)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#66BB6A"), lineWidth: 1.5))
                }

                if !isNew {
                    Button("Şifremi unuttum") {
                        guard !email.isEmpty else { return show("Önce e-posta adresinizi yazın.") }
                        Auth.auth().sendPasswordReset(withEmail: email) { error in
                            show(error == nil ? "Kayıtlıysa sıfırlama e-postası gönderildi." : "E-posta gönderilemedi.")
                        }
                    }
                    .font(.system(size: 13))
                    .foregroundColor(Color(hex: "#5F6368"))
                }

                Button {
                    email = demoParentEmail
                    password = "123456"
                    school = "demo-okul"
                    isNew = false
                    submit()
                } label: {
                    Text("🚀 VELİ DEMOSUNU DENE")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 55)
                        .background(Color(hex: "#F5A623"))
                        .cornerRadius(28)
                }
                .disabled(isLoading)
            }
            .padding(24)
        }
        .background(AuthBackdrop(watermarkOpacity: 0.035))
        .preferredColorScheme(.light)
        .onAppear { school = schoolID }
        .alert("Uyarı", isPresented: $showAlert) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text(message)
        }
    }

    private func show(_ text: String) {
        isLoading = false
        message = text
        showAlert = true
    }

    private var cleanSchool: String {
        school.lowercased()
            .trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: "/", with: "")
    }

    private func submit() {
        guard !email.isEmpty, !password.isEmpty, !cleanSchool.isEmpty, !isNew || !code.isEmpty else {
            return show("Lütfen tüm alanları doldurun.")
        }
        isLoading = true
        userRole = "parent"
        if isNew { register() } else { signIn() }
    }

    private func register() {
        Auth.auth().createUser(withEmail: email, password: password) { result, error in
            if let user = result?.user {
                link(newUser: user)
            } else if (error as NSError?)?.code == AuthErrorCode.emailAlreadyInUse.rawValue {
                Auth.auth().signIn(withEmail: email, password: password) { result, _ in
                    guard result != nil else { return show("Bu e-posta kayıtlı, şifre hatalı.") }
                    link(newUser: nil)
                }
            } else {
                show("Hesap oluşturulamadı. E-postayı kontrol edin; şifre en az 6 karakter olmalı.")
            }
        }
    }

    private func link(newUser: User?) {
        redeem(schoolID: cleanSchool, code: code) { error in
            if let error = error {
                if let newUser = newUser {
                    newUser.delete { _ in show(error.localizedDescription) }
                } else {
                    let uid = Auth.auth().currentUser?.uid ?? ""
                    ParentPush.removeCurrentDeviceToken(schoolID: cleanSchool, uid: uid) {
                        try? Auth.auth().signOut()
                        show(error.localizedDescription)
                    }
                }
                return
            }
            finish()
        }
    }

    private func signIn() {
        let failText = "Giriş başarısız. E-posta, şifre veya okul kodu hatalı olabilir."
        Auth.auth().signIn(withEmail: email, password: password) { result, _ in
            guard let uid = result?.user.uid else { return show(failText) }
            Firestore.firestore().collection("Schools").document(cleanSchool)
                .collection("Parents").document(uid)
                .getDocument(source: .server) { doc, _ in
                    guard doc?.exists == true else {
                        ParentPush.removeCurrentDeviceToken(schoolID: cleanSchool, uid: uid) {
                            try? Auth.auth().signOut()
                            show(failText)
                        }
                        return
                    }
                    finish()
                }
        }
    }

    private func finish() {
        isLoading = false
        schoolID = cleanSchool
        savedEmail = email
        NotificationCenter.default.post(name: NSNotification.Name("ParentLoginSuccess"), object: nil)
    }
}

private struct FieldStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .foregroundColor(Color(hex: "#202124"))
            .padding()
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.white))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#DADCE0"), lineWidth: 1))
    }
}

// MARK: - VELİ ANA EKRANI
final class ParentViewModel: ObservableObject {
    @Published var studentNos: [String] = []
    @Published var studentNames: [String: String] = [:]
    private var listener: ListenerRegistration?
    private var nameListeners: [ListenerRegistration] = []

    func start() {
        let schoolID = UserDefaults.standard.string(forKey: "schoolID") ?? ""
        guard !schoolID.isEmpty, let uid = Auth.auth().currentUser?.uid else { return }
        listener?.remove()
        listener = Firestore.firestore().collection("Schools").document(schoolID)
            .collection("Parents").document(uid)
            .addSnapshotListener { [weak self] doc, _ in
                let nos = doc?.data()?["studentNos"] as? [String] ?? []
                self?.studentNos = nos
                self?.listenForNames(schoolID: schoolID, studentNos: nos)
            }
    }

    private func listenForNames(schoolID: String, studentNos: [String]) {
        nameListeners.forEach { $0.remove() }
        nameListeners.removeAll()
        let school = Firestore.firestore().collection("Schools").document(schoolID)
        for studentNo in studentNos {
            let listener = school.collection("Students").document(studentNo)
                .addSnapshotListener { [weak self] doc, _ in
                    let name = doc?.data()?["name"] as? String ?? ""
                    DispatchQueue.main.async {
                        self?.studentNames[studentNo] = name
                    }
                }
            nameListeners.append(listener)
        }
    }

    deinit {
        listener?.remove()
        nameListeners.forEach { $0.remove() }
    }
}

private func parentFirstName(_ name: String?) -> String {
    let clean = (name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    guard let first = clean.split(separator: " ").first, !first.isEmpty else { return "Öğrenci" }
    let text = String(first)
    return text.prefix(1).uppercased(with: Locale(identifier: "tr_TR"))
        + text.dropFirst().lowercased(with: Locale(identifier: "tr_TR"))
}

private struct ParentStudentChips: View {
    let studentNos: [String]
    let names: [String: String]
    let selected: String
    let onSelect: (String) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(studentNos, id: \.self) { studentNo in
                        chip(studentNo)
                            .id(studentNo)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
            }
            .onAppear { scroll(proxy) }
            .onChange(of: selected) { _, _ in scroll(proxy) }
        }
    }

    private func chip(_ studentNo: String) -> some View {
        let isSelected = studentNo == selected
        let first = parentFirstName(names[studentNo])
        return Button {
            withAnimation(.easeInOut(duration: 0.22)) {
                onSelect(studentNo)
            }
        } label: {
            HStack(spacing: 8) {
                Text(String(first.prefix(1)))
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(isSelected ? .white : Color(hex: "#2E7D32"))
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(isSelected ? Color.white.opacity(0.22) : Color(hex: "#E8F5E9")))
                VStack(alignment: .leading, spacing: 1) {
                    Text(first)
                        .font(.system(size: 14, weight: .bold))
                    Text("No: \(studentNo)")
                        .font(.system(size: 11))
                        .foregroundColor(isSelected ? Color.white.opacity(0.92) : Color(hex: "#5F6368"))
                }
            }
            .foregroundColor(isSelected ? .white : Color(hex: "#202124"))
            .padding(.leading, 10)
            .padding(.trailing, 14)
            .frame(height: 44)
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(isSelected ? Color(hex: "#66BB6A") : Color.white)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .stroke(isSelected ? Color.clear : Color(hex: "#DADCE0"), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(isSelected ? 0.12 : 0), radius: 4, y: 2)
        }
        .buttonStyle(.plain)
    }

    private func scroll(_ proxy: ScrollViewProxy) {
        guard !selected.isEmpty else { return }
        withAnimation(.easeInOut(duration: 0.25)) {
            proxy.scrollTo(selected, anchor: .center)
        }
    }
}

struct ParentView: View {
    @StateObject private var model = ParentViewModel()
    @State private var selected = ""
    @State private var newCode = ""
    @State private var askCode = false
    @State private var askRemove = false
    @State private var askDelete = false
    @State private var message = ""
    @State private var showMessage = false

    private var current: String {
        model.studentNos.contains(selected) ? selected : (model.studentNos.first ?? "")
    }
    private var isDemo: Bool { Auth.auth().currentUser?.email?.lowercased() == demoParentEmail }
    private var schoolID: String { UserDefaults.standard.string(forKey: "schoolID") ?? "" }
    private var removeTitle: String {
        let name = (model.studentNames[current] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let shown = name.isEmpty ? "Öğrenci" : name
        return "\(shown) hesabınızdan kaldırılsın mı?"
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if model.studentNos.count > 1 {
                    ParentStudentChips(
                        studentNos: model.studentNos,
                        names: model.studentNames,
                        selected: current,
                        onSelect: { selected = $0 }
                    )
                }
                if current.isEmpty {
                    Spacer()
                    Text("Kayıtlı öğrenci bulunamadı.").foregroundColor(.gray)
                    Spacer()
                } else {
                    ChildView(studentNo: current).id(current)
                }
                BannerAdView(adUnitID: "xaytt1r35qcwzokl")
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Color(hex: "#F8F9FA"))
                    .shadow(color: Color.black.opacity(0.05), radius: 3, y: -2)
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Menu {
                    if !isDemo {
                        Button("Çocuk ekle") { newCode = ""; askCode = true }
                        if model.studentNos.count > 1 {
                            Button("Öğrenciyi kaldır") { askRemove = true }
                        }
                        Button("Hesabımı sil", role: .destructive) { askDelete = true }
                    }
                    Button("Çıkış yap") { logout() }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .preferredColorScheme(.light)
        .onAppear {
            model.start()
            ParentPush.start()
        }
        .alert("Davet kodu", isPresented: $askCode) {
            TextField("Kod", text: $newCode)
            Button("Ekle") {
                redeem(schoolID: schoolID, code: newCode) { error in
                    if let error = error { message = error.localizedDescription; showMessage = true }
                }
            }
            Button("İptal", role: .cancel) {}
        }
        .alert(removeTitle, isPresented: $askRemove) {
            Button("Kaldır", role: .destructive) {
                let studentNo = current
                removeStudent(schoolID: schoolID, studentNo: studentNo) { error in
                    if let error = error {
                        message = error.localizedDescription
                        showMessage = true
                    } else {
                        selected = model.studentNos.first(where: { $0 != studentNo }) ?? ""
                    }
                }
            }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Öğrencinin bilgileri ve bildirimleri bu hesapta artık görünmeyecek. Tekrar eklemek için yeni bir davet kodu gerekir.")
        }
        .alert("Hesabınız kalıcı olarak silinsin mi?", isPresented: $askDelete) {
            Button("Sil", role: .destructive) {
                deleteParent(schoolID: schoolID) { error in
                    if let error = error { message = error.localizedDescription; showMessage = true }
                    else { logout() }
                }
            }
            Button("İptal", role: .cancel) {}
        }
        .alert("Uyarı", isPresented: $showMessage) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text(message)
        }
    }

    private func logout() {
        let schoolID = UserDefaults.standard.string(forKey: "schoolID") ?? ""
        let uid = Auth.auth().currentUser?.uid ?? ""
        ParentPush.removeCurrentDeviceToken(schoolID: schoolID, uid: uid) {
            try? Auth.auth().signOut()
            UserDefaults.standard.set("", forKey: "schoolID")
            UserDefaults.standard.set("", forKey: "savedEmail")
            NotificationCenter.default.post(name: NSNotification.Name("UserLoggedOut"), object: nil)
        }
    }
}

struct ChildView: View {
    let studentNo: String
    @StateObject private var model = StudentDetailViewModel()

    private let dark = Color(hex: "#202124")

    var body: some View {
        VStack(spacing: 0) {
            if let s = model.currentStudent {
                header(s)
                Divider()
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    Text("Geçmiş İşlemler")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(dark)
                        .padding(.horizontal, 4)

                    if model.historyList.isEmpty {
                        Text("Henüz davranış kaydı girilmemiş.")
                            .foregroundColor(.gray)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 40)
                    }
                    ForEach(model.historyList) { record in
                        card(record)
                    }
                }
                .padding(16)
            }
        }
        .background(Color(hex: "#F8F9FA"))
        .navigationTitle("Öğrenci Bilgileri")
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(.light)
        .onAppear { model.startListening(studentNo: studentNo) }
    }

    private func header(_ s: Student) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 14) {
                AsyncImage(url: URL(string: s.photoUrl?.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Image(systemName: "person.circle.fill").resizable().foregroundColor(.gray.opacity(0.5))
                }
                .frame(width: 72, height: 72)
                .clipShape(Circle())

                VStack(alignment: .leading, spacing: 4) {
                    Text(s.name ?? "İsimsiz").font(.system(size: 18, weight: .bold)).foregroundColor(dark)
                    HStack(spacing: 24) {
                        info("Okul Numarası", studentNo)
                        info("Sınıf", s.studentClass ?? "---")
                    }
                    info("Bölüm", s.bolum ?? "---")
                }
                Spacer()
            }
            HStack {
                total("Olumlu Davranış", s.positiveCount, "#4CAF50")
                Spacer()
                total("Olumsuz Davranış", s.negativeCount, "#EF5350")
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(Color.white)
    }

    private func info(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading) {
            Text(title).font(.system(size: 11)).foregroundColor(.gray)
            Text(value).font(.system(size: 14, weight: .semibold)).foregroundColor(dark)
        }
    }

    private func total(_ title: String, _ count: Int, _ color: String) -> some View {
        VStack(alignment: .leading) {
            Text(title).font(.system(size: 13, weight: .bold)).foregroundColor(dark)
            Text("Toplam: \(count)").font(.system(size: 15, weight: .bold)).foregroundColor(Color(hex: color))
        }
    }

    private func card(_ record: BehaviorRecord) -> some View {
        let positive = record.category == "Olumlu"
        return VStack(alignment: .leading, spacing: 4) {
            Text(record.formattedDate).font(.system(size: 11)).foregroundColor(.gray)
            Text(record.category ?? "").font(.system(size: 12, weight: .bold))
                .foregroundColor(positive ? .green : .red)
            Text(record.behaviors?.joined(separator: ", ") ?? "")
                .font(.system(size: 15, weight: .bold)).foregroundColor(.black)
            Text("Öğretmen: \(record.teacherName ?? "")").font(.system(size: 12)).foregroundColor(.blue)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(hex: positive ? "#E8F5E9" : "#FFEBEE"))
        .cornerRadius(12)
    }
}
