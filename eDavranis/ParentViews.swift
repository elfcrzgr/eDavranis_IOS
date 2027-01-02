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

private let requiresRecentLogin = appError("REQUIRES_RECENT_LOGIN")

private func normalizedStudentNos(_ value: Any?) -> [String] {
    guard let list = value as? [Any] else { return [] }
    return list.compactMap { item in
        if let text = item as? String {
            let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return clean.isEmpty ? nil : clean
        }
        if let number = item as? NSNumber { return number.stringValue }
        return nil
    }
}

private func deleteParent(schoolID: String, done: @escaping (Error?) -> Void) {
    guard !schoolID.isEmpty, let user = Auth.auth().currentUser, let email = user.email else {
        return done(appError("Oturum bulunamadı."))
    }
    if let lastSignIn = user.metadata.lastSignInDate {
        if Date().timeIntervalSince(lastSignIn) > 240 {
            return done(requiresRecentLogin)
        }
    } else {
        return done(requiresRecentLogin)
    }

    ParentPush.beginAccountDeletion()
    UserDefaults.standard.set("", forKey: "userRole")

    let school = Firestore.firestore().collection("Schools").document(schoolID)
    let parentRef = school.collection("Parents").document(user.uid)
    parentRef.getDocument(source: .server) { doc, readError in
        if let readError = readError {
            ParentPush.endAccountDeletion()
            UserDefaults.standard.set("parent", forKey: "userRole")
            return done(readError)
        }
        let studentNos = normalizedStudentNos(doc?.data()?["studentNos"])
        let alreadyDeleted = (doc?.data()?["deletedByParent"] as? Bool) == true
        let finishParentWrite: (Error?) -> Void = { writeError in
            if let writeError = writeError {
                ParentPush.endAccountDeletion()
                UserDefaults.standard.set("parent", forKey: "userRole")
                return done(writeError)
            }
            school.collection("ParentRequests")
                .whereField("parentUid", isEqualTo: user.uid)
                .getDocuments { snap, _ in
                    let batch = Firestore.firestore().batch()
                    snap?.documents.forEach { batch.deleteDocument($0.reference) }
                    let finishRequests = {
                        school.collection("Teachers").document(email).getDocument(source: .server) { teacher, _ in
                            if teacher?.exists == true { return done(nil) }
                            user.delete { error in
                                if let error = error as NSError?, error.code == AuthErrorCode.requiresRecentLogin.rawValue {
                                    done(requiresRecentLogin)
                                } else if let error = error {
                                    ParentPush.endAccountDeletion()
                                    done(error)
                                } else {
                                    done(nil)
                                }
                            }
                        }
                    }
                    if snap?.documents.isEmpty == false {
                        batch.commit { _ in finishRequests() }
                    } else {
                        finishRequests()
                    }
                }
        }

        if alreadyDeleted {
            finishParentWrite(nil)
        } else if !studentNos.isEmpty {
            parentRef.setData([
                "deletedByParent": true,
                "deletedAt": FieldValue.serverTimestamp(),
                "deletedStudentNos": studentNos,
                "studentNos": []
            ], completion: finishParentWrite)
        } else if doc?.exists == true {
            parentRef.delete(completion: finishParentWrite)
        } else {
            finishParentWrite(nil)
        }
    }
}

