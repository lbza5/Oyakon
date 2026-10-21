import SwiftUI
import AVKit
import UIKit

// Detail screens own their state; they never reuse the previous anime's episodes.
@MainActor
final class AnimeDetailModel: ObservableObject {
    @Published private(set) var episodes: [Episode] = []
    @Published private(set) var streams: [Stream] = []
    @Published private(set) var selected: Episode?
    @Published private(set) var loadingEpisodes = false
    @Published private(set) var loadingStreams = false
    @Published var hasError = false

    private let api = AnimeAPI()
    private var requestNumber = 0

    func load(_ route: AnimeRoute) async {
        loadingEpisodes = true
        episodes = []
        streams = []
        selected = nil
        defer { loadingEpisodes = false }
        do {
            episodes = try await api.episodes(anime: route.anime, provider: route.provider)
        } catch { hasError = true }
    }

    func select(_ episode: Episode, route: AnimeRoute) async {
        requestNumber += 1
        let requestID = requestNumber
        selected = episode
        streams = []
        loadingStreams = true
        defer { if requestID == requestNumber { loadingStreams = false } }
        do {
            let links = try await api.streams(anime: route.anime, episode: episode,
                                              provider: route.provider)
            guard requestID == requestNumber else { return }
            streams = links
            if links.isEmpty { hasError = true }
        } catch {
            guard requestID == requestNumber else { return }
            hasError = true
        }
    }
}

struct AnimeDetailView: View {
    let route: AnimeRoute
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var favorites: FavoritesStore
    @StateObject private var model = AnimeDetailModel()
    @Environment(\.openURL) private var openURL

    @State private var toast = ""
    @State private var showToast = false
    @State private var showPlayer = false
    @State private var player: AVPlayer?
    @State private var playerNote = ""
    @State private var playingStream: Stream?

