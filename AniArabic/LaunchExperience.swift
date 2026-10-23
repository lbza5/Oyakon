import SwiftUI

/// A short brand reveal. Content is already loading underneath this view.
struct LaunchExperience: View {
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var portalRevealed = false
    @State private var wordmarkRevealed = false
    @State private var sweepCrossed = false
    @State private var ringExpanded = false

    var body: some View {
        GeometryReader { geometry in
            let compact = geometry.size.height < 500
            let emblemSize: CGFloat = compact ? 112 : 154
            ZStack {
                OyakonTheme.background.ignoresSafeArea()
                Image("LaunchArtwork")
                    .resizable()
                    .scaledToFill()
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .blur(radius: compact ? 11 : 15)
                    .scaleEffect(portalRevealed || reduceMotion ? 1.02 : 1.15)
                    .opacity(portalRevealed || reduceMotion ? 0.76 : 0.14)
                    .clipped()
                    .accessibilityHidden(true)
                LinearGradient(
                    stops: [
                        .init(color: Color(red: 0.04, green: 0.02, blue: 0.055).opacity(0.67), location: 0),
                        .init(color: Color(red: 0.07, green: 0.013, blue: 0.035).opacity(0.69), location: 0.47),
                        .init(color: .black.opacity(0.93), location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
                RadialGradient(
                    colors: [settings.accentColor.opacity(0.19), .clear],
                    center: .center, startRadius: 8, endRadius: compact ? 200 : 340
                )
                .ignoresSafeArea()

                VStack(spacing: compact ? 20 : 30) {
                    emblem(size: emblemSize)
                    VStack(spacing: 13) {
                        HStack(spacing: compact ? 3 : 5) {
                            ForEach(Array("OYAKON".enumerated()), id: \.offset) { index, letter in
                                Text(String(letter))
                                    .font(.system(size: compact ? 28 : 36, weight: .semibold, design: .rounded))
                                    .foregroundStyle(OyakonTheme.text)
                                    .opacity(wordmarkRevealed || reduceMotion ? 1 : 0)
                                    .offset(y: wordmarkRevealed || reduceMotion ? 0 : 13)
                                    .rotationEffect(.degrees(wordmarkRevealed || reduceMotion ? 0 : 7))
                                    .animation(reduceMotion ? nil : .spring(response: 0.55, dampingFraction: 0.82)
                                        .delay(Double(index) * 0.045), value: wordmarkRevealed)
                            }
                        }
                        .environment(\.layoutDirection, .leftToRight)
                        Text(settings.t("tagline"))
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.83))
                            .multilineTextAlignment(.center)
                            .opacity(wordmarkRevealed || reduceMotion ? 1 : 0)
                            .offset(y: wordmarkRevealed || reduceMotion ? 0 : 6)
                            .animation(reduceMotion ? nil : .easeOut(duration: 0.55).delay(0.2),
                                       value: wordmarkRevealed)
                    }
                    VStack(spacing: 12) {
                        Capsule()
                            .fill(LinearGradient(colors: [.white.opacity(0.12), settings.accentColor, .white.opacity(0.12)],
                                                 startPoint: .leading, endPoint: .trailing))
                            .frame(width: wordmarkRevealed || reduceMotion ? 84 : 4, height: 2)
                        Text(settings.language == .arabic ? "عالم جديد ينتظرك" : "A NEW WORLD AWAITS")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .tracking(settings.language == .english ? 2.8 : 0)
                            .foregroundStyle(.white.opacity(0.68))
                    }
                    .opacity(wordmarkRevealed || reduceMotion ? 1 : 0)
                }
                .padding(.horizontal, 24)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("OYAKON")
        .accessibilityValue(settings.t("loading"))
        .task(id: reduceMotion) {
            guard !reduceMotion else {
                portalRevealed = true
                wordmarkRevealed = true
                return
            }
            withAnimation(.spring(response: 0.9, dampingFraction: 0.8)) {
                portalRevealed = true
            }
            withAnimation(.easeOut(duration: 1.65)) {
                ringExpanded = true
            }
            do {
                try await Task.sleep(for: .milliseconds(340))
                guard !Task.isCancelled else { return }
                wordmarkRevealed = true
                try await Task.sleep(for: .milliseconds(180))
                guard !Task.isCancelled else { return }
                withAnimation(.timingCurve(0.2, 0.65, 0.3, 1, duration: 0.95)) {
                    sweepCrossed = true
                }
            } catch {
                // Removal cancels the sequence, so a replaced view cannot restart it.
                return
            }
        }
    }

    private func emblem(size: CGFloat) -> some View {
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [settings.accentColor.opacity(0.2), .clear],
                                     center: .center, startRadius: size * 0.22, endRadius: size * 0.88))
                .frame(width: size * 2, height: size * 2)

            if !reduceMotion {
                Circle()
                    .stroke(settings.accentColor.opacity(ringExpanded ? 0 : 0.5), lineWidth: 0.75)
                    .frame(width: size * 1.18, height: size * 1.18)
                    .scaleEffect(ringExpanded ? 1.55 : 0.5)
                LaunchOrbitalField(accent: settings.accentColor)
                    .frame(width: size * 1.9, height: size * 1.9)
                    .opacity(portalRevealed ? 1 : 0)
                    .scaleEffect(portalRevealed ? 1 : 0.65)
            }

            Circle()
                .trim(from: 0.03, to: portalRevealed || reduceMotion ? 0.97 : 0.03)
                .stroke(AngularGradient(colors: [settings.accentColor.opacity(0.1),
                    settings.accentColor.opacity(0.6), OyakonTheme.sakura.opacity(0.5), .clear],
                    center: .center, startAngle: .degrees(0), endAngle: .degrees(360)),
                    style: StrokeStyle(lineWidth: 1, lineCap: .round))
                .frame(width: size * 1.25, height: size * 1.25)
                .rotationEffect(.degrees(-105))

            Image("BrandMark")
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
                .overlay {
                    if !reduceMotion {
                        Rectangle()
                            .fill(LinearGradient(stops: [
                                .init(color: .clear, location: 0),
                                .init(color: .white.opacity(0.06), location: 0.32),
                                .init(color: .white.opacity(0.42), location: 0.5),
                                .init(color: .white.opacity(0.06), location: 0.68),
                                .init(color: .clear, location: 1)
                            ], startPoint: .leading, endPoint: .trailing))
                            .frame(width: size * 0.58, height: size * 1.7)
                            .rotationEffect(.degrees(24))
                            .offset(x: sweepCrossed ? size * 1.4 : -size * 1.4)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: size * 0.245, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: size * 0.245, style: .continuous)
                        .strokeBorder(.white.opacity(colorScheme == .dark ? 0.2 : 0.45), lineWidth: 0.7)
                }
                .shadow(color: settings.accentColor.opacity(0.17), radius: 20, y: 10)
                .scaleEffect(portalRevealed || reduceMotion ? 1 : 0.44)
                .rotation3DEffect(.degrees(portalRevealed || reduceMotion ? 0 : -48),
                                  axis: (x: 0.3, y: 1, z: -0.1), perspective: 0.45)
                .opacity(portalRevealed || reduceMotion ? 1 : 0)
        }
        .frame(width: size * 1.9, height: size * 1.65)
        .accessibilityHidden(true)
    }
}

