import SwiftUI
import AVKit
import UIKit

/// Independent per-screen state: navigating back never reuses another anime's
/// episodes or the previous selected streaming link.
@MainActor
final class DetailSession: ObservableObject {
    @Published var episodes: [Episode] = []
    @Published var selectedEpisode: Episode?
    @Published var streams: [Stream] = []
    @Published var loadingEpisodes = false
    @Published var loadingStreams = false
    @Published var alertText: String?
    @Published var player: AVPlayer?
    @Published var showPlayer = false
    @Published var playerNote: String?

    private let origin = URL(string: "https://ani-arabic-api.onrender.com")!
    private var requestedEpisodeID: String?

    private func fetch<T: Decodable>(_ endpoint: String, params: [URLQueryItem]) async throws -> T {
        var c = URLComponents(url: origin.appendingPathComponent(endpoint), resolvingAgainstBaseURL: false)
        c?.queryItems = params
        guard let url = c?.url else { throw URLError(.badURL) }
        var req = URLRequest(url: url)
        req.timeoutInterval = 55
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw NSError(domain: "Anilandar", code: 1, userInfo: [NSLocalizedDescriptionKey: "السيرفر ما جاوبش."])
        }
        guard (200...299).contains(http.statusCode) else {
            let message = (try? JSONDecoder().decode(DetailError.self, from: data))?.detail
            throw NSError(domain: "Anilandar", code: http.statusCode, userInfo: [
                NSLocalizedDescriptionKey: message ?? "تعذر الاتصال بالسيرفر (\(http.statusCode))."
            ])
        }
        do { return try JSONDecoder().decode(T.self, from: data) }
        catch { throw NSError(domain: "Anilandar", code: 2, userInfo: [
            NSLocalizedDescriptionKey: "السيرفر رجع بيانات غير مفهومة. عاود المحاولة."
        ]) }
    }

    func load(route: AnimeRoute) async {
        loadingEpisodes = true
        selectedEpisode = nil
        episodes = []
        streams = []
        defer { loadingEpisodes = false }
        do {
            episodes = try await fetch("episodes", params: [
                .init(name: "provider", value: route.provider),
                .init(name: "id", value: route.anime.id)
            ])
            if episodes.isEmpty { alertText = "ما لقيناش حلقات لهذا الأنمي فالمصدر الحالي." }
        } catch { alertText = error.localizedDescription }
    }

    func select(_ ep: Episode, route: AnimeRoute) async {
        requestedEpisodeID = ep.id
        selectedEpisode = ep
        streams = []
        loadingStreams = true
        defer { if requestedEpisodeID == ep.id { loadingStreams = false } }
        do {
            let resolved: [Stream] = try await fetch("streams", params: [
                .init(name: "provider", value: route.provider),
                .init(name: "id", value: route.anime.id),
                .init(name: "episode", value: ep.number),
                .init(name: "type", value: route.anime.type ?? "SERIES")
            ])
            guard requestedEpisodeID == ep.id else { return }
            streams = resolved
            if resolved.isEmpty { alertText = "ما كاين حتى رابط تشغيل لهاد الحلقة." }
        } catch {
            guard requestedEpisodeID == ep.id else { return }
            alertText = error.localizedDescription
        }
    }

    func play(_ stream: Stream) {
        guard let url = URL(string: stream.playableURL),
              url.scheme == "https" || url.scheme == "http" else {
            alertText = "رابط الفيديو غير صالح."
            return
        }
        player?.pause()
        playerNote = nil
        // The API returns a signed HTTPS HLS proxy URL with correct MIME and
        // rewritten segment/key references. No private AVFoundation headers.
        let item = AVPlayerItem(url: url)
        player = AVPlayer(playerItem: item)
        showPlayer = true

        Task { [weak self] in
            try? await Task.sleep(for: .seconds(14))
            guard let self, self.showPlayer else { return }
            if item.status == .failed {
                self.playerNote = item.error?.localizedDescription ?? "فشل المشغل في فتح الفيديو."
            } else if self.player?.timeControlStatus == .waitingToPlayAtSpecifiedRate {
                self.playerNote = "الفيديو مازال كيتحمّل. إلا طول، جرّب VLC أو عاود فتح الحلقة."
            }
        }
    }

    func closePlayer() {
        player?.pause()
        player = nil
        showPlayer = false
        playerNote = nil
    }
}

private struct DetailError: Decodable { let detail: String? }

