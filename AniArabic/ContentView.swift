import SwiftUI
import AVKit

private enum Style {
    static let background = Color(red: 0.035, green: 0.025, blue: 0.085)
    static let surface = Color(red: 0.100, green: 0.075, blue: 0.160)
    static let muted = Color(red: 0.73, green: 0.70, blue: 0.84)
    static let accent = Color(red: 0.79, green: 0.59, blue: 1.0)
}

struct Anime: Codable, Identifiable, Hashable {
    let id: String
    let title_en: String
    let title_ar: String?
    let thumbnail: String?
    let type: String?
    let synopsis: String?
    let genres: String?
    let score: String?

    var title: String {
        let arabic = (title_ar ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return arabic.isEmpty ? title_en : arabic
    }

    var poster: URL? {
        guard let thumbnail, !thumbnail.isEmpty else { return nil }
        return URL(string: thumbnail)
    }
}

struct Episode: Codable, Identifiable, Hashable {
    let number: String
    let display_num: Int
    let title: String?
    var id: String { number }
}

struct Stream: Codable, Identifiable, Hashable {
    let name: String
    let url: String
    let headers: [String: String]?
    let playback_url: String?
    var id: String { url }
    var playableURL: String { playback_url ?? url }
}

private struct APIMessage: Decodable { let detail: String? }

private enum ServiceError: LocalizedError {
    case invalidURL
    case response(String)
    var errorDescription: String? {
        switch self {
        case .invalidURL: return "رابط الاتصال غير صالح."
        case .response(let message): return message
        }
    }
}

@MainActor final class AnimeStore: ObservableObject {
    // Fixed service endpoint. Users don't need to configure the API.
    private let baseURL = URL(string: "https://ani-arabic-api.onrender.com")!

    @Published var featured: [Anime] = []
    @Published var results: [Anime] = []
    @Published var episodes: [Episode] = []
    @Published var streams: [Stream] = []
    @Published var genreResults: [Anime] = []
    @Published var genreLoading = false
    @Published var selected: Anime?
    @Published var selectedEpisode: Episode?
    @Published var busyDiscovery = false
    @Published var busySearch = false
    @Published var busyEpisodes = false
    @Published var busyStreams = false
    @Published var error: String?
    @Published var player: AVPlayer?
    @Published var playingStream: Stream?
    @Published var showPlayer = false

    private func request<T: Decodable>(_ path: String, params: [URLQueryItem]) async throws -> T {
        var components = URLComponents(url: baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)
        components?.queryItems = params
        guard let url = components?.url else { throw ServiceError.invalidURL }
        var request = URLRequest(url: url)
        request.timeoutInterval = 40
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw ServiceError.response("السيرفر ما ردّش بشكل صحيح.")
        }
        guard (200...299).contains(http.statusCode) else {
            let message = (try? JSONDecoder().decode(APIMessage.self, from: data))?.detail
            throw ServiceError.response(message ?? "السيرفر رجّع خطأ (\(http.statusCode)).")
        }
        do { return try JSONDecoder().decode(T.self, from: data) }
        catch { throw ServiceError.response("بيانات السيرفر ما متوافقةش مع التطبيق. جرّب من بعد.") }
    }

    func resetForProvider() {
        featured = []
        results = []
        selected = nil
        selectedEpisode = nil
        genreResults = []
        episodes = []
        streams = []
    }

    func discover(provider: String) async {
        busyDiscovery = true
        defer { busyDiscovery = false }
        do {
            featured = try await request("discover", params: [
                URLQueryItem(name: "provider", value: provider),
                URLQueryItem(name: "limit", value: "18")
            ])
        } catch {
            // Discovery is optional: search stays available when a provider is down.
            featured = []
        }
    }

    func browse(provider: String, genre: String) async {
        guard provider == "hianime" else { genreResults = []; return }
        genreLoading = true
        genreResults = []
        defer { genreLoading = false }
        do {
            genreResults = try await request("browse", params: [
                URLQueryItem(name: "provider", value: provider),
                URLQueryItem(name: "genre", value: genre),
                URLQueryItem(name: "limit", value: "24")
            ])
        } catch { self.error = error.localizedDescription }
    }

    func search(_ query: String, provider: String) async {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        busySearch = true
        results = []
        defer { busySearch = false }
        do {
            results = try await request("search", params: [
                URLQueryItem(name: "provider", value: provider),
                URLQueryItem(name: "q", value: text)
            ])
        } catch { self.error = error.localizedDescription }
    }

