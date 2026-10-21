import SwiftUI

struct LaunchExperience: View {
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var began = Date()

    var body: some View {
        Group {
            if reduceMotion {
                scene(elapsed: 3)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
                    scene(elapsed: max(0, timeline.date.timeIntervalSince(began)))
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("OYAKON")
        .accessibilityValue(settings.t("loading"))
    }

    private func scene(elapsed: Double) -> some View {
        let reveal = ease(elapsed / 1.05)
        return ZStack {
            Color(red: 0.025, green: 0.039, blue: 0.075).ignoresSafeArea()
            RadialGradient(colors: [OyakonTheme.cyan.opacity(0.13), .clear],
                           center: .center, startRadius: 5, endRadius: 350)
                .ignoresSafeArea()
            LaunchPetals(elapsed: reduceMotion ? 0 : elapsed)
                .opacity(reduceMotion ? 0.35 : reveal)
                .ignoresSafeArea()

            VStack(spacing: 26) {
                Spacer()
                emblem(elapsed: elapsed, reveal: reveal)
                VStack(spacing: 17) {
                    HStack(spacing: 5) {
                        ForEach(Array("OYAKON".enumerated()), id: \.offset) { index, letter in
                            let entry = ease((elapsed - 0.36 - Double(index) * 0.065) / 0.58)
                            Text(String(letter))
                                .font(.system(size: 37, weight: .semibold, design: .rounded))
                                .foregroundStyle(OyakonTheme.text)
                                .opacity(entry)
                                .offset(y: reduceMotion ? 0 : (1 - entry) * 12)
                                .blur(radius: reduceMotion ? 0 : (1 - entry) * 5)
                        }
                    }
                    Text(settings.t("tagline"))
                        .font(.subheadline)
                        .foregroundStyle(OyakonTheme.muted)
                        .opacity(ease((elapsed - 0.9) / 0.6))
                        .environment(\.layoutDirection, settings.language.direction)
                }
                progress(elapsed: elapsed)
                    .padding(.top, 5)
                Spacer()
                Text("Joseph Fiki")
                    .font(.system(size: 11, weight: .medium))
                    .tracking(1.4)
                    .foregroundStyle(OyakonTheme.muted.opacity(0.6))
                    .padding(.bottom, 32)
                    .opacity(reveal)
            }
        }
    }

    private func emblem(elapsed: Double, reveal: Double) -> some View {
        ZStack {
            Circle()
                .fill(OyakonTheme.cyan.opacity(0.12))
                .frame(width: 190, height: 190)
                .blur(radius: 44)
            LaunchOrbit(elapsed: reduceMotion ? 0 : elapsed)
                .frame(width: 250, height: 250)
                .opacity(reveal)
            Image("BrandMark")
                .resizable().scaledToFit()
                .frame(width: 154, height: 154)
                .clipShape(RoundedRectangle(cornerRadius: 38, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 38, style: .continuous)
                        .stroke(.white.opacity(0.2), lineWidth: 0.7)
                }
                .overlay {
                    if !reduceMotion {
                        Rectangle()
                            .fill(LinearGradient(colors: [.clear, .white.opacity(0.14), .clear],
                                                 startPoint: .leading, endPoint: .trailing))
                            .frame(width: 65, height: 230)
                            .rotationEffect(.degrees(25))
                            .offset(x: -220 + min(elapsed / 1.8, 1) * 440)
                            .mask(RoundedRectangle(cornerRadius: 38).frame(width: 154, height: 154))
                    }
                }
                .shadow(color: .black.opacity(0.6), radius: 22, y: 16)
                .scaleEffect(0.88 + reveal * 0.12)
                .rotation3DEffect(.degrees(reduceMotion ? 0 : (1 - reveal) * -16),
                                  axis: (x: 0.3, y: 1, z: 0), perspective: 0.5)
                .opacity(reveal)
        }
        .frame(height: 250)
    }

    private func progress(elapsed: Double) -> some View {
        let amount = min(max((elapsed - 0.15) / 1.95, 0), 1)
        return ZStack(alignment: .leading) {
            Capsule().fill(.white.opacity(0.06))
            Capsule()
                .fill(LinearGradient(colors: [OyakonTheme.cyan, OyakonTheme.violet],
                                     startPoint: .leading, endPoint: .trailing))
                .frame(width: 96 * amount)
        }
        .frame(width: 96, height: 2)
        .opacity(ease(elapsed / 0.8))
        .accessibilityHidden(true)
    }

    private func ease(_ value: Double) -> Double {
        let x = min(max(value, 0), 1)
        return 1 - pow(1 - x, 3)
    }
}

private struct LaunchOrbit: View {
    let elapsed: Double

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let orbit = CGRect(x: 10, y: 48, width: size.width - 20, height: size.height - 96)
            context.translateBy(x: center.x, y: center.y)
            context.rotate(by: .degrees(-28))
            context.translateBy(x: -center.x, y: -center.y)
            context.stroke(Path(ellipseIn: orbit),
                           with: .linearGradient(Gradient(colors: [.white.opacity(0.01),
                               OyakonTheme.cyan.opacity(0.22), .white.opacity(0.02)]),
                               startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)),
                           lineWidth: 0.7)
            for index in 0..<2 {
                let angle = elapsed * 1.5 + Double(index) * .pi
                let point = CGPoint(x: center.x + cos(angle) * orbit.width / 2,
                                    y: center.y + sin(angle) * orbit.height / 2)
                let dot = CGRect(x: point.x - 2, y: point.y - 2, width: 4, height: 4)
                context.drawLayer { layer in
                    layer.addFilter(.blur(radius: 5))
                    layer.fill(Path(ellipseIn: dot.insetBy(dx: -3, dy: -3)),
                               with: .color(OyakonTheme.cyan.opacity(0.7)))
                }
                context.fill(Path(ellipseIn: dot), with: .color(.white.opacity(0.8)))
            }
        }
        .accessibilityHidden(true)
    }
}

private struct LaunchPetals: View {
    let elapsed: Double

    var body: some View {
        Canvas { context, size in
            for index in 0..<18 {
                let seed = Double(index)
                let fraction = (seed * 0.6180339).truncatingRemainder(dividingBy: 1)
                let x = fraction * size.width + sin(seed * 1.7 + elapsed * 0.7) * 20
                let y = (seed * 0.173 * size.height + elapsed * (9 + seed * 0.35))
                    .truncatingRemainder(dividingBy: size.height + 20) - 10
                var petal = context
                petal.translateBy(x: x, y: y)
                petal.rotate(by: .radians(seed + elapsed * 0.22))
                let width = 3 + Double(index % 4)
                let shape = Path(ellipseIn: CGRect(x: 0, y: 0, width: width, height: width * 1.9))
                petal.fill(shape, with: .color(Color(red: 0.97, green: 0.71, blue: 0.83)
                    .opacity(0.14 + Double(index % 3) * 0.07)))
            }
        }
        .accessibilityHidden(true)
    }
}
