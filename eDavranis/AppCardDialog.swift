import SwiftUI

enum AppCardTone {
    case success, warning, destructive, info

    var icon: String {
        switch self {
        case .success: return "checkmark"
        case .warning: return "exclamationmark"
        case .destructive: return "trash"
        case .info: return "info"
        }
    }

    var tint: Color {
        switch self {
        case .success: return Color(hex: "#16A34A")
        case .warning: return Color(hex: "#D97706")
        case .destructive: return Color(hex: "#DC2626")
        case .info: return Color(hex: "#2563EB")
        }
    }

    var badge: Color {
        switch self {
        case .success: return Color(hex: "#DCFCE7")
        case .warning: return Color(hex: "#FEF3C7")
        case .destructive: return Color(hex: "#FEE2E2")
        case .info: return Color(hex: "#DBEAFE")
        }
    }
}

struct AppCardDialog: View {
    let tone: AppCardTone
    let title: String
    let message: String
    var primaryTitle: String = "Tamam"
    var secondaryTitle: String? = nil
    var showsPassword: Bool = false
    var showsText: Bool = false
    var textPlaceholder: String = ""
    @Binding var password: String
    @Binding var textValue: String
    var errorText: String = ""
    var onPrimary: () -> Void
    var onSecondary: (() -> Void)? = nil

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black.opacity(0.35)
                    .ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 0) {
                        Spacer(minLength: 24)
                        dialogCard
                        Spacer(minLength: 24)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: geo.size.height)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .preferredColorScheme(.light)
    }

    private var dialogCard: some View {
        VStack(spacing: 12) {
                    ZStack {
                        Circle().fill(tone.badge).frame(width: 56, height: 56)
                        Image(systemName: tone.icon)
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(tone.tint)
                    }
                    Text(title)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(Color(hex: "#202124"))
                        .multilineTextAlignment(.center)
                    if !message.isEmpty {
                        Text(message)
                            .font(.system(size: 14))
                            .foregroundColor(Color(hex: "#5F6368"))
                            .multilineTextAlignment(.center)
                    }
                    if showsPassword {
                        SecureField("Şifre", text: $password)
                            .padding(12)
                            .background(Color(hex: "#F8FAFC"))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#E5E7EB"), lineWidth: 1))
                            .cornerRadius(12)
                    }
                    if showsText {
                        TextField(textPlaceholder, text: $textValue)
                            .padding(12)
                            .background(Color(hex: "#F8FAFC"))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#E5E7EB"), lineWidth: 1))
                            .cornerRadius(12)
                    }
                    if !errorText.isEmpty {
                        Text(errorText)
                            .font(.system(size: 13))
                            .foregroundColor(Color(hex: "#DC2626"))
                            .multilineTextAlignment(.center)
                    }
                    Button(action: onPrimary) {
                        Text(primaryTitle)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(tone == .destructive ? Color(hex: "#DC2626") : Color(hex: "#66BB6A"))
                            .cornerRadius(12)
                    }
                    .buttonStyle(.plain)
                    if let secondaryTitle = secondaryTitle {
                        Button(action: { onSecondary?() }) {
                            Text(secondaryTitle)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(Color(hex: "#334155"))
                                .frame(maxWidth: .infinity)
                                .frame(height: 46)
                                .background(Color(hex: "#F1F5F9"))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#CBD5E1"), lineWidth: 1.5))
                                .cornerRadius(12)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(22)
                .background(Color.white)
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color(hex: "#E5E7EB"), lineWidth: 1))
                .cornerRadius(18)
                .padding(.horizontal, 24)
    }
}
