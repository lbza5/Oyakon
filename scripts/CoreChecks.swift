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
        let settings = AppSettings(defaults: defaults)
        precondition(settings.appearance == .system && settings.accent == .iris)
        settings.appearance = .light
        settings.accent = .mint
        settings.language = .english
        settings.provider = "anime3rb"
        let restored = AppSettings(defaults: defaults)
        precondition(restored.appearance == .light && restored.accent == .mint)
        precondition(restored.language == .english && restored.provider == "anime3rb")
        settings.appearance = .dark
        precondition(AppSettings(defaults: defaults).appearance == .dark)
        for count in [0, 1] {
            precondition(CarouselPosition.logicalIndex(page: 0, count: count) == 0)
        }
        for count in 2...6 {
            precondition(CarouselPosition.wrappedPage(page: 0, count: count) == count)
            precondition(CarouselPosition.wrappedPage(page: count + 1, count: count) == 1)
            precondition(CarouselPosition.logicalIndex(page: 0, count: count) == count - 1)
            precondition(CarouselPosition.logicalIndex(page: count + 1, count: count) == 0)
        }
        print("PASS: favorites migration/persistence, appearance/accent persistence, carousel seam mapping, bilingual titles")
    }
}
