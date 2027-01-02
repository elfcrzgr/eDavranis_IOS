import SwiftUI
import UIKit
import FirebaseAuth
import FirebaseFirestore

enum PhoneFormat {
    static func digits(_ raw: String) -> String {
        var digits = raw.filter(\.isNumber)
        if digits.hasPrefix("90"), digits.count >= 12 {
            digits = String(digits.dropFirst(2))
        }
        if digits.hasPrefix("5") {
            digits = "0" + digits
        }
        if digits.count > 11 {
            digits = String(digits.prefix(11))
        }
        return digits
    }

    static func display(_ raw: String) -> String {
        let digits = digits(raw)
        var out = ""
        for (index, char) in digits.enumerated() {
            if index == 1 { out.append("(") }
            if index == 4 { out.append(") ") }
            if index == 7 || index == 9 { out.append(" ") }
            out.append(char)
        }
        return out
    }

    static func isValidMobile(_ raw: String) -> Bool {
        let digits = digits(raw)
        return digits.count == 11 && digits.hasPrefix("05")
    }

    static func whatsappDigits(_ raw: String) -> String {
        let digits = digits(raw)
        if digits.hasPrefix("0") { return "90" + digits.dropFirst() }
        return digits
    }
}

enum KvkkText {
    static let version = "2027-01-v1"
    static let body = """
    KVKK Aydınlatma Metni

    Veri sorumlusu, öğrencinin kayıtlı olduğu okul yönetimidir.

    İşlenen veriler: veli adı soyadı, telefon numarası, e-posta adresi, öğrenci adı soyadı, sınıfı, okul numarası, davranış kayıtları ve bildirim göndermek için kullanılan cihaz bildirim adresidir.

    Amaç: veli kaydını doğrulamak, öğrenciyi veli hesabına bağlamak ve öğretmenlerin girdiği davranış kayıtlarını veliye bildirmektir.

    Saklama: kayıt, veli hesabı ve okul kaydı sürdüğü sürece tutulur; hesap silinince veya okul kaydı kalkınca silinir ya da anonimleştirilir.

    Yurt dışı aktarım: uygulama verileri Google Firebase sunucularında tutulabilir. Bu sunucular yurt dışında bulunabilir.

    KVKK'nın 11. maddesi kapsamındaki haklarınız: verilerinizin işlenip işlenmediğini öğrenme, işlenmişse bilgi isteme, amacına uygun kullanılıp kullanılmadığını öğrenme, yurt içinde veya yurt dışında aktarıldığı üçüncü kişileri bilme, eksik veya yanlış işlenmişse düzeltilmesini isteme, silinmesini veya yok edilmesini isteme, bu işlemlerin aktarılan üçüncü kişilere bildirilmesini isteme, otomatik sistemlerle aleyhinize bir sonuç çıkmasına itiraz etme ve kanuna aykırı işleme nedeniyle zararın giderilmesini talep etme.

    Başvuru için okul yönetimiyle iletişime geçebilirsiniz.
    """
}

struct KvkkReaderDialog: View {
    var onRead: () -> Void
    var onClose: () -> Void

    private var sections: [String] {
        KvkkText.body
            .components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && $0 != "KVKK Aydınlatma Metni" }
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black.opacity(0.40)
                    .ignoresSafeArea()
                VStack(spacing: 0) {
                    ZStack {
                        Circle()
                            .fill(Color(hex: "#DBEAFE"))
                            .frame(width: 56, height: 56)
                        Image(systemName: "info")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(Color(hex: "#2563EB"))
                    }
                    Text("KVKK Aydınlatma Metni")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(Color(hex: "#202124"))
                        .multilineTextAlignment(.center)
                        .padding(.top, 14)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(Array(sections.enumerated()), id: \.offset) { _, section in
                                Text(section)
                                    .font(.system(size: 14))
                                    .foregroundColor(Color(hex: "#5F6368"))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .padding(.top, 10)
                    }
                    .frame(maxHeight: min(geo.size.height * 0.46, 380))
                    Button(action: onRead) {
                        Text("Okudum")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(Color(hex: "#66BB6A"))
                            .cornerRadius(12)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 16)
                    Button(action: onClose) {
                        Text("Kapat")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(Color(hex: "#334155"))
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(Color(hex: "#F1F5F9"))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#CBD5E1"), lineWidth: 1.5))
                            .cornerRadius(12)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 8)
                }
                .padding(22)
                .background(Color.white)
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color(hex: "#E5E7EB"), lineWidth: 1))
                .cornerRadius(18)
                .padding(.horizontal, 24)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .preferredColorScheme(.light)
    }
}

struct SchoolOption: Identifiable, Hashable {
    let id: String
    let name: String
    let classes: [String]
}

enum SchoolDirectory {
    static func loadActive(done: @escaping ([SchoolOption], String?) -> Void) {
        Firestore.firestore().collection("PublicSchools").getDocuments { snap, error in
            if error == nil, let docs = snap?.documents, !docs.isEmpty {
                DispatchQueue.main.async { done(parse(docs), nil) }
                return
            }
            Firestore.firestore().collection("Schools").getDocuments { fallback, fallbackError in
                if fallbackError != nil || fallback == nil {
                    DispatchQueue.main.async { done([], "Okullar yüklenemedi.") }
                    return
                }
                DispatchQueue.main.async { done(parse(fallback?.documents ?? []), nil) }
            }
        }
    }

