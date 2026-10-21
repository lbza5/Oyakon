import SwiftUI

@main
struct OyakonApp: App {
    @StateObject private var settings = AppSettings()
    @State private var showLaunchExperience = true

    var body: some Scene {
        WindowGroup {
            ZStack {
                ContentView()
                    .environmentObject(settings)
                    .allowsHitTesting(!showLaunchExperience)

                if showLaunchExperience {
                    LaunchExperience()
                        .environmentObject(settings)
                        .transition(.opacity)
                        .zIndex(2)
                }
            }
            .environment(\.layoutDirection, settings.language.direction)
            .preferredColorScheme(.dark)
            .task {
                do {
                    try await Task.sleep(for: .seconds(2.2))
                } catch {
                    return
                }
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.3)) {
                    showLaunchExperience = false
                }
            }
        }
    }
}
