import Foundation

@main
struct CoreChecks {
    @MainActor static func main() async throws {
        let suite = "oyakon.regression.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let anime = Anime(id: "same-id", title_en: "Example", title_ar: "مثال",
                          thumbnail: nil, type: nil, synopsis: nil, genres: nil, score: nil)
        let legacy = FavoriteRecord(anime: anime, provider: "anime3rb")
        defaults.set(try JSONEncoder().encode([legacy, legacy]),
                     forKey: "anilandar.favorites.v2")
        let store = FavoritesStore(defaults: defaults)
        precondition(store.records.count == 1, "Migration must deduplicate by provider and ID")
        precondition(store.isFavorite(anime, provider: "anime3rb"))
        precondition(!store.isFavorite(anime, provider: "hianime"))
        store.toggle(anime, provider: "hianime")
        precondition(FavoritesStore(defaults: defaults).records.count == 2, "Favorites must persist")
        store.toggle(anime, provider: "anime3rb")
        precondition(store.records.count == 1 && store.records[0].provider == "hianime")
        defaults.removeObject(forKey: "anilandar.favorites.v3")
        defaults.removeObject(forKey: "anilandar.favorites.v2")
        defaults.set(try JSONEncoder().encode([anime, anime]), forKey: "aniFavoritesV1")
        let migratedV1 = FavoritesStore(defaults: defaults)
        precondition(migratedV1.isFavorite(anime, provider: "hianime"))
        precondition(migratedV1.records.count == 1, "v1 duplicate favorites must be repaired")
        precondition(anime.displayTitle(for: .arabic) == "مثال")
        precondition(anime.displayTitle(for: .english) == "Example")
        let episodeJSON = """
        {"number":"hi-episode-42","display_num":12,"display_label":"12.5","title":"A special",
         "duration":"23m","thumbnail":"https://example.org/frame.jpg"}
        """.data(using: .utf8)!
        let decodedEpisode = try JSONDecoder().decode(Episode.self, from: episodeJSON)
        precondition(decodedEpisode.label == "12.5", "Fractional episode labels must not truncate")
        precondition(decodedEpisode.id == "hi-episode-42", "Source episode streaming ID must remain unchanged")
        precondition(decodedEpisode.duration == "23m" && decodedEpisode.thumbnailURL != nil)
        let oldEpisodeJSON = """
        {"number":"ep1","display_num":1,"title":null}
        """.data(using: .utf8)!
        let olderEpisode = try JSONDecoder().decode(Episode.self, from: oldEpisodeJSON)
        precondition(olderEpisode.label == "1", "Older API responses must remain compatible")
        let arabicEpisode = try JSONDecoder().decode(Episode.self, from:
            """
            {"number":"last","display_num":24,"display_label":"الحلقة الأخيرة","title":"الحلقة الأخيرة"}
            """.data(using: .utf8)!)
        precondition(arabicEpisode.localizedLabel(for: .arabic) == "الحلقة الأخيرة")
        precondition(arabicEpisode.localizedLabel(for: .english) == "Final")
        precondition(arabicEpisode.displayHeading(for: .english) == "Final Episode")
        precondition(arabicEpisode.displayHeading(for: .arabic) == "الحلقة الأخيرة")
        precondition(arabicEpisode.localizedTitle(for: .english) == nil,
                     "English UI must not leak provider-only Arabic episode metadata")
        precondition(arabicEpisode.localizedTitle(for: .arabic) == "الحلقة الأخيرة")
        let server = Stream(name: "جودة عالية", url: "https://example.org/video.m3u8",
                            headers: nil, playback_url: nil)
        precondition(server.localizedName(for: .english) == "High quality")
        precondition(server.localizedName(for: .arabic) == "جودة عالية")
        let settings = AppSettings(defaults: defaults)
        precondition(settings.appearance == .system && settings.accent == .rose)
        settings.appearance = .light
        settings.accent = .mint
        settings.language = .english
        settings.provider = "anime3rb"
        let restored = AppSettings(defaults: defaults)
        precondition(restored.appearance == .light && restored.accent == .mint)
        precondition(restored.language == .english && restored.provider == "anime3rb")
        settings.appearance = .dark
        precondition(AppSettings(defaults: defaults).appearance == .dark)
        settings.setCustomAccent(.init(red: 0.2, green: 0.7, blue: 0.8))
        precondition(settings.useCustomAccent, "Custom ColorPicker should switch active accent")
        precondition(settings.customAccentHex.count == 6, "Custom accent needs 6-digit RGB")
        let restoredCustom = AppSettings(defaults: defaults)
        precondition(restoredCustom.useCustomAccent && restoredCustom.customAccentHex == settings.customAccentHex,
                     "Custom accent must persist between launches")
        settings.accent = .sakura
        settings.useCustomAccent = false
        precondition(!AppSettings(defaults: defaults).useCustomAccent, "Preset must remain selectable")
        for count in [0, 1] {
            precondition(CarouselPosition.logicalIndex(page: 0, count: count) == 0)
        }
        for count in 2...6 {
            precondition(CarouselPosition.wrappedPage(page: 0, count: count) == count)
            precondition(CarouselPosition.wrappedPage(page: count + 1, count: count) == 1)
            precondition(CarouselPosition.logicalIndex(page: 0, count: count) == count - 1)
            precondition(CarouselPosition.logicalIndex(page: count + 1, count: count) == 0)
        }
        print("PASS: favorites migration/persistence, appearance/preset/custom accent persistence, carousel seam mapping, exact episode labels, no Arabic leaks in English mode, bilingual titles")
    }
}