    private static func parse(_ docs: [QueryDocumentSnapshot]) -> [SchoolOption] {
        docs.compactMap { doc -> SchoolOption? in
            let status = (doc.data()["status"] as? String ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()
            if status == "passive" || status == "inactive" { return nil }
            let rawName = (doc.data()["name"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let shortName = (doc.data()["shortName"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if isDemoSchool(id: doc.documentID, name: rawName) || isDemoSchool(id: doc.documentID, name: shortName) {
                return nil
            }
            return SchoolOption(
                id: doc.documentID,
                name: displayName(shortName: shortName, name: rawName, id: doc.documentID),
                classes: readClasses(doc.data()["classes"])
            )
        }
        .sorted { $0.name.compare($1.name, locale: Locale(identifier: "tr_TR")) == .orderedAscending }
    }

    static func displayName(shortName: String, name: String, id: String) -> String {
        if !shortName.isEmpty { return shortName }
        let base = name.isEmpty ? id : name
        let locale = Locale(identifier: "tr_TR")
        guard let range = base.range(of: "Mesleki ve Teknik Anadolu Lisesi", options: [.caseInsensitive], locale: locale) else {
            return base
        }
        let shortened = base.replacingCharacters(in: range, with: "MTAL")
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return shortened.isEmpty ? base : shortened
    }

    static func readClasses(_ raw: Any?) -> [String] {
        let values = (raw as? [Any] ?? []).compactMap { item -> String? in
            let text = String(describing: item).trimmingCharacters(in: .whitespacesAndNewlines)
            return text.isEmpty || text == "nil" ? nil : text
        }
        var unique: [String] = []
        for value in values where !unique.contains(value) {
            unique.append(value)
        }
        return unique.sorted { $0.compare($1, locale: Locale(identifier: "tr_TR")) == .orderedAscending }
    }

    static func isDemoSchool(id: String, name: String) -> Bool {
        let cleanId = id.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return cleanId == "demo-okul"
            || cleanId == "demo"
            || cleanId.contains("demo")
            || cleanName.contains("demo")
    }
}

struct SchoolPickerField: View {
    @Binding var selectedId: String
    var preferredId: String
    var locked: Bool = false
    var onSchoolChange: ((SchoolOption?) -> Void)? = nil

    @State private var schools: [SchoolOption] = []
    @State private var loading = true
    @State private var errorText = ""

    private var selectedName: String {
        schools.first(where: { $0.id.caseInsensitiveCompare(selectedId) == .orderedSame })?.name
            ?? (selectedId.isEmpty ? "" : selectedId)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if loading {
                Text("Okullar yükleniyor...")
                    .font(.system(size: 14))
                    .foregroundColor(Color(hex: "#5F6368"))
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if !errorText.isEmpty {
                Text(errorText)
                    .font(.system(size: 13))
                    .foregroundColor(Color(hex: "#D93025"))
                Button("Tekrar Dene", action: load)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(Color(hex: "#1A73E8"))
            } else {
                Menu {
                    ForEach(schools) { school in
                        Button(school.name) {
                            selectedId = school.id
                            onSchoolChange?(school)
                        }
                    }
                } label: {
                    HStack {
                        Text(selectedName.isEmpty ? "Okul Seçin" : selectedName)
                            .foregroundColor(selectedName.isEmpty ? Color(hex: "#5F6368") : Color(hex: "#202124"))
                            .lineLimit(1)
                            .truncationMode(.tail)
                        Spacer()
                        Image(systemName: "chevron.down")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Color(hex: "#5F6368"))
                    }
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.white))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#DADCE0"), lineWidth: 1))
                }
                .disabled(locked)
            }
        }
        .onAppear(perform: load)
    }

    private func load() {
        loading = true
        errorText = ""
        SchoolDirectory.loadActive { loaded, error in
            loading = false
            if let error = error {
                errorText = error
                schools = []
                return
            }
            schools = loaded
            if SchoolDirectory.isDemoSchool(id: selectedId, name: selectedId) {
                selectedId = ""
            }
            if loaded.isEmpty {
                errorText = "Aktif okul bulunamadı."
                return
            }
            if !SchoolDirectory.isDemoSchool(id: preferredId, name: preferredId),
               let match = loaded.first(where: { $0.id.caseInsensitiveCompare(preferredId) == .orderedSame }) {
                selectedId = match.id
            } else if loaded.count == 1 {
                selectedId = loaded[0].id
            } else if locked, !preferredId.isEmpty, selectedId.isEmpty {
                selectedId = preferredId
            }
            onSchoolChange?(loaded.first(where: { $0.id.caseInsensitiveCompare(selectedId) == .orderedSame }))
        }
    }
}

enum ParentRequestAPI {
    static let maxParents = "Bu öğrenciye en fazla 2 veli bağlanabilir. Yeni veli eklemek için önce mevcut bir veliyi kaldırın."

    static func cleanStudentNo(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func cleanSchool(_ value: String) -> String {
        value.lowercased().trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "/", with: "")
    }

    static func submit(schoolID: String, parentName: String, parentPhone: String, studentName: String, studentClass: String, studentNo: String, done: @escaping (String?) -> Void) {
        guard let user = Auth.auth().currentUser else { return done("Başvuru gönderilemedi.") }
        let no = cleanStudentNo(studentNo)
        let data: [String: Any] = [
            "parentUid": user.uid,
            "parentEmail": user.email ?? "",
            "parentName": parentName,
            "parentPhone": parentPhone,
            "studentNo": no,
            "studentName": studentName,
            "studentClass": studentClass,
            "status": "pending",
            "kvkkVersion": KvkkText.version,
            "kvkkReadAt": FieldValue.serverTimestamp(),
            "createdAt": FieldValue.serverTimestamp(),
            "reviewedAt": NSNull(),
            "reviewedBy": NSNull(),
            "rejectReason": NSNull()
        ]
        Firestore.firestore().collection("Schools").document(schoolID)
            .collection("ParentRequests").document("\(user.uid)_\(no)")
            .setData(data) { error in
                done(error?.localizedDescription)
            }
    }

    static func loadMine(schoolID: String, done: @escaping ([QueryDocumentSnapshot], String?) -> Void) {
        guard let uid = Auth.auth().currentUser?.uid else { return done([], "Oturum bulunamadı.") }
        Firestore.firestore().collection("Schools").document(schoolID)
            .collection("ParentRequests")
            .whereField("parentUid", isEqualTo: uid)
            .getDocuments { snap, error in
                done(snap?.documents ?? [], error?.localizedDescription)
            }
    }

    static func loadPending(schoolID: String, done: @escaping ([QueryDocumentSnapshot], String?) -> Void) {
        Firestore.firestore().collection("Schools").document(schoolID)
            .collection("ParentRequests")
            .whereField("status", isEqualTo: "pending")
            .getDocuments { snap, error in
                done(snap?.documents ?? [], error?.localizedDescription)
            }
    }

    static func approve(schoolID: String, request: QueryDocumentSnapshot, done: @escaping (String?) -> Void) {
        guard let adminEmail = Auth.auth().currentUser?.email else { return done("Onaylanamadı.") }
        let data = request.data()
        let parentUid = data["parentUid"] as? String ?? ""
        let requestNo = cleanStudentNo(textValue(data["studentNo"]))
        guard !parentUid.isEmpty, !requestNo.isEmpty else { return done("Başvuru eksik.") }
        loadStudents(schoolID: schoolID) { students, studentError in
            if let studentError = studentError { return done(studentError) }
            let studentNo = canonicalStudentNo(requestNo: requestNo, students: students)
            linkedParents(schoolID: schoolID, studentNo: studentNo, extraNo: requestNo) { docs, error in
            if let error = error { return done(error) }
            let others = docs.filter { $0.documentID != parentUid }.count
            if others >= 2 { return done(maxParents) }
            let db = Firestore.firestore()
            let batch = db.batch()
            batch.updateData([
                "status": "approved",
                "reviewedBy": adminEmail,
                "reviewedAt": FieldValue.serverTimestamp(),
                "rejectReason": NSNull()
            ], forDocument: request.reference)
            let parentRef = db.collection("Schools").document(schoolID).collection("Parents").document(parentUid)
            batch.setData([
                "email": data["parentEmail"] as? String ?? "",
                "studentNos": FieldValue.arrayUnion([studentNo]),
                "parentName": data["parentName"] as? String ?? "",
                "parentPhone": data["parentPhone"] as? String ?? "",
                "kvkkVersion": data["kvkkVersion"] as? String ?? KvkkText.version,
                "kvkkReadAt": data["kvkkReadAt"] ?? FieldValue.serverTimestamp(),
                "approvedBy": adminEmail,
                "approvedAt": FieldValue.serverTimestamp(),
                "studentLinks": [
                    studentNo: [
                        "approvedBy": adminEmail,
                        "approvedAt": FieldValue.serverTimestamp(),
                        "requestId": request.documentID
                    ]
                ]
            ], forDocument: parentRef, merge: true)
            batch.commit { error in done(error?.localizedDescription) }
            }
        }
    }

    static func reject(request: QueryDocumentSnapshot, reason: String, done: @escaping (String?) -> Void) {
        guard let adminEmail = Auth.auth().currentUser?.email else { return done("Reddedilemedi.") }
        let trimmed = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        request.reference.updateData([
            "status": "rejected",
            "reviewedBy": adminEmail,
            "reviewedAt": FieldValue.serverTimestamp(),
            "rejectReason": trimmed.isEmpty ? NSNull() : trimmed
        ]) { error in done(error?.localizedDescription) }
    }

    static func canonicalStudentNo(requestNo: String, students: [QueryDocumentSnapshot]) -> String {
        guard let found = students.first(where: { sameStudentNo(requestNo, student: $0) }) else {
            return cleanStudentNo(requestNo)
        }
        let stored = textValue(found.data()["studentNo"])
        return stored.isEmpty ? found.documentID : stored
    }

    static func linkedParents(schoolID: String, studentNo: String, extraNo: String = "", done: @escaping ([QueryDocumentSnapshot], String?) -> Void) {
        var forms: [String] = []
        for raw in [studentNo, extraNo] {
            let no = cleanStudentNo(raw)
            let stripped = stripATP(no)
            for form in [no, stripped, stripped.isEmpty ? "" : "ATP_" + stripped] where !form.isEmpty && !forms.contains(form) {
                forms.append(form)
            }
        }
        var lookups: [Any] = []
        for form in forms {
            lookups.append(form)
            if let number = Int(form) { lookups.append(number) }
        }
        let group = DispatchGroup()
        var found: [String: QueryDocumentSnapshot] = [:]
        var firstError: String?
        for lookup in lookups {
            group.enter()
            Firestore.firestore().collection("Schools").document(schoolID)
                .collection("Parents")
                .whereField("studentNos", arrayContains: lookup)
                .getDocuments { snap, error in
                    if let error = error { firstError = error.localizedDescription }
                    snap?.documents.forEach { found[$0.documentID] = $0 }
                    group.leave()
                }
        }
        group.notify(queue: .main) {
            done(Array(found.values), firstError)
        }
    }

    static func unlink(schoolID: String, parentUid: String, studentNo: String, done: @escaping (String?) -> Void) {
        let no = cleanStudentNo(studentNo)
        var values: [Any] = [no]
        if let number = Int(no) { values.append(number) }
        Firestore.firestore().collection("Schools").document(schoolID)
            .collection("Parents").document(parentUid)
            .updateData([
                "studentNos": FieldValue.arrayRemove(values),
                FieldPath(["studentLinks", no]): FieldValue.delete()
            ]) { error in
                let unlinkError = error?.localizedDescription
                deleteMatchingRequests(schoolID: schoolID, parentUid: parentUid, studentNo: no) { deleteError in
                    done(unlinkError ?? deleteError)
                }
            }
    }

    static func sameStudentKey(_ left: String, _ right: String) -> Bool {
        let a = stripATP(cleanStudentNo(left))
        let b = stripATP(cleanStudentNo(right))
        return !a.isEmpty && a.caseInsensitiveCompare(b) == .orderedSame
    }

    static func requestMatchesStudent(_ data: [String: Any], studentNo: String) -> Bool {
        if sameStudentKey(textValue(data["studentNo"]), studentNo) { return true }
        return sameStudentKey(textValue(data["requestedStudentNo"]), studentNo)
    }

    private static func deleteMatchingRequests(schoolID: String, parentUid: String, studentNo: String, done: @escaping (String?) -> Void) {
        let collection = Firestore.firestore().collection("Schools").document(schoolID).collection("ParentRequests")
        collection.whereField("parentUid", isEqualTo: parentUid).getDocuments { snap, error in
            if let error = error {
                done(error.localizedDescription)
                return
            }
            let stripped = stripATP(studentNo)
            let ids = [
                "\(parentUid)_\(studentNo)",
                "\(parentUid)_\(stripped)",
                "\(parentUid)_ATP_\(stripped)"
            ]
            let matches = (snap?.documents ?? []).filter { doc in
                ids.contains(doc.documentID) || requestMatchesStudent(doc.data(), studentNo: studentNo)
            }
            if matches.isEmpty {
                done(nil)
                return
            }
            let batch = Firestore.firestore().batch()
            matches.forEach { batch.deleteDocument($0.reference) }
            batch.commit { commitError in
                done(commitError?.localizedDescription)
            }
        }
    }

    enum StudentMatchKind {
        case matched, mismatch, missing
    }

    struct StudentMatch {
        let kind: StudentMatchKind
        let realName: String
        let realClass: String
    }

    static func loadStudents(schoolID: String, done: @escaping ([QueryDocumentSnapshot], String?) -> Void) {
        Firestore.firestore().collection("Schools").document(schoolID)
            .collection("Students")
            .getDocuments { snap, error in
                done(snap?.documents ?? [], error?.localizedDescription)
            }
    }

    static func matchStudent(request: QueryDocumentSnapshot, students: [QueryDocumentSnapshot]) -> StudentMatch {
        let data = request.data()
        let studentNo = textValue(data["studentNo"])
        guard let found = students.first(where: { sameStudentNo(studentNo, student: $0) }) else {
            return StudentMatch(kind: .missing, realName: "", realClass: "")
        }
        let realName = textValue(found.data()["name"])
        let realClass = textValue(found.data()["studentClass"])
        let nameOk = normalizeName(textValue(data["studentName"])) == normalizeName(realName)
        let classOk = normalizeClass(textValue(data["studentClass"])) == normalizeClass(realClass)
        return StudentMatch(kind: nameOk && classOk ? .matched : .mismatch, realName: realName, realClass: realClass)
    }

    static func textValue(_ value: Any?) -> String {
        if let text = value as? String { return text.trimmingCharacters(in: .whitespacesAndNewlines) }
        if let number = value as? NSNumber { return number.stringValue }
        return ""
    }

    private static func sameStudentNo(_ requestNo: String, student: QueryDocumentSnapshot) -> Bool {
        let want = stripATP(requestNo)
        if want.isEmpty { return false }
        if stripATP(student.documentID).caseInsensitiveCompare(want) == .orderedSame { return true }
        return stripATP(textValue(student.data()["studentNo"])).caseInsensitiveCompare(want) == .orderedSame
    }

    private static func stripATP(_ value: String) -> String {
        let clean = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.uppercased().hasPrefix("ATP_") {
            return String(clean.dropFirst(4)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return clean
    }

    private static func normalizeName(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased(with: Locale(identifier: "tr_TR"))
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
    }

    private static func normalizeClass(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased(with: Locale(identifier: "tr_TR"))
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "-", with: "")
    }

    static func statusLabel(_ status: String?) -> String {
        if status == "approved" { return "Onaylandı" }
        if status == "rejected" { return "Reddedildi" }
        return "Onay bekliyor"
    }

    static func dateLabel(_ value: Any?) -> String {
        guard let stamp = value as? Timestamp else { return "" }
        let formatter = DateFormatter()
        formatter.dateFormat = "dd.MM.yyyy HH:mm"
        return formatter.string(from: stamp.dateValue())
    }
}

struct ParentRequestForm: View {
    var addStudent: Bool
    var onSubmitted: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @AppStorage("schoolID") private var savedSchool = ""
    @AppStorage("savedEmail") private var savedEmail = ""
    @AppStorage("userRole") private var userRole = "teacher"

    @State private var school = ""
    @State private var parentName = ""
    @State private var parentPhone = ""
    @State private var email = ""
    @State private var password = ""
    @State private var studentName = ""
    @State private var studentClass = ""
    @State private var classOptions: [String] = []
    @State private var studentNo = ""
    @State private var kvkkChecked = false
    @State private var showKvkk = false
    @State private var isLoading = false
    @State private var message = ""
    @State private var showAlert = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Veli Kayıt Başvurusu")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(Color(hex: "#202124"))
                Text("Başvurunuz okul yönetimi onayladıktan sonra öğrenci bilgileri açılır.")
                    .font(.system(size: 14))
                    .foregroundColor(Color(hex: "#5F6368"))

                Button("KVKK Aydınlatma Metni'ni oku") { showKvkk = true }
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Color(hex: "#1A73E8"))

                Toggle(isOn: $kvkkChecked) {
                    Text("KVKK Aydınlatma Metni'ni okudum ve anladım.")
                        .font(.system(size: 14))
                        .foregroundColor(Color(hex: "#202124"))
                }
                .toggleStyle(CheckboxToggleStyle())

                SchoolPickerField(selectedId: $school, preferredId: savedSchool, locked: addStudent) { option in
                    classOptions = option?.classes ?? []
                    studentClass = ""
                }
                field("Veli Ad Soyad", text: $parentName, contentType: .name)
                TextField("0(5XX) XXX XX XX", text: $parentPhone)
                    .keyboardType(.phonePad)
                    .textContentType(.telephoneNumber)
                    .modifier(RequestFieldStyle())
                    .onChange(of: parentPhone) { _, newValue in
                        let formatted = PhoneFormat.display(newValue)
                        if formatted != newValue { parentPhone = formatted }
                    }
                field("E-posta", text: $email, disabled: addStudent, keyboard: .emailAddress, contentType: .emailAddress)
                if !addStudent {
                    SecureField("Şifre", text: $password)
                        .textContentType(.newPassword)
                        .modifier(RequestFieldStyle())
                }
                field("Öğrenci Adı", text: $studentName, contentType: nil)
                classField
                field("Öğrenci Numarası", text: $studentNo, keyboard: .numberPad, contentType: nil)

                Button(action: submit) {
                    Text(isLoading ? "BEKLEYİN..." : "BAŞVURUYU GÖNDER")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 55)
                        .background(Color(hex: "#66BB6A"))
                        .cornerRadius(12)
                }
                .disabled(isLoading)
            }
            .padding(20)
        }
        .background(Color(hex: "#F8F9FA"))
        .preferredColorScheme(.light)
        .navigationTitle("Veli Kayıt Başvurusu")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if addStudent {
                school = savedSchool
                email = Auth.auth().currentUser?.email ?? savedEmail
            } else if school.isEmpty {
                school = savedSchool
            }
            kvkkChecked = false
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
        .overlay {
            if showKvkk {
                KvkkReaderDialog(
                    onRead: {
                        kvkkChecked = true
                        showKvkk = false
                    },
                    onClose: { showKvkk = false }
                )
            }
        }
    }

    @ViewBuilder
    private var classField: some View {
        if classOptions.isEmpty {
            TextField("Örn: 9-G veya ATP 12-A", text: $studentClass)
                .lineLimit(1)
                .textContentType(nil)
                .modifier(RequestFieldStyle())
        } else {
            Menu {
                ForEach(classOptions, id: \.self) { option in
                    Button(option) { studentClass = option }
                }
            } label: {
                HStack {
                    Text(studentClass.isEmpty ? "Sınıf Seçin" : studentClass)
                        .foregroundColor(studentClass.isEmpty ? Color(hex: "#5F6368") : Color(hex: "#202124"))
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Color(hex: "#5F6368"))
                }
                .padding(12)
                .background(Color.white)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#DADCE0"), lineWidth: 1))
                .cornerRadius(12)
            }
        }
    }

    private func field(_ title: String, text: Binding<String>, disabled: Bool = false, keyboard: UIKeyboardType = .default, contentType: UITextContentType? = nil) -> some View {
        TextField(title, text: text)
            .keyboardType(keyboard)
            .textContentType(contentType)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .disabled(disabled)
            .modifier(RequestFieldStyle())
    }

    private func submit() {
        if !kvkkChecked {
            return show("Başvuru için KVKK Aydınlatma Metni'ni okuyup onaylamanız gerekir.")
        }
        let cleanSchool = school.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "/", with: "")
        let no = ParentRequestAPI.cleanStudentNo(studentNo)
        studentClass = studentClass.trimmingCharacters(in: .whitespacesAndNewlines)
        if !PhoneFormat.isValidMobile(parentPhone) {
            return show("Lütfen geçerli bir cep telefonu girin (örn: 0(533) 919 16 00).")
        }
        parentPhone = PhoneFormat.display(parentPhone)
        if cleanSchool.isEmpty || parentName.isEmpty || parentPhone.isEmpty || email.isEmpty
            || studentName.isEmpty || studentClass.isEmpty || no.isEmpty
            || (!addStudent && password.isEmpty) {
            return show("Lütfen tüm alanları doldurun.")
        }
        isLoading = true
        if addStudent {
            send(school: cleanSchool, studentNo: no, openHome: false)
            return
        }
        Auth.auth().createUser(withEmail: email, password: password) { result, error in
            if result?.user != nil {
                send(school: cleanSchool, studentNo: no, openHome: true)
            } else if (error as NSError?)?.code == AuthErrorCode.emailAlreadyInUse.rawValue {
                Auth.auth().signIn(withEmail: email, password: password) { signed, _ in
                    guard signed != nil else { return show("Bu e-posta kayıtlı, şifre hatalı.") }
                    send(school: cleanSchool, studentNo: no, openHome: true)
                }
            } else {
                show("Hesap oluşturulamadı. E-postayı kontrol edin; şifre en az 6 karakter olmalı.")
            }
        }
    }

    private func send(school: String, studentNo: String, openHome: Bool) {
        ParentRequestAPI.submit(
            schoolID: school,
            parentName: parentName,
            parentPhone: parentPhone,
            studentName: studentName,
            studentClass: studentClass,
            studentNo: studentNo
        ) { error in
            if let error = error { return show(error) }
            isLoading = false
            if openHome {
                savedSchool = school
                savedEmail = email
                userRole = "parent"
                ParentPush.start()
                NotificationCenter.default.post(name: NSNotification.Name("ParentLoginSuccess"), object: nil)
            } else {
                onSubmitted?()
                dismiss()
            }
        }
    }

    private func show(_ text: String) {
        isLoading = false
        message = text
        showAlert = true
    }
}

