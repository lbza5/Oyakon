#if DEBUG
import SwiftUI

enum PlayerQAReport {
    static var runID: String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-oyakon-player-qa-id"),
              arguments.indices.contains(index + 1) else { return nil }
        return arguments[index + 1]
    }

    static func write(_ report: [String: Any]) {
        var result = report
        result["runID"] = runID ?? ""
        guard let bytes = try? JSONSerialization.data(withJSONObject: result, options: .prettyPrinted),
              let directory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        try? bytes.write(to: directory.appendingPathComponent("player-qa.json"), options: .atomic)
    }
}

/// Debug-only QA: test Apple's reference HLS *and* OYAKON's actual anime provider.
struct PlayerPreview: View {
    @StateObject private var model = AnimeDetailModel()
    @State private var selectedRoute: AnimeRoute?
    @State private var selectedStream: Stream?
    @State private var loadError: String?

    private let demoAnime = Anime(id: "apple-hls-test", title_en: "Apple HLS Test", title_ar: nil,
                                  thumbnail: nil, type: nil, synopsis: nil, genres: nil, score: nil)
    private let appleStream = Stream(
        name: "Apple HLS",
        url: "https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_ts/master.m3u8",
        headers: nil, playback_url: nil
    )

    var body: some View {
        Group {
            if let route = selectedRoute, let stream = selectedStream {
                NativePlayerScreen(route: route, model: model, stream: stream)
                    .id(stream.id)
            } else if let loadError {
                VStack(spacing: 14) {
                    Image(systemName: "wifi.exclamationmark")
                        .font(.largeTitle)
                    Text(loadError)
                        .multilineTextAlignment(.center)
                        .font(.callout)
                }
                .padding(25)
            } else {
                ProgressView("Loading real video metadata...")
            }
        }
        .task {
            let arguments = ProcessInfo.processInfo.arguments
            if arguments.contains("-oyakon-live-player") {
                await configureRealAnimeStream()
            } else {
                selectedRoute = AnimeRoute(anime: demoAnime, provider: "hianime")
                selectedStream = appleStream
            }
        }
    }

    private func configureRealAnimeStream() async {
        do {
            let api = AnimeAPI()
            let items = try await api.search("naruto", provider: "hianime")
            guard let anime = items.first(where: { $0.title_en.lowercased() == "naruto" }) ?? items.first else {
                throw CatalogError.invalidResponse
            }
            let episodes = try await api.episodes(anime: anime, provider: "hianime")
            guard let first = episodes.first else { throw CatalogError.invalidResponse }
            let streams = try await api.streams(anime: anime, episode: first, provider: "hianime")
            guard let stream = streams.first else { throw CatalogError.invalidResponse }
            selectedRoute = AnimeRoute(anime: anime, provider: "hianime")
            selectedStream = stream
        } catch {
            loadError = "Provider playback setup failed: \(error.localizedDescription)"
            let report: [String: Any] = [
                "passed": false,
                "reason": "Provider search, episodes, or streams request failed",
                "error": error.localizedDescription
            ]
            PlayerQAReport.write(report)
        }
    }
}
#endif