    func open(_ anime: Anime, provider: String) async {
        selected = anime
        episodes = []
        streams = []
        selectedEpisode = nil
        busyEpisodes = true
        defer { busyEpisodes = false }
        do {
            episodes = try await request("episodes", params: [
                URLQueryItem(name: "provider", value: provider),
                URLQueryItem(name: "id", value: anime.id)
            ])
            if episodes.isEmpty {
                error = "ما لقيناش حلقات لهذا الأنمي فهاد المصدر."
            }
        } catch { self.error = error.localizedDescription }
    }

    func select(_ episode: Episode, provider: String) async {
        guard let anime = selected else { return }
        selectedEpisode = episode
        streams = []
        busyStreams = true
        defer { busyStreams = false }
        do {
            streams = try await request("streams", params: [
                URLQueryItem(name: "provider", value: provider),
                URLQueryItem(name: "id", value: anime.id),
                URLQueryItem(name: "episode", value: episode.number),
                URLQueryItem(name: "type", value: anime.type ?? "SERIES")
            ])
            if streams.isEmpty {
                error = "المصدر ما رجّعش رابط فيديو. جرّب حلقة أو مصدر آخر."
            }
        } catch { self.error = error.localizedDescription }
    }

    func play(_ stream: Stream) {
        guard let url = URL(string: stream.playableURL),
              ["http", "https"].contains(url.scheme?.lowercased() ?? "") else {
            error = "رابط الفيديو غير صالح."
            return
        }
        player?.pause()
        playingStream = stream
        // Some HLS providers require the HTTP Referer on playlist/segment requests.
        // HTTPHeaderFieldsKey is unsupported by Apple's public API; use only for
        // this sideloaded build, and fall back to VLC if the provider still rejects it.
        let item: AVPlayerItem
        if stream.playback_url == nil, let headers = stream.headers, !headers.isEmpty {
            let asset = AVURLAsset(url: url, options: ["AVURLAssetHTTPHeaderFieldsKey": headers])
            item = AVPlayerItem(asset: asset)
        } else {
            item = AVPlayerItem(url: url)
        }
        player = AVPlayer(playerItem: item)
        showPlayer = true
    }

    func dismissPlayer() {
        player?.pause()
        player = nil
        playingStream = nil
    }
}

private enum AnimeTab: String {
    case discover, search, categories, favorites
}

struct FavoriteEntry: Codable, Hashable, Identifiable {
    let anime: Anime
    let provider: String
    var id: String { provider + "|" + anime.id }
}

@MainActor final class FavoriteLibrary: ObservableObject {
    @Published private(set) var entries: [FavoriteEntry] = []
    private let key = "anilandar.favorites.v2"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let list = try? JSONDecoder().decode([FavoriteEntry].self, from: data) {
            entries = list
        } else if let data = UserDefaults.standard.data(forKey: "aniFavoritesV1"),
                  let old = try? JSONDecoder().decode([Anime].self, from: data) {
            entries = old.map { FavoriteEntry(anime: $0, provider: "hianime") }
            save()
        }
    }

    func contains(_ anime: Anime, provider: String) -> Bool {
        entries.contains { $0.anime.id == anime.id && $0.provider == provider }
    }

    func toggle(_ anime: Anime, provider: String) {
        let item = FavoriteEntry(anime: anime, provider: provider)
        if let existing = entries.firstIndex(where: { $0.id == item.id }) {
            entries.remove(at: existing)
        } else {
            entries.insert(item, at: 0)
        }
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(entries) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}

struct AnimeRoute: Hashable {
    let anime: Anime
    let provider: String
}

struct ContentView: View {
    @StateObject private var store = AnimeStore()
    @State private var currentTab: AnimeTab = .discover
    @State private var searchText = ""
    @State private var provider = "hianime"
    @State private var showAbout = false
    @State private var showDonate = false
    @State private var selectedGenre = "action"
    @State private var navigationPath: [AnimeRoute] = []
    @State private var activeSource = "hianime"
    @StateObject private var favorites = FavoriteLibrary()
    @Environment(\.openURL) private var openURL

    private func isFavorite(_ anime: Anime, source: String) -> Bool {
        favorites.contains(anime, provider: source)
    }

    private func toggleFavorite(_ anime: Anime, source: String) {
        favorites.toggle(anime, provider: source)
    }