struct PendingRequestsView: View {
    let schoolID: String
    var linkedStudentNos: [String] = []
    var onAddStudent: () -> Void
    var onLogout: () -> Void

    @State private var requests: [QueryDocumentSnapshot] = []
    @State private var errorText = ""

    private var visibleRequests: [QueryDocumentSnapshot] {
        requests.filter { doc in
            let status = doc.data()["status"] as? String ?? ""
            if status == "approved" {
                let studentNo = ParentRequestAPI.textValue(doc.data()["studentNo"])
                let requested = ParentRequestAPI.textValue(doc.data()["requestedStudentNo"])
                let key = studentNo.isEmpty ? requested : studentNo
                return linkedStudentNos.contains { ParentRequestAPI.sameStudentKey($0, key) }
            }
            return status == "pending" || status == "rejected"
        }
    }

    private var hasPending: Bool {
        visibleRequests.contains { ($0.data()["status"] as? String) == "pending" }
    }

    private var hasRejected: Bool {
        visibleRequests.contains { ($0.data()["status"] as? String) == "rejected" }
    }

    private var heading: String {
        if hasPending { return "Başvurunuz onay bekliyor" }
        if hasRejected { return "Başvurunuz onaylanmadı" }
        return "Bağlı öğrenciniz yok"
    }