// MARK: - AÇILIŞ EKRANI
struct RootLoginView: View {
    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                let logoSize = min(max(min(geo.size.width * 0.45, geo.size.height * 0.24), 140), 240)
                ZStack(alignment: .top) {
                    AuthBackdrop(watermarkOpacity: 0.055)

                    VStack(spacing: 16) {
                        Spacer()

                        if UIImage(named: "edavranis_logo") != nil {
                            Image("edavranis_logo")
                                .resizable()
                                .scaledToFit()
                                .frame(width: logoSize, height: logoSize)
                        } else {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: logoSize * 0.64))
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
                Text("Öğrencinizin davranışlarını takip edin")
                    .font(.system(size: 14))
                    .foregroundColor(Color(hex: "#5F6368"))
                    .padding(.bottom, 8)

                Group {
                    TextField("E-posta", text: $email)
                        .keyboardType(.emailAddress)
                        .textContentType(.emailAddress)
                        .modifier(FieldStyle())
                    SecureField("Şifre", text: $password)
                        .textContentType(.password)
                        .modifier(FieldStyle())
                }
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

                SchoolPickerField(selectedId: $school, preferredId: schoolID)

                Button(action: submit) {
                    Text(isLoading ? "BEKLEYİN..." : "GİRİŞ YAP")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 55)
                        .background(Color(hex: "#66BB6A"))
                        .cornerRadius(12)
                }
                .disabled(isLoading)
                .padding(.top, 8)

                NavigationLink(destination: ParentRequestForm(addStudent: false)) {
                    Text("Veli Kayıt Başvurusu")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(Color(hex: "#66BB6A"))
                        .frame(maxWidth: .infinity)
                        .frame(height: 55)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#66BB6A"), lineWidth: 1.5))
                }

                Button("Şifremi unuttum") {
                    guard !email.isEmpty else { return show("Önce e-posta adresinizi yazın.") }
                    Auth.auth().sendPasswordReset(withEmail: email) { error in
                        show(error == nil ? "Kayıtlıysa sıfırlama e-postası gönderildi." : "E-posta gönderilemedi.")
                    }
                }
                .font(.system(size: 13))
                .foregroundColor(Color(hex: "#5F6368"))

                Button {
                    email = demoParentEmail
                    password = "123456"
                    school = "demo-okul"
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
        .onAppear {
            if school.isEmpty { school = schoolID }
        }
        .overlay {
            if showAlert {
                AppCardDialog(
                    tone: .info,
                    title: "Uyarı",
                    message: message,
                    password: .constant(""),
                    textValue: .constant(""),
                    onPrimary: { showAlert = false }
                )
            }
        }
    }

    private func show(_ text: String) {
        isLoading = false
        message = text
        showAlert = true
    }

