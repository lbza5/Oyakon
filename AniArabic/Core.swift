import Foundation
import SwiftUI
import Combine

// MARK: - Domain models
struct Anime: Codable, Identifiable, Hashable {
    let id: String
    let title_en: String
    let title_ar: String?
    let thumbnail: String?
    let type: String?
    let synopsis: String?
    let genres: String?
    let score: String?

    func displayTitle(for language: AppLanguage) -> String {
        let arabic = (title_ar ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return language == .arabic && !arabic.isEmpty ? arabic : title_en
    }

    var posterURL: URL? {
        guard let thumbnail, !thumbnail.isEmpty else { return nil }
        return URL(string: thumbnail)
    }
}

struct Episode: Codable, Hashable, Identifiable {
    // number is the provider's streaming identifier, NOT the label users should see.
    let number: String
    let display_num: Int
    let display_label: String?
    let title: String?
    let duration: String?
    let thumbnail: String?
    var id: String { number }
    var thumbnailURL: URL? {
        guard let thumbnail, thumbnail.hasPrefix("https://") else { return nil }
        return URL(string: thumbnail)
    }
    var label: String {
        let exact = (display_label ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return exact.isEmpty ? String(display_num) : exact
    }

    /// Provider metadata is not guaranteed to match the selected app language.
    /// Never display untranslated Arabic provider strings while English is selected.
    func localizedLabel(for language: AppLanguage) -> String {
        let raw = label
        guard language == .english, raw.containsArabic else { return raw }
        if raw.contains("الأخيرة") { return "Final" }
        if raw.contains("خاصة") { return "Special" }
        let numeric = raw.filter { $0.isASCII && ($0.isNumber || $0 == ".") }
        return numeric.isEmpty ? String(display_num) : numeric
    }

    func displayHeading(for language: AppLanguage) -> String {
        let translated = localizedLabel(for: language)
        if language == .english {
            if translated == "Final" { return "Final Episode" }
            if translated == "Special" { return "Special Episode" }
            return "Episode " + translated
        }
        // Providers sometimes already supply an entire Arabic episode heading.
        if translated.contains("الحلقة") || translated.contains("حلقة ") {
            return translated
        }
        return "الحلقة " + translated
    }

    func localizedTitle(for language: AppLanguage) -> String? {
        guard let title, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        if language == .english && title.containsArabic { return nil }
        return title
    }
}

extension String {
    var containsArabic: Bool {
        unicodeScalars.contains { (0x0600...0x06FF).contains($0.value)
            || (0x0750...0x077F).contains($0.value)
            || (0x08A0...0x08FF).contains($0.value)
            || (0xFB50...0xFDFF).contains($0.value)
            || (0xFE70...0xFEFF).contains($0.value) }
    }
}

struct Stream: Codable, Hashable, Identifiable {
    let name: String
    let url: String
    let headers: [String: String]?
    let playback_url: String?
    var id: String { url }
    var playableURL: String { playback_url?.isEmpty == false ? playback_url! : url }

    func localizedName(for language: AppLanguage) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard language == .english && trimmed.containsArabic else { return trimmed }
        let digits = trimmed.filter { $0.isASCII && $0.isNumber }
        if trimmed.contains("عالية") || trimmed.contains("عالي") { return "High quality" }
        if trimmed.contains("متوسطة") { return "Medium quality" }
        if trimmed.contains("منخفضة") { return "Low quality" }
        return digits.isEmpty ? "Auto" : digits + "p"
    }
}

struct AnimeRoute: Hashable {
    let anime: Anime
    let provider: String
}

struct FavoriteRecord: Codable, Hashable, Identifiable {
    let anime: Anime
    let provider: String
    var id: String { "\(provider)|\(anime.id)" }
}

private struct ServiceMessage: Decodable { let detail: String? }
enum CatalogError: LocalizedError {
    case invalidURL
    case network(Int)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "Invalid API URL"
        case .network(let status): return "API error: \(status)"
        case .invalidResponse: return "Invalid API response"
        }
    }
}

// MARK: - API client
struct AnimeAPI {
    // Deployment address is not shown in user-facing settings.
    static let origin = URL(string: "https://ani-arabic-api.onrender.com")!
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    private func get<T: Decodable>(_ endpoint: String, query: [URLQueryItem]) async throws -> T {
        var c = URLComponents(url: Self.origin.appendingPathComponent(endpoint), resolvingAgainstBaseURL: false)
        c?.queryItems = query
        guard let url = c?.url else { throw CatalogError.invalidURL }
        var request = URLRequest(url: url)
        request.timeoutInterval = 55
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw CatalogError.invalidResponse }
        guard (200...299).contains(http.statusCode) else {
            throw CatalogError.network(http.statusCode)
        }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw CatalogError.invalidResponse
        }
    }

    func featured(provider: String) async throws -> [Anime] {
        try await get("discover", query: [.init(name: "provider", value: provider),
                                           .init(name: "limit", value: "24")])
    }
    func search(_ query: String, provider: String) async throws -> [Anime] {
        try await get("search", query: [.init(name: "provider", value: provider),
                                         .init(name: "q", value: query)])
    }
    func genre(_ slug: String, provider: String) async throws -> [Anime] {
        try await get("browse", query: [.init(name: "provider", value: provider),
                                         .init(name: "genre", value: slug),
                                         .init(name: "limit", value: "36")])
    }
    func episodes(anime: Anime, provider: String) async throws -> [Episode] {
        try await get("episodes", query: [.init(name: "provider", value: provider),
                                           .init(name: "id", value: anime.id)])
    }
    func streams(anime: Anime, episode: Episode, provider: String) async throws -> [Stream] {
        try await get("streams", query: [.init(name: "provider", value: provider),
                                          .init(name: "id", value: anime.id),
                                          .init(name: "episode", value: episode.number),
                                          .init(name: "type", value: anime.type ?? "SERIES")])
    }
}