    private var subtitle: String {
        if hasPending { return "Okul yönetimi onaylayana kadar öğrenci bilgileri gösterilmez." }
        if hasRejected { return "Bilgilerinizi kontrol edip yeni başvuru gönderebilirsiniz." }
        return "Yeni bir öğrenci için başvuru gönderebilirsiniz."
    }

    private var iconName: String {
        if hasPending { return "clock.fill" }
        if hasRejected { return "exclamationmark.circle.fill" }
        return "person.fill"
    }

    private var iconTint: Color {
        if hasPending { return Color(hex: "#D97706") }
        if hasRejected { return Color(hex: "#DC2626") }
        return Color(hex: "#16A34A")
    }

    private var iconBackground: Color {
        if hasPending { return Color(hex: "#FEF3C7") }
        if hasRejected { return Color(hex: "#FEE2E2") }
        return Color(hex: "#DCFCE7")
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(iconBackground)
                        .frame(width: 56, height: 56)
                    Image(systemName: iconName)
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundColor(iconTint)
                }
                .padding(.top, 4)

                Text(heading)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(Color(hex: "#202124"))
                    .multilineTextAlignment(.center)
                Text(subtitle)
                    .font(.system(size: 14))
                    .foregroundColor(Color(hex: "#5F6368"))
                    .multilineTextAlignment(.center)