    private func openAnime(_ anime: Anime, source: String? = nil) {
        let chosen = source ?? provider
        activeSource = chosen
        navigationPath.append(AnimeRoute(anime: anime, provider: chosen))
        // The destination owns an isolated DetailSession: no stale episodes across pages.
    }

    private func startSearch() {
        currentTab = .search
        Task { await store.search(searchText, provider: provider) }
    }

    private func openInVLC(_ stream: Stream) {
        var parts = URLComponents()
        parts.scheme = "vlc-x-callback"
        parts.host = "x-callback-url"
        parts.path = "/stream"
        parts.queryItems = [URLQueryItem(name: "url", value: stream.playableURL)]
        guard let url = parts.url else {
            store.error = "ما قدرناش نوجد رابط VLC."
            return
        }
        openURL(url) { accepted in
            if !accepted { store.error = "باش تستعمل VLC، ثبّت VLC for Mobile من App Store." }
        }
    }

    var body: some View {
        NavigationStack(path: $navigationPath) {
            ZStack(alignment: .bottom) {
                ambientBackground
                ScrollView {
                    VStack(alignment: .leading, spacing: 26) {
                        topBar
                        switch currentTab {
                        case .discover: discoveryPage
                        case .search: searchPage
                        case .categories: categoriesPage
                        case .favorites: favoritesPage
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 16)
                    .padding(.bottom, 116)
                }
                .scrollIndicators(.hidden)
                bottomNavigation
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: AnimeRoute.self) { route in
                AnimeDetailPage(route: route, favorites: favorites)
                    .id(route.provider + "|" + route.anime.id)
            }
        }
        .preferredColorScheme(.dark)
        .tint(Style.accent)
        .alert("مشكلة في التطبيق", isPresented: Binding(
            get: { store.error != nil },
            set: { if !$0 { store.error = nil } }
        )) {
            Button("حسناً", role: .cancel) { store.error = nil }
        } message: { Text(store.error ?? "") }
        .fullScreenCover(isPresented: $store.showPlayer, onDismiss: { store.dismissPlayer() }) {
            playbackScreen
        }
        .sheet(isPresented: $showAbout) { aboutSheet }
        .sheet(isPresented: $showDonate) { donationSheet }
        .task { await store.discover(provider: provider) }
        .onChange(of: provider) { _, updated in
            if navigationPath.isEmpty {
                store.resetForProvider()
                Task { await store.discover(provider: updated) }
            }
        }
        .onChange(of: navigationPath.count) { _, count in
            if count == 0 {
                store.selected = nil
                store.selectedEpisode = nil
                store.streams = []
            }
        }
    }

    private var ambientBackground: some View {
        ZStack {
            Style.background
            RadialGradient(colors: [Style.accent.opacity(0.19), .clear],
                           center: .topTrailing, startRadius: 0, endRadius: 460)
            RadialGradient(colors: [Color(red: 0.25, green: 0.20, blue: 0.62).opacity(0.27), .clear],
                           center: .bottomLeading, startRadius: 20, endRadius: 450)
        }.ignoresSafeArea()
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Menu {
                Button { currentTab = .discover } label: { Label("الرئيسية", systemImage: "house") }
                Button { currentTab = .search } label: { Label("بحث", systemImage: "magnifyingglass") }
                Button { showCategories() } label: { Label("الأقسام", systemImage: "square.grid.2x2") }
                Button { currentTab = .favorites } label: { Label("المفضلة", systemImage: "heart") }
                Divider()
                Button { showAbout = true } label: { Label("حول Anilandar", systemImage: "info.circle") }
                Button { showDonate = true } label: { Label("Donate / دعم", systemImage: "gift") }
            } label: {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .glassEffect(.regular, in: .rect(cornerRadius: 13))
            }
            .accessibilityIdentifier("hamburgerMenu")
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Image(systemName: "play.rectangle.fill")
                        .font(.system(size: 25))
                        .foregroundStyle(Style.accent)
                    Text("ANI")
                        .foregroundStyle(.white)
                    + Text("LANDAR")
                        .foregroundStyle(Style.accent)
                }
                .font(.system(size: 23, weight: .black, design: .rounded))
                Text("عالم الأنمي بين يديك")
                    .font(.system(size: 12))
                    .foregroundStyle(Style.muted)
            }
            Spacer()
            Menu {
                Button("HiAnime") { provider = "hianime" }
                Button("Anime3rb") { provider = "anime3rb" }
                Button("AnimeSlayer") { provider = "anime_slayer" }
                Button("Animeify") { provider = "animeify" }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "square.stack.3d.up.fill")
                    Text(provider == "hianime" ? "HiAnime" :
                         provider == "anime3rb" ? "Anime3rb" :
                         provider == "anime_slayer" ? "AnimeSlayer" : "Animeify")
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 11)
                .background(.white.opacity(0.10), in: Capsule())
            }
        }
    }

    private var discoveryPage: some View {
        VStack(alignment: .leading, spacing: 26) {
            if let featured = store.featured.first {
                featuredBanner(featured)
            } else {
                welcomeBanner
            }
            HStack {
                sectionTitle("الأنمي الرائج", subtitle: "اكتشف أنميات تستاهل المشاهدة")
                Spacer()
                Button("بحث") { currentTab = .search }
                    .font(.subheadline.bold())
                    .foregroundStyle(Style.accent)
            }

            if store.busyDiscovery {
                ProgressView("كنوجد الأنميات...")
                    .frame(maxWidth: .infinity, minHeight: 160)
            } else if store.featured.isEmpty {
                emptyMessage("ما قدرناش نجيبو الرائج دابا", symbol: "wifi.exclamationmark",
                             details: "البحث باقي خدام. جرّب تكتب اسم الأنمي.")
            } else {
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: 14) {
                        ForEach(store.featured) { anime in
                            AnimePosterCard(anime: anime)
                                .frame(width: 150)
                                .onTapGesture { openAnime(anime) }
                        }
                    }
                    .padding(.vertical, 4)
                }
                .scrollIndicators(.hidden)

                sectionTitle("اختيارات أخرى", subtitle: "كمّل اكتشاف عالم الأنمي")
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 18) {
                    ForEach(store.featured.dropFirst().prefix(12)) { anime in
                        Button { openAnime(anime) } label: {
                            AnimePosterCard(anime: anime)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var welcomeBanner: some View {
        ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 27)
                .fill(LinearGradient(
                    colors: [Color(red: 0.35, green: 0.14, blue: 0.55), Style.background, Color(red: 0.18, green: 0.09, blue: 0.34)],
                    startPoint: .topTrailing, endPoint: .bottomLeading))
            Image(systemName: "sparkles.tv.fill")
                .font(.system(size: 150))
                .foregroundStyle(Style.accent.opacity(0.16))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(16)
            VStack(alignment: .leading, spacing: 14) {
                Text("ANIME PREMIERE")
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .tracking(3)
                    .foregroundStyle(Style.accent)
                Spacer()
                Text("كل حكاية تبدأ\nبحلقة واحدة.")
                    .font(.system(size: 32, weight: .black))
                    .foregroundStyle(.white)
                Text("ابحث عن الأنمي المفضل ديالك واستمتع بالحلقات.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.78))
                Button {
                    currentTab = .search
                } label: {
                    Label("ابحث عن أنمي", systemImage: "magnifyingglass")
                        .font(.subheadline.bold())
                        .foregroundStyle(.black)
                        .padding(.horizontal, 18).padding(.vertical, 12)
                        .background(Style.accent, in: Capsule())
                }
            }
            .padding(23)
        }
        .frame(height: 350)
        .overlay(RoundedRectangle(cornerRadius: 27).stroke(.white.opacity(0.10)))
    }

    private func featuredBanner(_ anime: Anime) -> some View {
        ZStack(alignment: .bottomLeading) {
            PosterArtwork(anime: anime, layout: .wide)
                .frame(height: 370)
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.12), location: 0),
                    .init(color: .black.opacity(0.38), location: 0.38),
                    .init(color: Style.background.opacity(0.96), location: 1)
                ],
                startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 10) {
                Label("اختيار اليوم", systemImage: "flame.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Style.accent)
                Spacer()
                Text(anime.title)
                    .font(.system(size: 29, weight: .black))
                    .foregroundStyle(.white)
                    .lineLimit(3)
                Text("أنمي • مشاهدة مباشرة • حلقات")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.75))
                HStack(spacing: 10) {
                    Button { openAnime(anime) } label: {
                        Label("شوف الحلقات", systemImage: "play.fill")
                            .font(.subheadline.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(Style.accent, in: RoundedRectangle(cornerRadius: 13))
                            .foregroundStyle(.black)
                    }
                    Button { toggleFavorite(anime, source: provider) } label: {
                        Image(systemName: isFavorite(anime, source: provider) ? "checkmark" : "plus")
                            .font(.title3.bold())
                            .frame(width: 50, height: 45)
                            .foregroundStyle(.white)
                            .background(.white.opacity(0.20), in: RoundedRectangle(cornerRadius: 13))
                    }
                }
            }
            .padding(21)
        }
        .frame(height: 370)
        .clipShape(RoundedRectangle(cornerRadius: 25))
        .overlay(RoundedRectangle(cornerRadius: 25).stroke(.white.opacity(0.10)))
    }

    private var searchPage: some View {
        VStack(alignment: .leading, spacing: 22) {
            sectionTitle("قلّب على الأنمي", subtitle: "آلاف الحكايات في بلاصة وحدة")
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(Style.accent)
                TextField("مثلاً: One Piece, Naruto...", text: $searchText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onSubmit(startSearch)
                    .foregroundStyle(.white)
                if !searchText.isEmpty {
                    Button { startSearch() } label: {
                        Image(systemName: "arrow.up")
                            .font(.subheadline.bold())
                            .foregroundStyle(.black)
                            .frame(width: 32, height: 32)
                            .background(Style.accent, in: Circle())
                    }
                }
            }
            .padding(14)
            .glassEffect(.regular, in: .rect(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(.white.opacity(0.10)))

            if store.busySearch {
                ProgressView("كنقلب...")
                    .frame(maxWidth: .infinity, minHeight: 170)
            } else if store.results.isEmpty {
                emptyMessage("اكتشف شي أنمي زوين", symbol: "magnifyingglass",
                             details: "كتب اسم الأنمي لفوق وضغط بحث.")
            } else {
                HStack {
                    Text("نتائج البحث")
                        .font(.title3.bold())
                    Spacer()
                    Text("\(store.results.count) أنمي")
                        .font(.caption)
                        .foregroundStyle(Style.muted)
                }
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 18) {
                    ForEach(store.results) { anime in
                        Button { openAnime(anime) } label: { AnimePosterCard(anime: anime) }
                            .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private let allGenres: [(slug: String, label: String, symbol: String)] = [
        ("action", "أكشن", "bolt.fill"),
        ("adventure", "مغامرات", "safari.fill"),
        ("fantasy", "فانتازيا", "sparkles"),
        ("comedy", "كوميديا", "face.smiling.fill"),
        ("romance", "رومانسي", "heart.fill"),
        ("drama", "دراما", "theatermasks.fill"),
        ("sci-fi", "خيال علمي", "moon.stars.fill"),
        ("mystery", "غموض", "eye.fill"),
        ("sports", "رياضة", "figure.run"),
        ("horror", "رعب", "flame.fill")
    ]

    private func showCategories() {
        currentTab = .categories
        Task { await store.browse(provider: provider, genre: selectedGenre) }
    }

    private var categoriesPage: some View {
        VStack(alignment: .leading, spacing: 20) {
            sectionTitle("الأقسام", subtitle: "اختار النوع اللي كيعجبك")
            if provider != "hianime" {
                emptyMessage("الأقسام متوفرة حالياً مع HiAnime",
                             symbol: "square.stack.3d.up.slash",
                             details: "بدّل المصدر إلى HiAnime باش تشوف تصنيفات حقيقية.")
                Button("استعمل HiAnime") {
                    provider = "hianime"
                    Task { await store.browse(provider: "hianime", genre: selectedGenre) }
                }.buttonStyle(.borderedProminent)
            } else {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(allGenres, id: \.slug) { genre in
                        Button {
                            selectedGenre = genre.slug
                            Task { await store.browse(provider: provider, genre: genre.slug) }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: genre.symbol).foregroundStyle(Style.accent)
                                Text(genre.label).font(.subheadline.bold())
                                Spacer()
                            }
                            .padding(13)
                            .frame(maxWidth: .infinity, minHeight: 55)
                            .glassEffect(.regular, in: .rect(cornerRadius: 16))
                            .overlay {
                                RoundedRectangle(cornerRadius: 16)
                                    .stroke(selectedGenre == genre.slug ? Style.accent : .white.opacity(0.07))
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                if store.genreLoading {
                    ProgressView("جاري تحميل التصنيف...")
                        .frame(maxWidth: .infinity, minHeight: 150)
                } else if store.genreResults.isEmpty {
                    emptyMessage("ما كايناش نتائج دابا", symbol: "film.stack",
                                 details: "جرّب قسم آخر.")
                } else {
                    sectionTitle("أنميات " + (allGenres.first { $0.slug == selectedGenre }?.label ?? ""),
                                 subtitle: "\(store.genreResults.count) نتيجة")
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                        ForEach(store.genreResults) { anime in
                            Button { openAnime(anime) } label: { AnimePosterCard(anime: anime) }
                                .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private var aboutSheet: some View {
        NavigationStack {
            ZStack {
                Style.background.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 17) {
                        Image(systemName: "sparkles.tv.fill")
                            .font(.system(size: 55))
                            .foregroundStyle(Style.accent)
                        Text("Anilandar").font(.system(size: 30, weight: .black))
                        Text("تطبيق لاكتشاف الأنمي ومشاهدة الحلقات بواجهة عربية.")
                            .multilineTextAlignment(.center)
                            .foregroundStyle(Style.muted)
                        LabeledContent("Version", value:
                            Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.5.0")
                        LabeledContent("Build", value:
                            Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1")
                        LabeledContent("Platform", value: "iOS 26+")
                        Text("بعض مصادر الفيديو خارجية وقد تتوقف أو تحتاج تحديثاً. التطبيق غير تابع لخدمات الأنمي المذكورة.")
                            .font(.caption).foregroundStyle(Style.muted)
                    }
                    .padding(24)
                    .glassEffect(.regular, in: .rect(cornerRadius: 25))
                    .padding(18)
                }
            }
            .navigationTitle("حول التطبيق")
            .toolbar { ToolbarItem(placement: .topBarTrailing) {
                Button("إغلاق") { showAbout = false }
            }}
        }
        .presentationDragIndicator(.visible)
    }

    private var donationSheet: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Image(systemName: "heart.circle.fill")
                    .font(.system(size: 75))
                    .foregroundStyle(Style.accent)
                Text("دعم Anilandar").font(.title.bold())
                Text("شكراً على رغبتك فدعم التطبيق ❤️")
                    .multilineTextAlignment(.center)
                Text("وسيلة Donate مازال ما تربطاتش، وما كنقبلوش تحويلات أو دفعات من داخل التطبيق حالياً. من بعد نضيفو رابط آمن تختارو نتا.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Style.muted)
            }
            .padding(28)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Style.background.ignoresSafeArea())
            .navigationTitle("Donate")
            .toolbar { ToolbarItem(placement: .topBarTrailing) {
                Button("إغلاق") { showDonate = false }
            }}
        }
        .presentationDragIndicator(.visible)
    }

    private var favoritesPage: some View {
        VStack(alignment: .leading, spacing: 20) {
            sectionTitle("المفضلة ديالي", subtitle: "الأنميات اللي زدتي للمكتبة")
            if favorites.entries.isEmpty {
                emptyMessage("المفضلة خاوية", symbol: "heart",
                             details: "زيد الأنميات اللي بغيتي من زر القلب.")
            } else {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 18) {
                    ForEach(favorites.entries) { entry in
                        Button { openAnime(entry.anime, source: entry.provider) } label: {
                            AnimePosterCard(anime: entry.anime)
                        }.buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func animeDetails(_ anime: Anime) -> some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack {
                Button {
                    if !navigationPath.isEmpty { navigationPath.removeLast() }
                } label: {
                    Label("رجوع", systemImage: "chevron.right")
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                        .padding(11)
                        .background(.white.opacity(0.13), in: Capsule())
                }
                Spacer()
                Button { toggleFavorite(anime, source: provider) } label: {
                    Image(systemName: isFavorite(anime, source: activeSource) ? "heart.fill" : "heart")
                        .font(.title3)
                        .foregroundStyle(isFavorite(anime, source: activeSource) ? Style.accent : .white)
                        .frame(width: 44, height: 44)
                        .background(.white.opacity(0.13), in: Circle())
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)

            ZStack(alignment: .bottomLeading) {
                PosterArtwork(anime: anime, layout: .wide)
                    .frame(height: 240)
                LinearGradient(colors: [.clear, Style.background], startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 7) {
                    Text("ANILANDAR • SERIES")
                        .font(.caption2.bold())
                        .tracking(2)
                        .foregroundStyle(Style.accent)
                    Text(anime.title)
                        .font(.system(size: 30, weight: .black))
                        .lineLimit(3)
                    if let score = anime.score, score != "N/A", !score.isEmpty {
                        Label(score, systemImage: "star.fill")
                            .font(.caption.bold())
                            .foregroundStyle(.yellow)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 14)
            }
            .frame(height: 250)

            VStack(alignment: .leading, spacing: 16) {
                if let synopsis = anime.synopsis, !synopsis.isEmpty {
                    Text(synopsis).font(.subheadline).foregroundStyle(Style.muted).lineLimit(5)
                }
                HStack(spacing: 8) {
                    Label("قائمة الحلقات", systemImage: "play.rectangle.on.rectangle.fill")
                        .font(.title3.bold())
                    Spacer()
                    Text("\(store.episodes.count) حلقة")
                        .font(.caption)
                        .foregroundStyle(Style.muted)
                }
                if store.busyEpisodes {
                    ProgressView("كنحمّل الحلقات...")
                        .frame(maxWidth: .infinity, minHeight: 140)
                } else if store.episodes.isEmpty {
                    emptyMessage("ما كايناش حلقات دابا", symbol: "film.stack",
                                 details: "جرّب مصدر آخر من الصفحة الرئيسية.")
                } else {
                    LazyVStack(spacing: 9) {
                        ForEach(store.episodes) { episode in
                            VStack(spacing: 9) {
                                episodeCard(episode)
                                if store.selectedEpisode?.id == episode.id {
                                    qualityPanel(episode)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 45)
        }
    }

    private func episodeCard(_ episode: Episode) -> some View {
        Button {
            Task { await store.select(episode, provider: activeSource) }
        } label: {
            HStack(spacing: 13) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11)
                        .fill(Style.accent.opacity(0.14))
                    Image(systemName: "play.fill")
                        .foregroundStyle(Style.accent)
                }
                .frame(width: 54, height: 54)
                VStack(alignment: .leading, spacing: 5) {
                    Text("الحلقة \(episode.display_num)")
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                    if let title = episode.title, !title.isEmpty {
                        Text(title).font(.caption).foregroundStyle(Style.muted).lineLimit(1)
                    } else {
                        Text("اضغط لاختيار سيرفر التشغيل")
                            .font(.caption).foregroundStyle(Style.muted)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: store.selectedEpisode?.id == episode.id ? "checkmark.circle.fill" : "chevron.left")
                    .foregroundStyle(store.selectedEpisode?.id == episode.id ? Style.accent : Style.muted)
            }
            .padding(11)
            .background(store.selectedEpisode?.id == episode.id ? Style.accent.opacity(0.08) : Style.surface,
                        in: RoundedRectangle(cornerRadius: 17))
            .overlay(RoundedRectangle(cornerRadius: 17)
                .stroke(store.selectedEpisode?.id == episode.id ? Style.accent.opacity(0.42) : .white.opacity(0.06)))
        }
        .buttonStyle(.plain)
    }

    private func qualityPanel(_ episode: Episode) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Label("تشغيل الحلقة \(episode.display_num)", systemImage: "play.circle.fill")
                    .font(.headline.bold())
                    .foregroundStyle(Style.accent)
                Spacer()
                if store.busyStreams { ProgressView().tint(Style.accent) }
            }
            Text("اختار الجودة، أو جرّب VLC إذا كان المشغل المدمج ما كيشغّلش الرابط.")
                .font(.caption)
                .foregroundStyle(Style.muted)

            if !store.busyStreams && store.streams.isEmpty {
                HStack(spacing: 12) {
                    Text("ما لقيتش سيرفر فيديو صالح.")
                        .font(.caption)
                        .foregroundStyle(Style.muted)
                    Spacer()
                    Button("عاود المحاولة") {
                        Task { await store.select(episode, provider: activeSource) }
                    }
                    .font(.caption.bold())
                    .foregroundStyle(Style.accent)
                }
            }
            ForEach(store.streams) { stream in
                HStack(spacing: 10) {
                    Button {
                        store.play(stream)
                    } label: {
                        Label(stream.name, systemImage: "play.fill")
                            .font(.subheadline.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .foregroundStyle(.black)
                            .background(Style.accent, in: RoundedRectangle(cornerRadius: 12))
                    }
                    Button { openInVLC(stream) } label: {
                        Label("VLC", systemImage: "play.rectangle")
                            .font(.subheadline.bold())
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .foregroundStyle(.white)
                            .background(.white.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))
                    }
                }
            }
        }
        .padding(16)
        .glassEffect(.regular, in: .rect(cornerRadius: 19))
        .overlay(RoundedRectangle(cornerRadius: 19).stroke(Style.accent.opacity(0.30)))
    }

    private var playbackScreen: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 16) {
                HStack {
                    Button {
                        store.showPlayer = false
                    } label: {
                        Label("إغلاق", systemImage: "xmark.circle.fill")
                            .foregroundStyle(.white)
                    }
                    Spacer()
                    if let stream = store.playingStream {
                        Button { openInVLC(stream) } label: {
                            Label("فتح في VLC", systemImage: "arrow.up.right.square")
                                .foregroundStyle(Style.accent)
                        }
                    }
                }
                .padding(20)
                if let player = store.player {
                    VideoPlayer(player: player)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .onAppear { player.play() }
                        .onDisappear { player.pause() }
                } else {
                    ProgressView()
                }
                Text("إلا بقى الفيديو كيدور بلا تشغيل، جرّب VLC أو سيرفر آخر.")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.68))
                    .padding(.bottom, 24)
            }
        }
    }

    private func sectionTitle(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Capsule().fill(Style.accent).frame(width: 4, height: 21)
                Text(title).font(.system(size: 22, weight: .black))
            }
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(Style.muted)
        }
    }

    private func emptyMessage(_ title: String, symbol: String, details: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 44, weight: .ultraLight))
                .foregroundStyle(Style.accent.opacity(0.80))
            Text(title).font(.headline.bold())
            Text(details).font(.subheadline).foregroundStyle(Style.muted).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 44)
        .padding(.horizontal, 20)
        .background(Style.surface, in: RoundedRectangle(cornerRadius: 22))
    }

    private var bottomNavigation: some View {
        HStack(spacing: 6) {
            tabButton(.discover, title: "اكتشف", icon: "house.fill")
            tabButton(.search, title: "بحث", icon: "magnifyingglass")
            tabButton(.categories, title: "أقسام", icon: "square.grid.2x2.fill")
            tabButton(.favorites, title: "المفضلة", icon: "heart.fill")
        }
        .padding(7)
        .glassEffect(.regular, in: .capsule)
        .overlay(Capsule().stroke(.white.opacity(0.14)))
        .padding(.horizontal, 30)
        .padding(.bottom, 8)
    }

    private func tabButton(_ tab: AnimeTab, title: String, icon: String) -> some View {
        let active = currentTab == tab
        return Button {
            withAnimation(.easeInOut(duration: 0.20)) { currentTab = tab }
            if tab == .categories {
                Task { await store.browse(provider: provider, genre: selectedGenre) }
            }
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .semibold))
                Text(title)
                    .font(.system(size: 10, weight: .bold))
            }
            .foregroundStyle(active ? .black : .white.opacity(0.75))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(active ? Style.accent : .clear, in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

private struct AnimePosterCard: View {
    let anime: Anime

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack(alignment: .topLeading) {
                PosterArtwork(anime: anime, layout: .portrait)
                    .frame(height: 205)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                Text("ANIME")
                    .font(.system(size: 9, weight: .heavy, design: .rounded))
                    .tracking(1)
                    .foregroundStyle(.black)
                    .padding(.horizontal, 9).padding(.vertical, 6)
                    .background(Style.accent, in: Capsule())
                    .padding(9)
            }
            Text(anime.title)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("شاهد الحلقات")
                .font(.system(size: 11))
                .foregroundStyle(Style.muted)
        }
    }
}

private struct PosterArtwork: View {
    enum Layout { case wide, portrait }
    let anime: Anime
    let layout: Layout

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                LinearGradient(
                    colors: [Color(red: 0.37, green: 0.16, blue: 0.54),
                             Color(red: 0.14, green: 0.10, blue: 0.30),
                             Style.background],
                    startPoint: .topLeading, endPoint: .bottomTrailing)
                if let url = anime.poster {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let image):
                            image.resizable()
                                .scaledToFill()
                                .frame(width: geometry.size.width, height: geometry.size.height)
                                .clipped()
                        case .empty, .failure:
                            placeholder
                        @unknown default:
                            placeholder
                        }
                    }
                } else {
                    placeholder
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .clipped()
        }
    }

    private var placeholder: some View {
        VStack(spacing: 12) {
            Image(systemName: "sparkles.tv.fill")
                .font(.system(size: layout == .wide ? 84 : 52, weight: .ultraLight))
                .foregroundStyle(Style.accent.opacity(0.53))
            if layout == .portrait {
                Text("ANI ARABIC")
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .tracking(2)
                    .foregroundStyle(.white.opacity(0.55))
            }
        }
    }
}