/// Only this small drawing updates with time; typography and artwork animate natively.
private struct LaunchOrbitalField: View {
    let accent: Color
    @State private var began = Date()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: scenePhase != .active)) { timeline in
            let elapsed = max(0, timeline.date.timeIntervalSince(began))
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                var orbit = context
                orbit.translateBy(x: center.x, y: center.y)
                orbit.rotate(by: .degrees(-28))
                for index in 0..<2 {
                    let radius = size.width * (index == 0 ? 0.45 : 0.37)
                    let rect = CGRect(x: -radius, y: -radius * 0.55,
                                      width: radius * 2, height: radius * 1.1)
                    orbit.stroke(Path(ellipseIn: rect), with: .color(accent.opacity(index == 0 ? 0.2 : 0.1)),
                                 lineWidth: 0.65)
                }
                for index in 0..<24 {
                    let seed = Double(index)
                    let angle = seed * 2.39996 + elapsed * (index.isMultiple(of: 2) ? 0.65 : -0.38)
                    let radius = size.width * (0.34 + Double(index % 5) * 0.035)
                    let point = CGPoint(x: cos(angle) * radius, y: sin(angle) * radius * 0.55)
                    let diameter = index.isMultiple(of: 5) ? 3.0 : 1.5
                    let dot = CGRect(x: point.x - diameter / 2, y: point.y - diameter / 2,
                                     width: diameter, height: diameter)
                    let color = index.isMultiple(of: 3) ? OyakonTheme.sakura : accent
                    orbit.fill(Path(ellipseIn: dot), with: .color(color.opacity(index.isMultiple(of: 5) ? 0.8 : 0.4)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}
