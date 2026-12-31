import SwiftUI

struct AuthBackdrop: View {
    var watermarkOpacity: Double = 0.055

    var body: some View {
        GeometryReader { geo in
            ZStack {
                LinearGradient(
                    colors: [Color.white, Color(hex: "#F1F3F6")],
                    startPoint: .top,
                    endPoint: .bottom
                )

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color(hex: "#66BB6A").opacity(0.08), Color(hex: "#66BB6A").opacity(0)],
                            center: .center,
                            startRadius: 10,
                            endRadius: 150
                        )
                    )
                    .frame(width: 280, height: 280)
                    .position(x: 50, y: 70)

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color(hex: "#66BB6A").opacity(0.08), Color(hex: "#66BB6A").opacity(0)],
                            center: .center,
                            startRadius: 10,
                            endRadius: 160
                        )
                    )
                    .frame(width: 300, height: 300)
                    .position(x: geo.size.width - 50, y: geo.size.height - 70)

                if UIImage(named: "edavranis_logo") != nil {
                    Image("edavranis_logo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 300, height: 300)
                        .saturation(0)
                        .opacity(watermarkOpacity)
                        .rotationEffect(.degrees(-14))
                        .position(x: geo.size.width / 2, y: geo.size.height / 2 + 72)
                }
            }
        }
        .allowsHitTesting(false)
        .ignoresSafeArea()
    }
}