    private var cleanSchool: String {
        school.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "/", with: "")
    }

    private func submit() {
        guard !email.isEmpty, !password.isEmpty, !cleanSchool.isEmpty else {
            return show("Lütfen tüm alanları doldurun.")
        }
        isLoading = true
        userRole = "parent"
        signIn()
    }

    private func signIn() {
        let failText = "Giriş başarısız. E-posta, şifre veya okul kodu hatalı olabilir."
        Auth.auth().signIn(withEmail: email, password: password) { result, _ in
            guard let uid = result?.user.uid else { return show(failText) }
            let schoolRef = Firestore.firestore().collection("Schools").document(cleanSchool)
            schoolRef.collection("Parents").document(uid)
                .getDocument(source: .server) { doc, _ in
                    if doc?.exists == true {
                        finish()
                        return
                    }
                    schoolRef.collection("ParentRequests")
                        .whereField("parentUid", isEqualTo: uid)
                        .getDocuments(source: .server) { snap, _ in
                            if let snap = snap, !snap.documents.isEmpty {
                                finish()
                                return
                            }
                            ParentPush.removeCurrentDeviceToken(schoolID: cleanSchool, uid: uid) {
                                try? Auth.auth().signOut()
                                show(failText)
                            }
                        }
                }
        }
    }

    private func finish() {
        isLoading = false
        schoolID = cleanSchool
        savedEmail = email
        userRole = "parent"
        ParentPush.start()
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
    @State private var askAdd = false
    @State private var askRemove = false
    @State private var askDelete = false
    @State private var message = ""
    @State private var showMessage = false
    @State private var askPassword = false
    @State private var deletePassword = ""
    @State private var passwordError = ""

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
                    PendingRequestsView(
                        schoolID: schoolID,
                        linkedStudentNos: model.studentNos,
                        onAddStudent: { askAdd = true },
                        onLogout: logout
                    )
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
                        Button("Çocuk ekle") { askAdd = true }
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
        .sheet(isPresented: $askAdd) {
            NavigationStack {
                ParentRequestForm(addStudent: true)
            }
        }
        .overlay {
            if askRemove {
                AppCardDialog(
                    tone: .destructive,
                    title: removeTitle,
                    message: "Öğrencinin bilgileri ve bildirimleri bu hesapta artık görünmeyecek. Tekrar eklemek için yeni bir başvuru gerekir.",
                    primaryTitle: "Kaldır",
                    secondaryTitle: "Vazgeç",
                    password: .constant(""),
                    textValue: .constant(""),
                    onPrimary: {
                        askRemove = false
                        let studentNo = current
                        removeStudent(schoolID: schoolID, studentNo: studentNo) { error in
                            if let error = error {
                                message = error.localizedDescription
                                showMessage = true
                            } else {
                                selected = model.studentNos.first(where: { $0 != studentNo }) ?? ""
                            }
                        }
                    },
                    onSecondary: { askRemove = false }
                )
            } else if askDelete {
                AppCardDialog(
                    tone: .destructive,
                    title: "Hesabınız kalıcı olarak silinsin mi?",
                    message: "Bu işlem geri alınamaz.",
                    primaryTitle: "Sil",
                    secondaryTitle: "İptal",
                    password: .constant(""),
                    textValue: .constant(""),
                    onPrimary: {
                        askDelete = false
                        startDeleteAccount()
                    },
                    onSecondary: { askDelete = false }
                )
            } else if askPassword {
                AppCardDialog(
                    tone: .warning,
                    title: "Güvenlik Doğrulaması",
                    message: "Hesabınızı silmek için şifrenizi girin",
                    primaryTitle: "Doğrula",
                    secondaryTitle: "Vazgeç",
                    showsPassword: true,
                    password: $deletePassword,
                    textValue: .constant(""),
                    errorText: passwordError,
                    onPrimary: reauthenticateAndDelete,
                    onSecondary: {
                        askPassword = false
                        deletePassword = ""
                        passwordError = ""
                    }
                )
            } else if showMessage {
                AppCardDialog(
                    tone: .info,
                    title: "Uyarı",
                    message: message,
                    password: .constant(""),
                    textValue: .constant(""),
                    onPrimary: { showMessage = false }
                )
            }
        }
    }

    private func startDeleteAccount() {
        deleteParent(schoolID: schoolID) { error in
            if error?.localizedDescription == "REQUIRES_RECENT_LOGIN" {
                deletePassword = ""
                passwordError = ""
                askPassword = true
            } else if let error = error {
                message = error.localizedDescription
                showMessage = true
            } else {
                logout()
            }
        }
    }

    private func reauthenticateAndDelete() {
        guard let user = Auth.auth().currentUser, let email = user.email, !deletePassword.isEmpty else {
            passwordError = "Şifre hatalı, lütfen tekrar deneyin."
            return
        }
        let credential = EmailAuthProvider.credential(withEmail: email, password: deletePassword)
        user.reauthenticate(with: credential) { _, error in
            if error != nil {
                passwordError = "Şifre hatalı, lütfen tekrar deneyin."
                return
            }
            askPassword = false
            deletePassword = ""
            passwordError = ""
            startDeleteAccount()
        }
    }

    private func logout() {
        let schoolID = UserDefaults.standard.string(forKey: "schoolID") ?? ""
        let uid = Auth.auth().currentUser?.uid ?? ""
        ParentPush.removeCurrentDeviceToken(schoolID: schoolID, uid: uid) {
            try? Auth.auth().signOut()
            UserDefaults.standard.set("", forKey: "schoolID")
            UserDefaults.standard.set("", forKey: "savedEmail")
            UserDefaults.standard.set("", forKey: "userRole")
            ParentPush.endAccountDeletion()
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
