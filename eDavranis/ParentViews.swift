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
            ZStack {
                Color.black.ignoresSafeArea()

                VStack(spacing: 16) {
                    Spacer()

               
                    if UIImage(named: "edavranis_logo") != nil {
                        Image("edavranis_logo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 140, height: 140)
                            .cornerRadius(28)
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
                .padding(24)
                .padding(.bottom, 40)
            }
        }
        .preferredColorScheme(.dark)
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
                    .foregroundColor(.gray)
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
                    try? Auth.auth().signOut()
                    show(error.localizedDescription)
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
                        try? Auth.auth().signOut()
                        return show(failText)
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
            .padding()
            .background(RoundedRectangle(cornerRadius: 12).stroke(Color.gray.opacity(0.5)))
    }
}

// MARK: - VELİ ANA EKRANI
final class ParentViewModel: ObservableObject {
    @Published var studentNos: [String] = []
    private var listener: ListenerRegistration?

    func start() {
        let schoolID = UserDefaults.standard.string(forKey: "schoolID") ?? ""
        guard !schoolID.isEmpty, let uid = Auth.auth().currentUser?.uid else { return }
        listener?.remove()
        listener = Firestore.firestore().collection("Schools").document(schoolID)
            .collection("Parents").document(uid)
            .addSnapshotListener { [weak self] doc, _ in
                let nos = doc?.data()?["studentNos"] as? [String] ?? []
                self?.studentNos = nos
                self?.watchNewBehaviors(schoolID: schoolID, studentNos: nos)
            }
    }

    private var behaviorListeners: [ListenerRegistration] = []
    private var knownBehaviorIds: Set<String> = []
    private var primedStudents: Set<String> = []

    private func watchNewBehaviors(schoolID: String, studentNos: [String]) {
        behaviorListeners.forEach { $0.remove() }
        behaviorListeners.removeAll()
        primedStudents.removeAll()
        knownBehaviorIds.removeAll()
        for studentNo in studentNos {
            let listener = Firestore.firestore().collection("Schools").document(schoolID)
                .collection("Behaviors")
                .whereField("studentNo", isEqualTo: studentNo)
                .addSnapshotListener { [weak self] snap, _ in
                    guard let self, let docs = snap?.documents else { return }
                    let firstLoad = self.primedStudents.insert(studentNo).inserted
                    for doc in docs {
                        let isNew = self.knownBehaviorIds.insert(doc.documentID).inserted
                        if firstLoad || !isNew { continue }
                        let data = doc.data()
                        let name = data["studentName"] as? String ?? "Öğrenciniz"
                        let category = data["category"] as? String ?? "Davranış"
                        let behaviors = (data["behaviors"] as? [String] ?? []).joined(separator: ", ")
                        let teacher = data["teacherName"] as? String ?? ""
                        var body = "\(name): \(category)"
                        if !behaviors.isEmpty { body += " - \(behaviors)" }
                        if !teacher.isEmpty { body += " (\(teacher))" }
                        ParentPush.show(body: body)
                    }
                }
            behaviorListeners.append(listener)
        }
    }

    deinit {
        listener?.remove()
        behaviorListeners.forEach { $0.remove() }
    }
}

struct ParentView: View {
    @StateObject private var model = ParentViewModel()
    @State private var selected = ""
    @State private var newCode = ""
    @State private var askCode = false
    @State private var askDelete = false
    @State private var message = ""
    @State private var showMessage = false

    private var current: String {
        model.studentNos.contains(selected) ? selected : (model.studentNos.first ?? "")
    }
    private var isDemo: Bool { Auth.auth().currentUser?.email?.lowercased() == demoParentEmail }
    private var schoolID: String { UserDefaults.standard.string(forKey: "schoolID") ?? "" }

    var body: some View {
        NavigationStack {
            VStack {
                if model.studentNos.count > 1 {
                    Picker("Öğrenci", selection: Binding(get: { current }, set: { selected = $0 })) {
                        ForEach(model.studentNos, id: \.self) { Text("No: \($0)").tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)
                }
                if current.isEmpty {
                    Spacer()
                    Text("Kayıtlı öğrenci bulunamadı.").foregroundColor(.gray)
                    Spacer()
                } else {
                    ChildView(studentNo: current).id(current)
                }
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Menu {
                    if !isDemo {
                        Button("Çocuk ekle") { newCode = ""; askCode = true }
                        Button("Hesabımı sil", role: .destructive) { askDelete = true }
                    }
                    Button("Çıkış yap") { logout() }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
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
        try? Auth.auth().signOut()
        UserDefaults.standard.set("", forKey: "schoolID")
        UserDefaults.standard.set("", forKey: "savedEmail")
        NotificationCenter.default.post(name: NSNotification.Name("UserLoggedOut"), object: nil)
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
