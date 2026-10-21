import SwiftUI

struct LaunchExperience: View {
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var animated = false
    @State private var rotating = false

    var body: some View {
        ZStack {
            OyakonBackdrop()
            Circle()
                .fill(OyakonTheme.cyan.opacity(0.13))
                .frame(width: 300, height: 300)
                .blur(radius: 62)
                .offset(x: 80, y: -85)

            VStack(spacing: 18) {
                Spacer()

                ZStack {
                    Circle()
                        .trim(from: 0.05, to: 0.80)
                        .stroke(OyakonTheme.accentGradient,
                                style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .frame(width: 155, height: 155)
                        .rotationEffect(.degrees(rotating ? 360 : 0))
                        .opacity(0.78)

                    Image("BrandMark")
                        .resizable().scaledToFit()
                        .frame(width: 123, height: 123)
                        .clipShape(RoundedRectangle(cornerRadius: 31))
                        .scaleEffect(animated ? 1 : 0.84)
                        .shadow(color: OyakonTheme.cyan.opacity(animated ? 0.36 : 0.1),
                                radius: animated ? 30 : 6)
                }
                .padding(.bottom, 14)

                Text("OYAKON")
                    .font(.system(size: 37, weight: .heavy, design: .rounded))
                    .foregroundStyle(OyakonTheme.text)
                    .tracking(-1)

                Text(settings.t("tagline"))
                    .font(.subheadline)
                    .foregroundStyle(OyakonTheme.muted)

                HStack(spacing: 9) {
                    ForEach(0..<3, id: \.self) { i in
                        Capsule()
                            .fill(i == 1 ? OyakonTheme.cyan : OyakonTheme.violet)
                            .frame(width: i == 1 ? 29 : 9, height: 5)
                            .opacity(animated ? 1 : 0.4)
                    }
                }
                .padding(.top, 24)

                Spacer()
                Text("OYAKON")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .tracking(4)
                    .foregroundStyle(OyakonTheme.muted.opacity(0.65))
                    .padding(.bottom, 28)
            }
        }
        .onAppear {
            guard !reduceMotion else { animated = true; return }
            withAnimation(.easeOut(duration: 0.85)) { animated = true }
            withAnimation(.linear(duration: 2.8).repeatForever(autoreverses: false)) {
                rotating = true
            }
        }
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("OYAKON")
    }
}
