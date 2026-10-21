import SwiftUI

@main
struct AnilandarApp: App {
    @StateObject private var settings = AppSettings()
    @State private var showLaunchExperience = true

    var body: some Scene {
        WindowGroup {
            ZStack {
                ContentView()
                    .environmentObject(settings)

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
                try? await Task.sleep(for: .seconds(1.65))
                withAnimation(.easeOut(duration: 0.43)) {
                    showLaunchExperience = false
                }
            }
        }
    }
}
