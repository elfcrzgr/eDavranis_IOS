import Foundation
import FirebaseFirestore
import FirebaseAuth
import Combine

// MARK: - ÖĞRENCİ DETAY İŞ MANTIĞI
class StudentDetailViewModel: ObservableObject {
    // UI'ı tetikleyen yayıncılar
    @Published var historyList: [BehaviorRecord] = []
    @Published var currentStudent: Student?
    
    private var db = Firestore.firestore()
    private var historyListener: ListenerRegistration?
    private var studentListener: ListenerRegistration?
    
    /// Veritabanı dinleyicilerini başlatır
    func startListening(studentNo: String) {
        let schoolID = UserDefaults.standard.string(forKey: "schoolID") ?? ""
        guard !schoolID.isEmpty && !studentNo.isEmpty else { return }
        
        // 1. Geçmiş Davranışları Dinle (Tarihe göre sıralı)
        historyListener = db.collection("Schools").document(schoolID).collection("Behaviors")
            .whereField("studentNo", isEqualTo: studentNo)
            .addSnapshotListener { [weak self] snapshot, error in
                guard let self = self, let documents = snapshot?.documents else { return }
                
                let records = documents.compactMap { doc -> BehaviorRecord? in
                    var r = try? doc.data(as: BehaviorRecord.self)
                    r?.id = doc.documentID // ID eşlemesi
                    return r
                }.sorted { ($0.timestamp ?? 0) > ($1.timestamp ?? 0) }
                
                // UI güncellemeleri ana thread'de yapılmalı
                DispatchQueue.main.async {
                    self.historyList = records
                }
            }
        
        // 2. Öğrenci İstatistiklerini (Puanlar vb.) Dinle
        studentListener = db.collection("Schools").document(schoolID).collection("Students").document(studentNo)
            .addSnapshotListener { [weak self] snapshot, error in
                guard let self = self, let document = snapshot, document.exists else { return }
                
                DispatchQueue.main.async {
                    self.currentStudent = try? document.data(as: Student.self)
                }
            }
    }
    
    /// Yeni kayıt veya Güncelleme ayrımını yapan akıllı fonksiyon
    func updateOrSave(record: BehaviorRecord?, student: Student, category: String, behaviors: [String], completion: @escaping () -> Void) {
        if let existingRecord = record {
            updateBehavior(record: existingRecord, student: student, category: category, behaviors: behaviors, completion: completion)
        } else {
            saveBehavior(student: student, category: category, behaviors: behaviors, completion: completion)
        }
    }
    
    /// Yeni davranış kaydı oluşturur
    func saveBehavior(student: Student, category: String, behaviors: [String], completion: @escaping () -> Void) {
        guard let email = Auth.auth().currentUser?.email else { completion(); return }
        let schoolID = UserDefaults.standard.string(forKey: "schoolID") ?? ""
        
        // Kaydeden öğretmenin ismini alalım
        db.collection("Schools").document(schoolID).collection("Teachers").document(email).getDocument { [weak self] doc, _ in
            let teacherName = doc?.data()?["name"] as? String ?? email
            
            var record = BehaviorRecord()
            record.studentNo = student.studentNo
            record.studentName = student.name
            record.category = category
            record.behaviors = behaviors
            record.timestamp = Int64(Date().timeIntervalSince1970 * 1000)
            record.teacherEmail = email
            record.teacherName = teacherName
            
            do {
                _ = try self?.db.collection("Schools").document(schoolID).collection("Behaviors").addDocument(from: record) { _ in
                    self?.recalculateAndSyncStudent(studentNo: student.studentNo ?? "")
                    completion()
                }
            } catch {
                print("Kayıt hatası: \(error)")
                completion()
            }
        }
    }
    
    /// Mevcut bir kaydı günceller
    func updateBehavior(record: BehaviorRecord, student: Student, category: String, behaviors: [String], completion: @escaping () -> Void) {
        guard let id = record.id else { completion(); return }
        let schoolID = UserDefaults.standard.string(forKey: "schoolID") ?? ""
        
        db.collection("Schools").document(schoolID).collection("Behaviors").document(id).updateData([
            "category": category,
            "behaviors": behaviors
        ]) { [weak self] error in
            self?.recalculateAndSyncStudent(studentNo: student.studentNo ?? "")
            completion()
        }
    }
    
    /// Davranış kaydını siler
    func deleteRecord(record: BehaviorRecord, studentNo: String) {
        guard let id = record.id else { return }
        let schoolID = UserDefaults.standard.string(forKey: "schoolID") ?? ""
        
        db.collection("Schools").document(schoolID).collection("Behaviors").document(id).delete { [weak self] _ in
            self?.recalculateAndSyncStudent(studentNo: studentNo)
        }
    }
    
    /// Tüm kayıtları tarayıp öğrencinin ana tablosundaki puanları ve nedenleri senkronize eder
    private func recalculateAndSyncStudent(studentNo: String) {
        let schoolID = UserDefaults.standard.string(forKey: "schoolID") ?? ""
        
        db.collection("Schools").document(schoolID).collection("Behaviors")
            .whereField("studentNo", isEqualTo: studentNo)
            .getDocuments { [weak self] snapshot, error in
                guard let documents = snapshot?.documents else { return }
                
                var pCount = 0
                var nCount = 0
                var nReasons: [String: Int] = [:]
                
                for doc in documents {
                    if let record = try? doc.data(as: BehaviorRecord.self) {
                        let count = record.behaviors?.count ?? 0
                        if record.category == "Olumlu" {
                            pCount += count
                        } else {
                            nCount += count
                            record.behaviors?.forEach { b in
                                nReasons[b, default: 0] += 1
                            }
                        }
                    }
                }
                
                self?.db.collection("Schools").document(schoolID).collection("Students").document(studentNo)
                    .updateData([
                        "positiveCount": pCount,
                        "negativeCount": nCount,
                        "negativeReasons": nReasons
                    ])
            }
    }
    
    deinit {
        historyListener?.remove()
        studentListener?.remove()
    }
}
