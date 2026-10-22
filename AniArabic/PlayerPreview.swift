#if DEBUG
import SwiftUI

/// Simulator-only route uses Apple's public HLS diagnostic stream, never a catalog fallback.
struct PlayerPreview: View {
    @StateObject private var model = AnimeDetailModel()
    private let anime = Anime(id: "apple-hls-test", title_en: "Apple HLS Test", title_ar: nil,
                              thumbnail: nil, type: nil, synopsis: nil, genres: nil, score: nil)
    private let stream = Stream(name: "Apple HLS", url: "https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_ts/master.m3u8",
                                headers: nil, playback_url: nil)
    var body: some View {
        NativePlayerScreen(route: AnimeRoute(anime: anime, provider: "hianime"),
                           model: model, stream: stream)
    }
}
#endif
