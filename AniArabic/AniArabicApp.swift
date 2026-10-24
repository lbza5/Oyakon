import SwiftUI

@main
struct OyakonApp: App {
    @StateObject private var settings = AppSettings()
    @StateObject private var sourceHealth = SourceHealthStore()

    var body: some Scene {
        WindowGroup {
            OyakonRootView()
                .environmentObject(settings)
                .environmentObject(sourceHealth)
        }
    }
}

private struct OyakonRootView: View {
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showLaunchExperience: Bool = {
        #if DEBUG
        return !ProcessInfo.processInfo.arguments.contains("-oyakon-skip-intro")
        #else
        return true
        #endif
    }()

    var body: some View {
        ZStack {
            ContentView()
                .allowsHitTesting(!showLaunchExperience)
                .accessibilityHidden(showLaunchExperience)
                .opacity(showLaunchExperience ? 0 : 1)
                .scaleEffect(showLaunchExperience && !reduceMotion ? 0.98 : 1)

            if showLaunchExperience {
                LaunchExperience()
                    .transition(.opacity)
                    .zIndex(2)
            }
        }
        .environment(\.layoutDirection, settings.language.direction)
        .preferredColorScheme(settings.appearance.colorScheme)
        .tint(settings.accentColor)
        .accentColor(settings.accentColor)
        .task(id: reduceMotion) {
            guard showLaunchExperience else { return }
            do {
                try await Task.sleep(for: .milliseconds(reduceMotion ? 180 : 1850))
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: reduceMotion ? 0.18 : 0.45)) {
                showLaunchExperience = false
            }
        }
    }
}