@MainActor
final class AnimeCatalog: ObservableObject {
    @Published private(set) var featured: [Anime] = []
    @Published private(set) var results: [Anime] = []
    @Published private(set) var categoryResults: [Anime] = []
    @Published private(set) var searching = false
    @Published private(set) var discovering = false
    @Published private(set) var loadingCategory = false
    @Published var error: String?
    @Published var selectedGenre = "action"
    @Published var searchQuery = "" {
        didSet {
            searchGeneration += 1
            results = []
            searching = false
        }
    }
    private let api: AnimeAPI

    init(api: AnimeAPI = AnimeAPI()) { self.api = api }

    private var discoveryGeneration = 0
    private var searchGeneration = 0
    private var genreGeneration = 0

    func refresh(provider: String) async {
        discoveryGeneration += 1
        let generation = discoveryGeneration
        discovering = true
        defer { if generation == discoveryGeneration { discovering = false } }
        do {
            let items = try await api.featured(provider: provider)
            guard generation == discoveryGeneration else { return }
            featured = items
        } catch {
            guard generation == discoveryGeneration else { return }
            featured = []
            // Keep search accessible even if home endpoint is unavailable.
        }
    }

    func search(provider: String) async {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        searchGeneration += 1
        guard !q.isEmpty else { results = []; searching = false; return }
        results = []
        let generation = searchGeneration
        searching = true
        defer { if generation == searchGeneration { searching = false } }
        do {
            let items = try await api.search(q, provider: provider)
            guard generation == searchGeneration else { return }
            results = items
        } catch {
            guard generation == searchGeneration, !Task.isCancelled else { return }
            self.error = error.localizedDescription
        }
    }

    func chooseGenre(_ genre: String, provider: String) async {
        selectedGenre = genre
        genreGeneration += 1
        let generation = genreGeneration
        loadingCategory = true
        categoryResults = []
        defer { if generation == genreGeneration { loadingCategory = false } }
        guard provider == "hianime" else { return }
        do {
            let items = try await api.genre(genre, provider: provider)
            guard genreGeneration == generation else { return }
            categoryResults = items
        } catch {
            guard genreGeneration == generation else { return }
            self.error = error.localizedDescription
        }
    }

    func invalidateSource() {
        featured = []
        results = []
        categoryResults = []
        searchGeneration += 1
        genreGeneration += 1
        searching = false
        loadingCategory = false
        error = nil
        discoveryGeneration += 1
        discovering = false
    }

    func sourceChanged(provider: String) async {
        invalidateSource()
        await refresh(provider: provider)
    }
}

// MARK: - Favorites: one stable store, provider-qualified IDs
@MainActor
final class FavoritesStore: ObservableObject {
    @Published private(set) var records: [FavoriteRecord] = []
    private let key = "anilandar.favorites.v3"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let bytes = defaults.data(forKey: key),
           let saved = try? JSONDecoder().decode([FavoriteRecord].self, from: bytes) {
            records = Self.unique(saved)
            return
        }
        // Migrate existing app data without erasing a user's favorites.
        if let bytes = defaults.data(forKey: "anilandar.favorites.v2"),
           let saved = try? JSONDecoder().decode([FavoriteRecord].self, from: bytes) {
            records = Self.unique(saved)
            persist()
            return
        }
        if let bytes = defaults.data(forKey: "aniFavoritesV1"),
           let saved = try? JSONDecoder().decode([Anime].self, from: bytes) {
            records = Self.unique(saved.map { FavoriteRecord(anime: $0, provider: "hianime") })
            persist()
        }
    }

    private static func unique(_ items: [FavoriteRecord]) -> [FavoriteRecord] {
        var seen = Set<String>()
        return items.filter { seen.insert($0.id).inserted }
    }

    func isFavorite(_ anime: Anime, provider: String) -> Bool {
        records.contains { $0.id == "\(provider)|\(anime.id)" }
    }

    @discardableResult func toggle(_ anime: Anime, provider: String) -> Bool {
        let item = FavoriteRecord(anime: anime, provider: provider)
        if let index = records.firstIndex(where: { $0.id == item.id }) {
            records.remove(at: index)
            persist()
            return false
        }
        records.insert(item, at: 0)
        persist()
        return true
    }

    private func persist() {
        guard let bytes = try? JSONEncoder().encode(records) else { return }
        defaults.set(bytes, forKey: key)
    }
}
