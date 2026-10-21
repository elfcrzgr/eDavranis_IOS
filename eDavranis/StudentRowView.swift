import SwiftUI

struct StudentRowView: View {
    var student: Student
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(student.name ?? "İsimsiz")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Color(hex: "#202124"))
                
                Text("\(student.studentClass ?? "-") • No: \(student.studentNo ?? "-")")
                    .font(.system(size: 13))
                    .foregroundColor(.gray)
            }
            
            Spacer()
            
            // Olumlu / Olumsuz Badge'leri
            HStack {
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
        .padding(.vertical, 16)
        .background(
            // Cinsiyete göre arka plan rengi
            (student.gender == "K" || student.gender == "k") ? Color(hex: "#FCE4EC") : Color(hex: "#E3F2FD")
        )
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color(hex: "#E0E0E0"), lineWidth: 1)
        )
    }
}



