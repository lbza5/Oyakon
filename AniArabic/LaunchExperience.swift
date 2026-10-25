import SwiftUI

/// An intentionally minimal native splash: the user's actual Ouroboros dragon
/// turns independently of its background, rather than rotating a square icon.
/// All animations stop when the splash is removed and respect Reduce Motion.
struct LaunchExperience: View {
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rotating = false
    @State private var revealed = false
    @State private var wordmark = false

    var body: some View {
        GeometryReader { geometry in
            let compact = geometry.size.height < 550
            let diameter: CGFloat = min(geometry.size.width * 0.65, compact ? 190 : 258)

            ZStack {
                Color(red: 0.052, green: 0.016, blue: 0.039)
                    .ignoresSafeArea()
                RadialGradient(
                    colors: [Color(red: 0.35, green: 0.05, blue: 0.13).opacity(0.50), .clear],
                    center: .center, startRadius: 1, endRadius: 390
                ).ignoresSafeArea()

                VStack(spacing: compact ? 18 : 30) {
                    ZStack {
                        Circle()
                            .fill(Color(red: 0.64, green: 0.14, blue: 0.26).opacity(0.22))
                            .blur(radius: 45)
                            .frame(width: diameter * 1.12, height: diameter * 1.12)

                        Circle()
                            .trim(from: 0.02, to: 0.93)
                            .stroke(
                                AngularGradient(colors: [
                                    .clear, .white.opacity(0.10), .white.opacity(0.48), .clear
                                ], center: .center),
                                style: StrokeStyle(lineWidth: 1.25, lineCap: .round)
                            )
                            .frame(width: diameter * 1.10, height: diameter * 1.10)
                            .rotationEffect(.degrees(rotating && !reduceMotion ? -360 : 0))

                        Image("DragonGlyph")
                            .resizable()
                            .scaledToFit()
                            .frame(width: diameter, height: diameter)
                            .rotationEffect(.degrees(rotating && !reduceMotion ? 360 : 0))
                            .scaleEffect(revealed || reduceMotion ? 1 : 0.82)
                            .opacity(revealed || reduceMotion ? 1 : 0.0)
                            .shadow(color: Color(red: 0.91, green: 0.58, blue: 0.45).opacity(0.22),
                                    radius: 22)
                            .accessibilityHidden(true)
                    }
                    .frame(height: diameter * 1.25)

                    VStack(spacing: 10) {
                        Text("OYAKON")
                            .font(.system(size: compact ? 35 : 43, weight: .semibold, design: .serif))
                            .tracking(4)
                            .foregroundStyle(Color(red: 1, green: 0.96, blue: 0.91))
                            .offset(y: wordmark || reduceMotion ? 0 : 18)
                            .opacity(wordmark || reduceMotion ? 1 : 0)
                            .environment(\.layoutDirection, .leftToRight)

                        Text(settings.t("tagline"))
                            .font(.system(size: 13, weight: .regular))
                            .foregroundStyle(.white.opacity(0.70))
                            .opacity(wordmark || reduceMotion ? 1 : 0)

                        Capsule()
                            .fill(Color(red: 1, green: 0.82, blue: 0.77).opacity(0.72))
                            .frame(width: wordmark || reduceMotion ? 56 : 0, height: 2)
                            .padding(.top, 11)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("OYAKON")
        .accessibilityValue(settings.t("loading"))
        .task(id: reduceMotion) {
            guard !reduceMotion else {
                rotating = false
                revealed = true
                wordmark = true
                return
            }
            withAnimation(.easeOut(duration: 0.5)) { revealed = true }
            withAnimation(.linear(duration: 2.8).repeatForever(autoreverses: false)) {
                rotating = true
            }
            do {
                try await Task.sleep(for: .milliseconds(360))
                guard !Task.isCancelled else { return }
                withAnimation(.spring(response: 0.65, dampingFraction: 0.86)) {
                    wordmark = true
                }
            } catch {}
        }
    }
}
