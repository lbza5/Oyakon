import SwiftUI
import AVKit

struct Anime: Codable, Identifiable, Hashable {
    let id: String
    let title_en: String
    let title_ar: String?
    let thumbnail: String?
    let type: String?
    var title: String { (title_ar?.isEmpty == false ? title_ar : nil) ?? title_en }
}
struct Episode: Codable, Identifiable, Hashable {
    let number: String
    let display_num: Int
    let title: String?
    var id: String { number }
}
struct Stream: Codable, Identifiable { let name: String; let url: String; var id: String { name + url } }

@MainActor final class AnimeStore: ObservableObject {
    @AppStorage("apiURL") var apiURL = "http://127.0.0.1:8765"
    @Published var anime: [Anime] = []
    @Published var episodes: [Episode] = []
    @Published var streams: [Stream] = []
    @Published var loading = false
    @Published var error: String?
    @Published var selected: Anime?
    @Published var selectedEpisode: Episode?
    @Published var player: AVPlayer?
    @Published var showPlayer = false
    private func fetch<T: Decodable>(_ route: String) async throws -> T {
        guard let base = URL(string: apiURL), let url = URL(string: route, relativeTo: base) else { throw URLError(.badURL) }
        let (data, response) = try await URLSession.shared.data(from: url)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(T.self, from: data)
    }
    func search(_ text: String, provider: String) async {
        guard !text.isEmpty else { return }
        loading = true; defer { loading = false }
        do {
            let q = text.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? text
            anime = try await fetch("/search?provider=\(provider)&q=\(q)")
        } catch { self.error = error.localizedDescription }
    }
    func load(_ anime: Anime, provider: String) async {
        selected = anime; episodes = []; streams = []
        loading = true; defer { loading = false }
        do {
            let id = anime.id.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? anime.id
            episodes = try await fetch("/episodes?provider=\(provider)&id=\(id)")
        } catch { self.error = error.localizedDescription }
    }
    func loadStreams(_ episode: Episode, provider: String) async {
        guard let anime = selected else { return }
        selectedEpisode = episode; streams = []
        loading = true; defer { loading = false }
        do {
            func enc(_ value: String) -> String { value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? value }
            streams = try await fetch("/streams?provider=\(provider)&id=\(enc(anime.id))&episode=\(enc(episode.number))&type=\(enc(anime.type ?? "SERIES"))")
        } catch { self.error = error.localizedDescription }
    }
    func play(_ stream: Stream) {
        guard let url = URL(string: stream.url), ["http", "https"].contains(url.scheme?.lowercased() ?? "") else { error = "رابط غير صالح"; return }
        player = AVPlayer(url: url)
        showPlayer = true
        player?.play()
    }
}

struct ContentView: View {
    @StateObject private var store = AnimeStore()
    @State private var query = ""
    @State private var provider = "anime3rb"
    @State private var settings = false
    @AppStorage("apiURL") private var apiURL = "http://127.0.0.1:8765"
    @State private var apiInput = ""
    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(colors: [.black, Color(red: 0.10, green: 0.08, blue: 0.24), .black], startPoint: .topLeading, endPoint: .bottomTrailing).ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Text("اكتشف عالم الأنمي").font(.largeTitle.bold()).foregroundStyle(.white)
                        HStack {
                            TextField("ابحث عن أنمي...", text: $query).submitLabel(.search).onSubmit { Task { await store.search(query, provider: provider) } }
                            Button { Task { await store.search(query, provider: provider) } } label: { Image(systemName: "magnifyingglass") }
                        }.padding().glassEffect(.regular, in: .rect(cornerRadius: 20))
                        Picker("المصدر", selection: $provider) {
                            Text("Anime3rb").tag("anime3rb")
                            Text("AnimeSlayer").tag("anime_slayer")
                            Text("HiAnime").tag("hianime")
                            Text("Animeify").tag("animeify")
                        }.pickerStyle(.menu).tint(.white)
                        if store.loading { ProgressView().tint(.white) }
                        if let selected = store.selected {
                            Button("← الرجوع للنتائج") { store.selected = nil; store.episodes = []; store.streams = [] }.foregroundStyle(.cyan)
                            Text(selected.title).font(.title2.bold())
                            ForEach(store.episodes) { ep in
                                Button { Task { await store.loadStreams(ep, provider: provider) } } label: {
                                    HStack { Text("الحلقة \(ep.display_num)"); Spacer(); Image(systemName: "play.circle") }
                                        .padding().frame(maxWidth: .infinity).glassEffect(.regular, in: .rect(cornerRadius: 16))
                                }.tint(.white)
                            }
                            if !store.streams.isEmpty {
                                Text("اختر الجودة").font(.headline)
                                ForEach(store.streams) { stream in
                                    Button(stream.name) { store.play(stream) }.buttonStyle(.borderedProminent)
                                }
                            }
                        } else {
                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                                ForEach(store.anime) { anime in
                                    Button { Task { await store.load(anime, provider: provider) } } label: {
                                        VStack(alignment: .leading) {
                                            AsyncImage(url: URL(string: anime.thumbnail ?? "")) { image in image.resizable().scaledToFill() } placeholder: { Rectangle().fill(.white.opacity(0.1)).overlay { Image(systemName: "film") } }
                                                .frame(height: 185).frame(maxWidth: .infinity).clipped().clipShape(RoundedRectangle(cornerRadius: 16))
                                            Text(anime.title).font(.subheadline.bold()).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
                                        }.padding(8).glassEffect(.regular, in: .rect(cornerRadius: 20))
                                    }.tint(.white)
                                }
                            }
                        }
                    }.padding()
                }
            }
            .foregroundStyle(.white)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { apiInput = apiURL; settings = true } label: { Image(systemName: "gearshape") } } }
            .alert("خطأ", isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) { Button("حسناً", role: .cancel) { store.error = nil } } message: { Text(store.error ?? "") }
            .sheet(isPresented: $settings) {
                NavigationStack { Form { Section("عنوان API") { TextField("https://your-server.example", text: $apiInput).textInputAutocapitalization(.never).keyboardType(.URL) }
                    Text("خاص API يكون خدام ويمكن للـ iPhone يوصل ليه. استعمل HTTPS لسيرفر بعيد.")
                }.navigationTitle("الإعدادات").toolbar { Button("حفظ") { apiURL = apiInput.trimmingCharacters(in: .whitespacesAndNewlines); settings = false } } }
            }
            .fullScreenCover(isPresented: $store.showPlayer, onDismiss: { store.player?.pause() }) {
                ZStack(alignment: .topTrailing) { Color.black.ignoresSafeArea(); if let player = store.player { VideoPlayer(player: player).ignoresSafeArea() }; Button("إغلاق") { store.showPlayer = false }.padding(30).buttonStyle(.borderedProminent) }
            }
        }.tint(.cyan)
    }
}
