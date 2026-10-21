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
        print("PASS: v1/v2 migration, duplicate repair, provider isolation, toggle persistence, bilingual titles")
    }
}