    private var favorite: Bool {
        favorites.isFavorite(route.anime, provider: route.provider)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                heroImage
                VStack(alignment: .leading, spacing: 12) {
                    if let synopsis = route.anime.synopsis, !synopsis.isEmpty {
                        Text(synopsis)
                            .font(.subheadline)
                            .foregroundStyle(AnilandarTheme.muted)
                            .lineLimit(5)
                    }
                    HStack(spacing: 8) {
                        Image(systemName: "play.rectangle.on.rectangle.fill")
                            .foregroundStyle(AnilandarTheme.cyan)
                        Text(settings.t("episodes"))
                            .font(.title2.bold())
                        Spacer()
                        if !model.loadingEpisodes {
                            Text("\(model.episodes.count)")
                                .font(.caption.bold())
                                .foregroundStyle(AnilandarTheme.muted)
                        }
                    }
                    .foregroundStyle(AnilandarTheme.text)

                    if model.loadingEpisodes {
                        ProgressView(settings.t("loadingEpisodes"))
                            .frame(maxWidth: .infinity, minHeight: 165)
                    } else if model.episodes.isEmpty {
                        emptyEpisodes
                    } else {
                        LazyVStack(spacing: 10) {
                            ForEach(model.episodes) { episode in
                                episodeCard(episode)
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
            }
            .padding(.bottom, 35)
        }
        .scrollIndicators(.hidden)
        .background(AnilandarTheme.backgroundGradient.ignoresSafeArea())
        .foregroundStyle(AnilandarTheme.text)
        .navigationTitle(route.anime.displayTitle(for: settings.language))
        .navigationBarTitleDisplayMode(.inline)
        // Use a single native iOS back button. No second manual "Back" chip.
        .navigationBarBackButtonHidden(false)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: toggleFavorite) {
                    Image(systemName: favorite ? "heart.fill" : "heart")
                        .font(.system(size: 21, weight: .medium))
                        .foregroundStyle(favorite ? AnilandarTheme.cyan : AnilandarTheme.text)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(settings.t(favorite ? "removeFavorite" : "addFavorite"))
                .accessibilityIdentifier("favoriteToggle")
            }
        }
        .overlay(alignment: .top) {
            if showToast {
                Text(toast)
                    .font(.subheadline.bold())
                    .foregroundStyle(AnilandarTheme.text)
                    .padding(.horizontal, 20).padding(.vertical, 12)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.top, 12)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .alert(settings.t("errorTitle"), isPresented: $model.hasError) {
            Button(settings.t("retry")) {
                if let current = model.selected {
                    Task { await model.select(current, route: route) }
                } else { Task { await model.load(route) } }
            }
            Button(settings.t("close"), role: .cancel) {}
        } message: { Text(settings.t("requestError")) }
        .fullScreenCover(isPresented: $showPlayer, onDismiss: stopPlayback) {
            playerScreen
        }
        .task(id: route.anime.id + "|" + route.provider) {
            await model.load(route)
        }
    }

    private var heroImage: some View {
        ZStack(alignment: .bottomLeading) {
            RemotePoster(anime: route.anime, aspect: .landscape)
                .frame(height: 290)
            LinearGradient(colors: [.clear, AnilandarTheme.background.opacity(0.48),
                                    AnilandarTheme.background],
                           startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 9) {
                Text(route.provider.uppercased())
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(2)
                    .foregroundStyle(AnilandarTheme.cyan)
                Text(route.anime.displayTitle(for: settings.language))
                    .font(.system(size: 29, weight: .heavy))
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                if let score = route.anime.score, !score.isEmpty, score != "N/A" {
                    Label(score, systemImage: "star.fill")
                        .font(.subheadline.bold())
                        .foregroundStyle(.yellow)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 17)
        }
        .frame(height: 290)
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .padding(.horizontal, 17)
    }

    private var emptyEpisodes: some View {
        VStack(spacing: 12) {
            Image(systemName: "film.stack")
                .font(.system(size: 42))
                .foregroundStyle(AnilandarTheme.muted)
            Text(settings.t("noEpisodes"))
                .font(.subheadline)
                .foregroundStyle(AnilandarTheme.muted)
                .multilineTextAlignment(.center)
            Button(settings.t("retry")) { Task { await model.load(route) } }
                .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, minHeight: 170)
    }

    private func episodeCard(_ episode: Episode) -> some View {
        let active = model.selected?.id == episode.id
        return VStack(spacing: 0) {
            Button {
                Task { await model.select(episode, route: route) }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "play.square.stack.fill")
                        .font(.system(size: 27, weight: .regular))
                        .foregroundStyle(AnilandarTheme.cyan)
                        .frame(width: 40, height: 42)
                    VStack(alignment: .leading, spacing: 5) {
                        Text("\(settings.t("episode")) \(episode.display_num)")
                            .font(.subheadline.bold())
                            .foregroundStyle(.white)
                        if let name = episode.title, !name.isEmpty {
                            Text(name)
                                .font(.caption)
                                .foregroundStyle(AnilandarTheme.muted)
                                .lineLimit(1)
                        }
                    }
                    Spacer()
                    Image(systemName: active ? "chevron.up" : "chevron.down")
                        .font(.caption.bold())
                        .foregroundStyle(AnilandarTheme.muted)
                }
                .padding(13)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if active {
                VStack(alignment: .leading, spacing: 12) {
                    if model.loadingStreams {
                        ProgressView(settings.t("loading")).frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                    } else if model.streams.isEmpty {
                        Text(settings.t("noStreams"))
                            .font(.caption)
                            .foregroundStyle(AnilandarTheme.muted)
                        Button(settings.t("retry")) {
                            Task { await model.select(episode, route: route) }
                        }
                        .font(.caption.bold())
                    } else {
                        Text(settings.t("quality")).font(.subheadline.bold())
                            .foregroundStyle(AnilandarTheme.cyan)
                        ForEach(model.streams) { link in
                            VStack(spacing: 9) {
                                Button {
                                    play(link)
                                } label: {
                                    Label("\(settings.t("playInternal")) • \(link.name)",
                                          systemImage: "play.fill")
                                        .font(.subheadline.bold())
                                        .frame(maxWidth: .infinity)
                                        .padding(13)
                                        .background(AnilandarTheme.cyan,
                                                    in: RoundedRectangle(cornerRadius: 13))
                                        .foregroundStyle(AnilandarTheme.background)
                                }
                                HStack(spacing: 8) {
                                    Button { openVLC(link) } label: {
                                        Label(settings.t("openVLC"), systemImage: "play.rectangle")
                                    }
                                    Button { copy(link) } label: {
                                        Label(settings.t("copyLink"), systemImage: "link")
                                    }
                                }
                                .font(.caption.bold())
                                .buttonStyle(.bordered)
                            }
                        }
                        Text(settings.t("playbackTip"))
                            .font(.caption2)
                            .foregroundStyle(AnilandarTheme.muted)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 16)
            }
        }
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .stroke(active ? AnilandarTheme.cyan.opacity(0.55) : AnilandarTheme.border)
        }
    }

    private func toggleFavorite() {
        let added = favorites.toggle(route.anime, provider: route.provider)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        toast = settings.t(added ? "added" : "removed")
        withAnimation(.spring(response: 0.2)) { showToast = true }
        Task {
            try? await Task.sleep(for: .seconds(1.8))
            withAnimation { showToast = false }
        }
    }

    private func copy(_ stream: Stream) {
        UIPasteboard.general.string = stream.playableURL
        toast = settings.t("copied")
        withAnimation { showToast = true }
        Task {
            try? await Task.sleep(for: .seconds(1.6))
            withAnimation { showToast = false }
        }
    }

    private func openVLC(_ stream: Stream) {
        var components = URLComponents()
        components.scheme = "vlc-x-callback"
        components.host = "x-callback-url"
        components.path = "/stream"
        components.queryItems = [URLQueryItem(name: "url", value: stream.playableURL)]
        guard let url = components.url else {
            copy(stream)
            return
        }
        openURL(url) { accepted in
            if !accepted { copy(stream) }
        }
    }

    private func play(_ stream: Stream) {
        guard let url = URL(string: stream.playableURL),
              ["https", "http"].contains(url.scheme?.lowercased() ?? "") else {
            copy(stream)
            return
        }
        stopPlayback()
        playingStream = stream
        let item = AVPlayerItem(url: url)
        player = AVPlayer(playerItem: item)
        playerNote = ""
        showPlayer = true
        // Explicit stalled-state feedback instead of a permanently black player.
        Task {
            try? await Task.sleep(for: .seconds(18))
            guard showPlayer else { return }
            if item.status == .failed || player?.timeControlStatus == .waitingToPlayAtSpecifiedRate {
                playerNote = settings.t("playbackTip")
            }
        }
    }

    private func stopPlayback() {
        player?.pause()
        player = nil
        playingStream = nil
        playerNote = ""
    }

    private var playerScreen: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 15) {
                HStack {
                    Button {
                        showPlayer = false
                    } label: {
                        Label(settings.t("close"), systemImage: "xmark.circle.fill")
                            .font(.subheadline.bold())
                            .foregroundStyle(.white)
                    }
                    Spacer()
                    if let stream = playingStream {
                        Button {
                            copy(stream)
                        } label: {
                            Image(systemName: "link").foregroundStyle(AnilandarTheme.cyan)
                                .frame(width: 44, height: 44)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                if let player {
                    VideoPlayer(player: player)
                        .onAppear { player.play() }
                        .onDisappear { player.pause() }
                } else {
                    ProgressView()
                }
                if !playerNote.isEmpty {
                    Text(playerNote)
                        .font(.caption)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(AnilandarTheme.cyan)
                        .padding(.horizontal, 25)
                }
            }
            .padding(.bottom, 28)
        }
        .preferredColorScheme(.dark)
    }
}