                if !errorText.isEmpty {
                    Text(errorText)
                        .foregroundColor(Color(hex: "#DC2626"))
                        .multilineTextAlignment(.center)
                } else {
                    ForEach(visibleRequests, id: \.documentID) { doc in
                        requestCard(doc)
                    }
                }

                Button(action: onAddStudent) {
                    HStack(spacing: 8) {
                        Image(systemName: "plus")
                        Text(hasPending ? "Başka Öğrenci Başvurusu" : "Öğrenci Başvurusu Yap")
                    }
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Color(hex: "#66BB6A"))
                    .cornerRadius(12)
                }
                .buttonStyle(.plain)

                Button(action: load) {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.clockwise")
                        Text("Durumu Yenile")
                    }
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Color(hex: "#334155"))
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(Color(hex: "#F1F5F9"))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#CBD5E1"), lineWidth: 1.5))
                    .cornerRadius(12)
                }
                .buttonStyle(.plain)

                Button(action: onLogout) {
                    Text("Çıkış Yap")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(Color(hex: "#DC2626"))
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(Color(hex: "#FEF2F2"))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#FCA5A5"), lineWidth: 1))
                        .cornerRadius(12)
                }
                .buttonStyle(.plain)
            }
            .padding(22)
            .frame(maxWidth: .infinity)
            .background(Color.white)
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color(hex: "#E5E7EB"), lineWidth: 1))
            .cornerRadius(18)
            .shadow(color: Color.black.opacity(0.04), radius: 8, y: 2)
            .padding(20)
        }
        .background(Color(hex: "#F5F7FA"))
        .onAppear {
            ParentPush.start()
            load()
        }
    }

    private func requestCard(_ doc: QueryDocumentSnapshot) -> some View {
        let data = doc.data()
        let rejected = (data["status"] as? String) == "rejected"
        let reason = data["rejectReason"] as? String ?? ""
        return VStack(alignment: .leading, spacing: 6) {
            Text(ParentRequestAPI.textValue(data["studentName"]))
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(Color(hex: "#202124"))
            Text("\(ParentRequestAPI.textValue(data["studentClass"]))  ·  No: \(ParentRequestAPI.textValue(data["studentNo"]))")
                .font(.system(size: 13))
                .foregroundColor(Color(hex: "#5F6368"))
            Text(rejected ? "Reddedildi" : "Onay bekleniyor")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(rejected ? Color(hex: "#DC2626") : Color(hex: "#D97706"))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(rejected ? Color(hex: "#FEE2E2") : Color(hex: "#FEF3C7"))
                .cornerRadius(10)
            if rejected, !reason.isEmpty {
                Text(reason)
                    .font(.system(size: 13))
                    .foregroundColor(Color(hex: "#DC2626"))
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(hex: "#F8FAFC"))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#E5E7EB"), lineWidth: 1))
        .cornerRadius(12)
    }

    private func load() {
        ParentRequestAPI.loadMine(schoolID: schoolID) { docs, error in
            requests = docs
            errorText = error ?? ""
        }
    }
}

