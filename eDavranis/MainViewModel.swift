import Foundation
import FirebaseFirestore
import SwiftUI
import Combine

class MainViewModel: ObservableObject {
    @Published var students: [Student] = []
    
    private var db = Firestore.firestore()
    private var listenerRegistration: ListenerRegistration?
    
    func fetchStudents() {
        let schoolID = UserDefaults.standard.string(forKey: "schoolID") ?? ""
        
        // Eğer giriş yapılmamışsa veya SchoolID boşsa listeyi temizle ve çık
        if schoolID.isEmpty {
            print("HATA: Okul ID bulunamadı. Öğrenci listesi çekilemiyor.")
            self.students = []
            return
        }
        
        // --- SADECE BULUT / DEMO MODU (Firebase) ---
        print("Kurumsal mod aktif, Firebase dinleniyor. Okul ID: \(schoolID)")
        startListeningFirebase(schoolID: schoolID)
    }
    
    private func startListeningFirebase(schoolID: String) {
        listenerRegistration?.remove() // Eski dinleyiciyi temizle
        
        listenerRegistration = db.collection("Schools").document(schoolID).collection("Students")
            .addSnapshotListener { [weak self] querySnapshot, error in
                guard let documents = querySnapshot?.documents else {
                    print("Firebase'den belge çekilemedi veya boş. Hata: \(String(describing: error))")
                    return
                }
                
                print("Firebase'den Çekilen Toplam Belge Sayısı: \(documents.count)")
                
                self?.students = documents.compactMap { doc in
                    do {
                        return try doc.data(as: Student.self)
                    } catch {
                        // Eğer sadece 1 kayıt gelme sorunu devam ediyorsa, bu satır sana hangi öğrencilerin "Decode" (Çeviri) hatasına takıldığını söyleyecek.
                        print("DECODE HATASI (Öğrenci ID: \(doc.documentID)): \(error)")
                        return nil
                    }
                }
            }
    }
    
    deinit {
        listenerRegistration?.remove()
    }
}
