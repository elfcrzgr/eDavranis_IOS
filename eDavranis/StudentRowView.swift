import SwiftUI

struct StudentRowView: View {
    var student: Student
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                // 1. Öğrenci Adı
                Text(student.name ?? "İsimsiz")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Color(hex: "#202124"))
                
                // 2. Bölüm (İsmin Altında)
                if let bolum = student.bolum, !bolum.isEmpty {
                    Text(bolum)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.gray)
                }
                
                // 3. Sınıf ve No
                Text("\(student.studentClass ?? "-") No: \(student.studentNo ?? "-")")
                    .font(.system(size: 13))
                    .foregroundColor(.gray)
            }
            
            Spacer()
            
            // Olumlu / Olumsuz Rozetleri
            HStack(spacing: 6) {
                Text("+\(student.positiveCount)")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(Color(hex: "#1E8E3E"))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(hex: "#E6F4EA"))
                    .cornerRadius(8)
                
                Text("-\(student.negativeCount)")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(Color(hex: "#D93025"))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(hex: "#FCE8E6"))
                    .cornerRadius(8)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(
            // Cinsiyete göre arka plan rengi
            (student.gender?.uppercased() == "K") ? Color(hex: "#FCE4EC") : Color(hex: "#E3F2FD")
        )
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color(hex: "#E0E0E0"), lineWidth: 1)
        )
    }
}