struct ParentRequestsAdminView: View {
    @State private var requests: [QueryDocumentSnapshot] = []
    @State private var students: [QueryDocumentSnapshot] = []
    @State private var studentsLoaded = false
    @State private var errorText = ""
    @State private var rejectTarget: QueryDocumentSnapshot?
    @State private var rejectReason = ""
    @State private var approveTarget: QueryDocumentSnapshot?
    @State private var approveMessage = ""
    @State private var alertText = ""
    @State private var showAlert = false
    @State private var showApprove = false

    private var schoolID: String { UserDefaults.standard.string(forKey: "schoolID") ?? "" }

    var body: some View {
        Group {
            if !errorText.isEmpty {
                emptyState(errorText)
            } else if requests.isEmpty {
                emptyState("Bekleyen veli başvurusu yok.")
            } else {
                ScrollView {
                    VStack(spacing: 12) {
                        ForEach(requests, id: \.documentID) { doc in
                            requestRow(doc)
                        }
                    }
                    .padding(16)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(hex: "#F5F7FA"))
        .navigationTitle("Veli Başvuruları")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.white, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Veli Başvuruları")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(Color(hex: "#1F2937"))
            }
        }
        .preferredColorScheme(.light)
        .onAppear(perform: load)
        .overlay {
            if rejectTarget != nil {
                AppCardDialog(
                    tone: .destructive,
                    title: "Başvuru reddedilsin mi?",
                    message: "İsteğe bağlı gerekçe yazabilirsiniz.",
                    primaryTitle: "Reddet",
                    secondaryTitle: "Vazgeç",
                    showsText: true,
                    textPlaceholder: "İsteğe bağlı gerekçe",
                    password: .constant(""),
                    textValue: $rejectReason,
                    onPrimary: {
                        guard let target = rejectTarget else { return }
                        ParentRequestAPI.reject(request: target, reason: rejectReason) { error in
                            if let error = error { alertText = error; showAlert = true }
                            else { load() }
                        }
                        rejectTarget = nil
                    },
                    onSecondary: { rejectTarget = nil }
                )
            } else if showApprove {
                AppCardDialog(
                    tone: .warning,
                    title: "Başvuru onaylansın mı?",
                    message: approveMessage,
                    primaryTitle: "Onayla",
                    secondaryTitle: "Vazgeç",
                    password: .constant(""),
                    textValue: .constant(""),
                    onPrimary: {
                        guard let target = approveTarget else { return }
                        ParentRequestAPI.approve(schoolID: schoolID, request: target) { error in
                            if let error = error { alertText = error; showAlert = true }
                            else { load() }
                        }
                        approveTarget = nil
                        showApprove = false
                    },
                    onSecondary: {
                        approveTarget = nil
                        showApprove = false
                    }
                )
            } else if showAlert {
                AppCardDialog(
                    tone: .info,
                    title: "Uyarı",
                    message: alertText,
                    password: .constant(""),
                    textValue: .constant(""),
                    onPrimary: { showAlert = false }
                )
            }
        }
    }