struct AnimeDetailPage: View {
    let route: AnimeRoute
    @ObservedObject var favorites: FavoriteLibrary
    @StateObject private var session = DetailSession()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var showFavoriteToast = false

    private let purple = Color(red: 0.78, green: 0.57, blue: 1.0)
    private let dark = Color(red: 0.08, green: 0.05, blue: 0.15)
    private let muted = Color(red: 0.75, green: 0.71, blue: 0.85)

    private var liked: Bool {
        favorites.contains(route.anime, provider: route.provider)
    }

    var body: some View {
        ScrollViewReader { reader in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    detailHeader
                    posterHeader
                    HStack {
                        Label("الحلقات", systemImage: "play.rectangle.on.rectangle")
                            .font(.title2.bold())
                        Spacer()
                        Text("\(session.episodes.count) حلقة")
                            .font(.caption).foregroundStyle(muted)
                    }
                    .padding(.horizontal, 18)

                    if session.loadingEpisodes {
                        ProgressView("جاري تحميل الحلقات")
                            .frame(maxWidth: .infinity, minHeight: 130)
                    } else if session.episodes.isEmpty {
                        Text("ما لقيتش الحلقات، جرّب مصدر آخر.")
                            .frame(maxWidth: .infinity, minHeight: 100)
                            .foregroundStyle(muted)
                    } else {
                        LazyVStack(spacing: 9) {
                            ForEach(session.episodes) { episode in
                                VStack(spacing: 0) {
                                    Button {
                                        Task { await session.select(episode, route: route) }
                                    } label: {
                                        HStack(spacing: 12) {
                                            Image(systemName: "play.circle.fill")
                                                .font(.system(size: 34))
                                                .foregroundStyle(purple)
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text("الحلقة \(episode.display_num)")
                                                    .foregroundStyle(.white)
                                                    .font(.headline)
                                                if let title = episode.title, !title.isEmpty {
                                                    Text(title)
                                                        .lineLimit(1).font(.caption)
                                                        .foregroundStyle(muted)
                                                }
                                            }
                                            Spacer()
                                            Image(systemName: session.selectedEpisode?.id == episode.id
                                                ? "chevron.up" : "chevron.down")
                                                .foregroundStyle(muted)
                                        }
                                        .padding(13)
                                    }
                                    .buttonStyle(.plain)

                                    if session.selectedEpisode?.id == episode.id {
                                        streamOptions(episode)
                                            .padding(.horizontal, 13)
                                            .padding(.bottom, 14)
                                    }
                                }
                                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 18)
                                        .stroke(session.selectedEpisode?.id == episode.id
                                            ? purple.opacity(0.55) : .white.opacity(0.08))
                                }
                                .id(episode.id)
                            }
                        }
                        .padding(.horizontal, 18)
                    }
                }
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
        }
        .foregroundStyle(.white)
        .background(dark.ignoresSafeArea())
        .toolbar(.visible, for: .navigationBar)
        .navigationBarBackButtonHidden(false)
        .navigationTitle(route.anime.title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await session.load(route: route) }
        .alert("Anilandar", isPresented: Binding(
            get: { session.alertText != nil },
            set: { if !$0 { session.alertText = nil } }
        )) {
            Button("حسناً", role: .cancel) { session.alertText = nil }
        } message: { Text(session.alertText ?? "") }
        .fullScreenCover(isPresented: $session.showPlayer, onDismiss: {
            session.closePlayer()
        }) {
            playerScreen
        }
    }

    private var detailHeader: some View {
        HStack(spacing: 12) {
            Button { dismiss() } label: {
                Label("رجوع", systemImage: "chevron.right")
                    .font(.subheadline.bold())
                    .padding(11)
                    .background(.ultraThinMaterial, in: Capsule())
            }
            Spacer()
            Button {
                favorites.toggle(route.anime, provider: route.provider)
                showFavoriteToast = true
            } label: {
                Label(liked ? "فالمفضلة" : "أضف للمفضلة",
                      systemImage: liked ? "heart.fill" : "heart")
                    .font(.subheadline.bold())
                    .foregroundStyle(liked ? purple : .white)
                    .padding(11)
                    .background(.ultraThinMaterial, in: Capsule())
            }
            .accessibilityIdentifier("favoriteButton")
        }
        .padding(.horizontal, 18)
        .padding(.top, 10)
        .overlay(alignment: .bottom) {
            if showFavoriteToast {
                Text(liked ? "تزاد للمفضلة ❤️" : "تحيد من المفضلة")
                    .font(.caption.bold())
                    .padding(.horizontal, 15).padding(.vertical, 8)
                    .background(.regularMaterial, in: Capsule())
                    .offset(y: 42)
                    .task {
                        try? await Task.sleep(for: .seconds(2))
                        showFavoriteToast = false
                    }
            }
        }
    }

    private var posterHeader: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [purple.opacity(0.32), dark], startPoint: .top, endPoint: .bottom)
            if let poster = route.anime.poster {
                AsyncImage(url: poster) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill()
                            .frame(maxWidth: .infinity, maxHeight: 260)
                            .clipped().opacity(0.65)
                    default:
                        Image(systemName: "sparkles.tv")
                            .font(.system(size: 80))
                            .foregroundStyle(purple.opacity(0.7))
                    }
                }
            }
            LinearGradient(colors: [.clear, dark.opacity(0.98)], startPoint: .center, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 9) {
                Text("ANILANDAR • \(route.provider.uppercased())")
                    .font(.caption2.bold()).tracking(2).foregroundStyle(purple)
                Text(route.anime.title)
                    .font(.system(size: 29, weight: .black))
                    .lineLimit(3)
                if let synopsis = route.anime.synopsis, !synopsis.isEmpty {
                    Text(synopsis).font(.caption).foregroundStyle(muted).lineLimit(4)
                }
            }
            .padding(20)
        }
        .frame(height: 275)
        .clipShape(RoundedRectangle(cornerRadius: 23))
        .padding(.horizontal, 18)
    }

    private func streamOptions(_ episode: Episode) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if session.loadingStreams {
                HStack { ProgressView(); Text("كنوجد روابط الحلقة...").font(.caption) }
                    .padding(12)
            } else if session.streams.isEmpty {
                HStack {
                    Text("الرابط ما توفرش، عاود المحاولة.")
                        .font(.caption).foregroundStyle(muted)
                    Spacer()
                    Button("إعادة") { Task { await session.select(episode, route: route) } }
                        .font(.caption.bold())
                }
            } else {
                Text("اختار المشغل والجودة").font(.subheadline.bold()).foregroundStyle(purple)
                ForEach(session.streams) { stream in
                    HStack(spacing: 9) {
                        Button { session.play(stream) } label: {
                            Label("تشغيل \(stream.name)", systemImage: "play.fill")
                                .frame(maxWidth: .infinity)
                                .padding(12).foregroundStyle(.black)
                                .background(purple, in: RoundedRectangle(cornerRadius: 12))
                        }
                        Button { openInVLC(stream) } label: {
                            Text("VLC").padding(12)
                                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
                        }
                    }
                    .font(.subheadline.bold())
                }
                Text("إلا ما خدمش فيديو، استعمل «نسخ الرابط» وجرّبو مباشرة فـ VLC.")
                    .font(.caption).foregroundStyle(muted)
                Button {
                    UIPasteboard.general.string = session.streams.first?.playableURL
                    session.alertText = "تنسخ رابط الفيديو. دخل لـ VLC → Network → Open Network Stream، ولسقو."
                } label: {
                    Label("نسخ رابط الفيديو للتجربة", systemImage: "doc.on.doc")
                        .font(.caption)
                }
            }
        }
    }

    private func openInVLC(_ stream: Stream) {
        var components = URLComponents()
        components.scheme = "vlc-x-callback"
        components.host = "x-callback-url"
        components.path = "/stream"
        components.queryItems = [.init(name: "url", value: stream.playableURL)]
        guard let deepLink = components.url else {
            session.alertText = "فشل إنشاء رابط VLC."
            return
        }
        openURL(deepLink) { opened in
            if !opened {
                session.alertText = "خاص VLC for Mobile يكون مثبت. تقدر تنسخ رابط الفيديو وتلصقو فـ VLC."
            }
        }
    }

    private var playerScreen: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 14) {
                HStack {
                    Button { session.showPlayer = false } label: {
                        Label("إغلاق", systemImage: "xmark.circle")
                    }
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                if let player = session.player {
                    VideoPlayer(player: player)
                        .onAppear { player.play() }
                        .onDisappear { player.pause() }
                } else { ProgressView() }
                if let note = session.playerNote {
                    Text(note).font(.callout)
                        .foregroundStyle(.yellow)
                        .multilineTextAlignment(.center)
                } else {
                    Text("إلا الفيديو وقف، رجع وجرب VLC أو مصدر آخر.")
                        .font(.caption).foregroundStyle(.gray)
                }
            }
            .padding(.bottom, 30)
        }
        .preferredColorScheme(.dark)
    }
}
