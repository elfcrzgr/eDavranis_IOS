import Foundation
import FirebaseFirestore

struct BehaviorRecord: Identifiable, Codable {
    @DocumentID var id: String?
    var studentNo: String?
    var studentName: String?
    var category: String?
    var behaviors: [String]?
    var imageUrl: String?
    var timestamp: Int64?
    var teacherName: String?
    var teacherEmail: String?
    
    // Tarihi formatlamak için yardımcı bir özellik
    var formattedDate: String {
        guard let timestamp = timestamp else { return "" }
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp) / 1000.0)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "tr_TR")
        formatter.dateFormat = "dd MMMM yyyy, HH:mm"
        return formatter.string(from: date)
    }
}