    private func emptyState(_ text: String) -> some View {
        VStack {
            Spacer()
            VStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(Color(hex: "#DCFCE7"))
                        .frame(width: 56, height: 56)
                    Image(systemName: "checkmark")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundColor(Color(hex: "#16A34A"))
                }
                Text(text)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(Color(hex: "#1F2937"))
                    .multilineTextAlignment(.center)
            }
            .padding(22)
            .frame(maxWidth: .infinity)
            .background(Color.white)
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color(hex: "#E5E7EB"), lineWidth: 1))
            .cornerRadius(18)
            .padding(.horizontal, 20)
            Spacer()
        }
    }

    private func requestRow(_ doc: QueryDocumentSnapshot) -> some View {
        let data = doc.data()
        let phone = ParentRequestAPI.textValue(data["parentPhone"])
        let shownPhone = PhoneFormat.display(phone)
        let match = studentsLoaded ? ParentRequestAPI.matchStudent(request: doc, students: students) : nil
        let missing = match?.kind == .missing
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                Text(ParentRequestAPI.textValue(data["parentName"]))
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(Color(hex: "#1F2937"))
                    .lineLimit(1)
                Spacer(minLength: 8)
                if let match = match {
                    matchBadge(match)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Image(systemName: "person.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Color(hex: "#334155"))
                    Text("\(ParentRequestAPI.textValue(data["studentName"]))  •  \(ParentRequestAPI.textValue(data["studentClass"]))  •  No: \(ParentRequestAPI.textValue(data["studentNo"]))")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Color(hex: "#1F2937"))
                }
                if let match = match, match.kind != .matched {
                    Text(match.kind == .mismatch
                         ? "Sistemde: \(match.realName) (\(match.realClass))"
                         : "Bu numarada kayıtlı öğrenci bulunamadı.")
                        .font(.system(size: 13))
                        .foregroundColor(match.kind == .mismatch ? Color(hex: "#B45309") : Color(hex: "#B91C1C"))
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(hex: "#F8FAFC"))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(hex: "#E2E8F0"), lineWidth: 1))
            .cornerRadius(10)

            detailRow(icon: "phone.fill", text: shownPhone.isEmpty ? phone : shownPhone, color: "#334155")
            detailRow(icon: "envelope.fill", text: ParentRequestAPI.textValue(data["parentEmail"]), color: "#334155")
            detailRow(icon: "clock", text: ParentRequestAPI.dateLabel(data["createdAt"]), color: "#64748B", size: 13)

            HStack(spacing: 10) {
                actionButton("Ara", icon: "phone.fill", foreground: "#2563EB", background: "#EFF6FF", height: 40) {
                    open("tel:\(PhoneFormat.digits(phone))")
                }
                actionButton("WhatsApp", icon: "message.fill", foreground: "#15803D", background: "#ECFDF5", height: 40) {
                    openWhatsApp(phone, request: doc, match: match)
                }
            }

            HStack(spacing: 10) {
                Button(action: { approve(doc) }) {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark")
                        Text("Onayla")
                    }
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(missing ? Color(hex: "#CBD5E1") : Color(hex: "#66BB6A"))
                    .cornerRadius(10)
                }
                .buttonStyle(.plain)
                .disabled(missing)

                Button(action: {
                    rejectReason = ""
                    rejectTarget = doc
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "xmark")
                        Text("Reddet")
                    }
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Color(hex: "#DC2626"))
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(Color(hex: "#FEF2F2"))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(hex: "#DC2626"), lineWidth: 1))
                    .cornerRadius(10)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(Color.white)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color(hex: "#E5E7EB"), lineWidth: 1))
        .cornerRadius(16)
        .shadow(color: Color.black.opacity(0.04), radius: 6, y: 2)
    }

    private func detailRow(icon: String, text: String, color: String, size: CGFloat = 14) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 13))
                .foregroundColor(Color(hex: "#64748B"))
                .frame(width: 16)
            Text(text)
                .font(.system(size: size))
                .foregroundColor(Color(hex: color))
                .lineLimit(1)
        }
    }

    private func actionButton(_ title: String, icon: String, foreground: String, background: String, height: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                Text(title)
            }
            .font(.system(size: 14, weight: .bold))
            .foregroundColor(Color(hex: foreground))
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(Color(hex: background))
            .cornerRadius(10)
        }
        .buttonStyle(.plain)
    }

    private func matchBadge(_ match: ParentRequestAPI.StudentMatch) -> some View {
        let title: String
        let foreground: String
        let background: String
        switch match.kind {
        case .matched:
            title = "Eşleşti"
            foreground = "#15803D"
            background = "#DCFCE7"
        case .mismatch:
            title = "Uyuşmazlık"
            foreground = "#B45309"
            background = "#FEF3C7"
        case .missing:
            title = "Öğrenci Bulunamadı"
            foreground = "#B91C1C"
            background = "#FEE2E2"
        }
        return Text(title)
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(Color(hex: foreground))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Color(hex: background))
            .cornerRadius(999)
    }

    private func load() {
        ParentRequestAPI.loadPending(schoolID: schoolID) { docs, error in
            requests = docs
            errorText = error ?? ""
            ParentRequestAPI.loadStudents(schoolID: schoolID) { studentDocs, studentError in
                students = studentDocs
                studentsLoaded = studentError == nil
            }
        }
    }

    private func approve(_ doc: QueryDocumentSnapshot) {
        if !studentsLoaded {
            alertText = "Öğrenci kayıtları yüklenemedi. Onaylamadan önce tekrar deneyin."
            showAlert = true
            return
        }
        let match = ParentRequestAPI.matchStudent(request: doc, students: students)
        if match.kind == .missing {
            alertText = "Bu numarada kayıtlı öğrenci bulunamadı. Başvuruyu reddedebilirsiniz."
            showAlert = true
            return
        }
        let data = doc.data()
        if match.kind == .mismatch {
            approveMessage = "Başvurudaki bilgi sistemdeki kayıtla uyuşmuyor.\n\nSistemde: \(match.realName) (\(match.realClass))\nBaşvuruda: \(ParentRequestAPI.textValue(data["studentName"])) (\(ParentRequestAPI.textValue(data["studentClass"])))\n\nYine de onaylamak istiyor musunuz?"
        } else {
            approveMessage = "\(ParentRequestAPI.textValue(data["parentName"])) / \(ParentRequestAPI.textValue(data["studentName"]))"
        }
        approveTarget = doc
        showApprove = true
    }

    private func open(_ url: String) {
        guard let link = URL(string: url) else { return }
        UIApplication.shared.open(link)
    }

    private func openWhatsApp(_ phone: String, request: QueryDocumentSnapshot, match: ParentRequestAPI.StudentMatch?) {
        let digits = PhoneFormat.whatsappDigits(phone)
        if digits.isEmpty { return }
        let data = request.data()
        let studentName = (match?.realName.isEmpty == false) ? (match?.realName ?? "") : ParentRequestAPI.textValue(data["studentName"])
        let studentNo = ParentRequestAPI.textValue(data["studentNo"])
        let message = "Merhaba, eDavranış uygulaması için \(studentName) (\(studentNo)) adına veli kayıt başvurusu geldi. Bu başvuruyu siz mi yaptınız? Lütfen yalnızca *EVET* veya *HAYIR* yazarak yanıt veriniz."
        var components = URLComponents(string: "https://wa.me/\(digits)")
        components?.queryItems = [URLQueryItem(name: "text", value: message)]
        if let url = components?.url {
            UIApplication.shared.open(url)
        }
    }
}

