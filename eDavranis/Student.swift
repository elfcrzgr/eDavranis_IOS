import Foundation
import FirebaseFirestore

// --- 1. SINIF YÖNETİM MODELİ ---
struct SchoolClass: Identifiable, Codable {
    var id = UUID()
    var className: String
    var students: [Student]
}

// --- 2. GÜVENLİ HİBRİT ÖĞRENCİ MODELİ ---
struct Student: Identifiable, Codable {
    @DocumentID var id: String?
    var name: String?
    var studentNo: String?
    var studentClass: String?
    var bolum: String?          // <-- Firebase'den gelen bölüm alanı
    var gender: String?
    var photoUrl: String?
    
    var positiveCount: Int = 0
    var negativeCount: Int = 0
    var negativeReasons: [String: Int]?
    
    enum CodingKeys: String, CodingKey {
        case id, name, studentNo, studentClass, bolum, gender, photoUrl
        case positiveCount, negativeCount, negativeReasons
    }
    
    init(
        id: String? = nil,
        name: String?,
        studentNo: String?,
        studentClass: String?,
        bolum: String? = nil,
        gender: String?,
        photoUrl: String?,
        positiveCount: Int = 0,
        negativeCount: Int = 0,
        negativeReasons: [String: Int]? = nil
    ) {
        self.id = id
        self.name = name
        self.studentNo = studentNo
        self.studentClass = studentClass
        self.bolum = bolum
        self.gender = gender
        self.photoUrl = photoUrl
        self.positiveCount = positiveCount
        self.negativeCount = negativeCount
        self.negativeReasons = negativeReasons
    }
}
