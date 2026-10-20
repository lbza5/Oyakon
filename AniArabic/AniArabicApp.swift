import SwiftUI

@main
struct AniArabicApp: App {
    var body: some Scene {
        WindowGroup { ContentView().environment(\.layoutDirection, .rightToLeft) }
    }
}