struct LinkedParentsAdminButton: View {
    let studentNo: String
    @State private var parents: [QueryDocumentSnapshot] = []
    @State private var showSheet = false

    private var isAdmin: Bool {
        let email = Auth.auth().currentUser?.email?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        return email == "bilisim@bilisim.com"
    }
    private var schoolID: String { UserDefaults.standard.string(forKey: "schoolID") ?? "" }

    var body: some View {
        if isAdmin {
            Button {
                showSheet = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "person.2.fill")
                        .font(.system(size: 13, weight: .semibold))
                    Text("Bağlı Veliler (\(parents.count))")
                        .font(.system(size: 14, weight: .semibold))
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundColor(Color(hex: "#202124"))
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity)
                .frame(height: 38)
                .background(Color(hex: "#F8F9FA"))
                .overlay(
                    RoundedRectangle(cornerRadius: 19)
                        .stroke(Color(hex: "#DADCE0"), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 19))
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
            .frame(maxWidth: .infinity)
            .onAppear(perform: load)
            .sheet(isPresented: $showSheet, onDismiss: load) {
                LinkedParentsSheet(studentNo: studentNo, parents: $parents)
            }
        }
    }

    private func load() {
        guard isAdmin else { return }
        ParentRequestAPI.linkedParents(schoolID: schoolID, studentNo: studentNo) { docs, _ in
            parents = docs
        }
    }
}

private struct LinkedParentsSheet: View {
    let studentNo: String
    @Binding var parents: [QueryDocumentSnapshot]
    @Environment(\.dismiss) private var dismiss
    @State private var errorText = ""
    @State private var pendingUnlink: QueryDocumentSnapshot?
    @State private var alertText = ""
    @State private var showAlert = false

    private var schoolID: String { UserDefaults.standard.string(forKey: "schoolID") ?? "" }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if !errorText.isEmpty {
                        Text(errorText).foregroundColor(Color(hex: "#D93025"))
                    } else if parents.isEmpty {
                        Text("Bu öğrenciye bağlı veli yok.")
                            .foregroundColor(Color(hex: "#5F6368"))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 8)
                    } else {
                        ForEach(parents, id: \.documentID) { doc in
                            parentCard(doc)
                        }
                    }
                }
                .padding(20)
            }
            .background(Color(hex: "#F8F9FA"))
            .navigationTitle("Bağlı Veliler")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                }
            }
            .onAppear(perform: load)
            .overlay {
                if pendingUnlink != nil {
                    AppCardDialog(
                        tone: .destructive,
                        title: "Veli kaldırılsın mı?",
                        message: "Bu veli öğrenciden kaldırılacak.",
                        primaryTitle: "Kaldır",
                        secondaryTitle: "Vazgeç",
                        password: .constant(""),
                        textValue: .constant(""),
                        onPrimary: {
                            guard let target = pendingUnlink else { return }
                            ParentRequestAPI.unlink(schoolID: schoolID, parentUid: target.documentID, studentNo: studentNo) { error in
                                if let error = error {
                                    alertText = error
                                    showAlert = true
                                } else {
                                    load()
                                }
                            }
                            pendingUnlink = nil
                        },
                        onSecondary: { pendingUnlink = nil }
                    )
                } else if showAlert {
                    AppCardDialog(
                        tone: .info,
                        title: "Uyarı",
                        message: alertText,
                        password: .constant(""),
                        textValue: .constant(""),
                        onPrimary: { showAlert = false }
                    )
                }
            }
        }
        .preferredColorScheme(.light)
    }

    private func parentCard(_ doc: QueryDocumentSnapshot) -> some View {
        let data = doc.data()
        let name = (data["parentName"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let phone = (data["parentPhone"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let email = (data["email"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let approvedBy = (data["approvedBy"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let approvedAt = ParentRequestAPI.dateLabel(data["approvedAt"])
        return VStack(alignment: .leading, spacing: 4) {
            if !name.isEmpty {
                Text(name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(Color(hex: "#202124"))
            }
            if !phone.isEmpty {
                Text(phone).foregroundColor(Color(hex: "#202124"))
            }
            if !email.isEmpty {
                Text(email).foregroundColor(Color(hex: "#5F6368"))
            }
            Text("Onaylayan: \(approvedBy.isEmpty ? "-" : approvedBy)\(approvedAt.isEmpty ? "" : " · \(approvedAt)")")
                .font(.system(size: 12))
                .foregroundColor(Color(hex: "#5F6368"))
            Button("Kaldır") { pendingUnlink = doc }
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(Color(hex: "#D93025"))
                .buttonStyle(.plain)
                .padding(.top, 4)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#DADCE0"), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func load() {
        ParentRequestAPI.linkedParents(schoolID: schoolID, studentNo: studentNo) { docs, error in
            parents = docs
            errorText = error ?? ""
        }
    }
}

private struct RequestFieldStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(12)
            .background(Color.white)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#DADCE0"), lineWidth: 1))
            .cornerRadius(12)
    }
}

private struct CheckboxToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: configuration.isOn ? "checkmark.square.fill" : "square")
                    .foregroundColor(Color(hex: "#66BB6A"))
                configuration.label
            }
        }
        .buttonStyle(.plain)
    }
}
