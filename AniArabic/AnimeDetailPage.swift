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
    @State private var expandedSynopsis = false
    @State private var playbackSession = UUID()

    private var favorite: Bool {
        favorites.isFavorite(route.anime, provider: route.provider)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                heroImage
                VStack(alignment: .leading, spacing: 26) {
                    if let synopsis = route.anime.synopsis, !synopsis.isEmpty {
                        Button {
                            withAnimation(.easeInOut(duration: 0.24)) { expandedSynopsis.toggle() }
                        } label: {
                            VStack(alignment: .leading, spacing: 12) {
                                Text(synopsis)
                                    .font(.subheadline)
                                    .lineSpacing(5)
                                    .foregroundStyle(OyakonTheme.muted)
                                    .lineLimit(expandedSynopsis ? nil : 4)
                                    .multilineTextAlignment(.leading)
                                Image(systemName: expandedSynopsis ? "chevron.up" : "chevron.down")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(OyakonTheme.cyan)
                                    .frame(maxWidth: .infinity)
                            }
                            .padding(20)
                            .background(OyakonTheme.surface, in: RoundedRectangle(cornerRadius: 24))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(settings.language == .arabic ? "ملخص القصة" : "Synopsis")
                        .accessibilityHint(settings.language == .arabic ? "اضغط لعرض الملخص كاملاً أو اختصاره" : "Tap to expand or collapse")
                    }
                    HStack(spacing: 8) {
                        Text(settings.t("episodes"))
                            .font(.system(.title2, design: .rounded).weight(.bold))
                        Spacer()
                        if !model.loadingEpisodes {
                            Text("\(model.episodes.count)")
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(OyakonTheme.muted)
                        }
                    }
                    .foregroundStyle(OyakonTheme.text)

                    if model.loadingEpisodes {
                        ProgressView(settings.t("loadingEpisodes"))
                            .frame(maxWidth: .infinity, minHeight: 165)
                    } else if model.episodes.isEmpty {
                        emptyEpisodes
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(model.episodes) { episode in
                                episodeCard(episode)
                            }
                        }
                    }
                }
                .padding(.horizontal, 22)
            }
            .padding(.bottom, 44)
        }
        .scrollIndicators(.hidden)
        .background(OyakonBackdrop())
        .foregroundStyle(OyakonTheme.text)
        .navigationTitle(route.anime.displayTitle(for: settings.language))
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        // Use a single native iOS back button. No second manual "Back" chip.
        .navigationBarBackButtonHidden(false)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: toggleFavorite) {
                    Image(systemName: favorite ? "heart.fill" : "heart")
                        .font(.system(size: 21, weight: .medium))
                        .foregroundStyle(favorite ? OyakonTheme.cyan : OyakonTheme.text)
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
                    .foregroundStyle(OyakonTheme.text)
                    .padding(.horizontal, 20).padding(.vertical, 12)
                    .glassEffect(.regular, in: .capsule)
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
        VStack(spacing: 24) {
            ZStack {
                RemotePoster(anime: route.anime, aspect: .landscape)
                    .frame(height: 340)
                    .blur(radius: 32)
                    .opacity(0.36)
                    .overlay {
                        LinearGradient(colors: [OyakonTheme.background.opacity(0.2), OyakonTheme.background],
                                       startPoint: .top, endPoint: .bottom)
                    }
                RemotePoster(anime: route.anime, aspect: .portrait)
                    .frame(width: 186, height: 270)
                    .clipShape(RoundedRectangle(cornerRadius: 22))
                    .overlay(RoundedRectangle(cornerRadius: 22).stroke(.white.opacity(0.14)))
                    .shadow(color: .black.opacity(0.5), radius: 26, y: 18)
            }
            .frame(height: 320)
            .clipped()

            VStack(spacing: 16) {
                HStack(spacing: 7) {
                    Circle().fill(OyakonTheme.cyan).frame(width: 5, height: 5)
                    Text(AppSource(rawValue: route.provider)?.title ?? route.provider)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(OyakonTheme.muted)
                }
                Text(route.anime.displayTitle(for: settings.language))
                    .font(.system(.largeTitle, design: .rounded).weight(.bold))
                    .tracking(-0.8)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 14) {
                    if let score = route.anime.score, !score.isEmpty, score != "N/A" {
                        Label(score, systemImage: "star.fill")
                            .foregroundStyle(Color(red: 1, green: 0.86, blue: 0.56))
                    }
                    if let type = route.anime.type, !type.isEmpty {
                        Text(type.replacingOccurrences(of: "_", with: " ").capitalized)
                            .foregroundStyle(OyakonTheme.muted)
                    }
                }
                .font(.caption.weight(.semibold))
                Button(action: toggleFavorite) {
                    Label(settings.t(favorite ? "removeFavorite" : "addFavorite"),
                          systemImage: favorite ? "heart.fill" : "heart")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 7)
                }
                .buttonStyle(.glass)
                .tint(OyakonTheme.cyan)
                .accessibilityIdentifier("detailSaveButton")
            }
            .padding(.horizontal, 24)
        }
    }

    private var emptyEpisodes: some View {
        VStack(spacing: 12) {
            Image(systemName: "film.stack")
                .font(.system(size: 42))
                .foregroundStyle(OyakonTheme.muted)
            Text(settings.t("noEpisodes"))
                .font(.subheadline)
                .foregroundStyle(OyakonTheme.muted)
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
                    Text(String(format: "%02d", episode.display_num))
                        .font(.system(.title3, design: .rounded).weight(.semibold).monospacedDigit())
                        .foregroundStyle(active ? OyakonTheme.cyan : OyakonTheme.muted)
                        .frame(minWidth: 36, minHeight: 42)
                    VStack(alignment: .leading, spacing: 5) {
                        Text("\(settings.t("episode")) \(episode.display_num)")
                            .font(.subheadline.bold())
                            .foregroundStyle(.white)
                        if let name = episode.title, !name.isEmpty {
                            Text(name)
                                .font(.caption)
                                .foregroundStyle(OyakonTheme.muted)
                                .lineLimit(1)
                        }
                    }
                    Spacer()
                    Image(systemName: active ? "chevron.up" : "play.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(active ? OyakonTheme.cyan : OyakonTheme.text)
                        .frame(width: 35, height: 35)
                        .background(.white.opacity(0.06), in: Circle())
                }
                .padding(16)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(settings.t("episode")) \(episode.display_num)")
            .accessibilityAddTraits(active ? [.isSelected] : [])

            if active {
                VStack(alignment: .leading, spacing: 12) {
                    if model.loadingStreams {
                        ProgressView(settings.t("loading")).frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                    } else if model.streams.isEmpty {
                        Text(settings.t("noStreams"))
                            .font(.caption)
                            .foregroundStyle(OyakonTheme.muted)
                        Button(settings.t("retry")) {
                            Task { await model.select(episode, route: route) }
                        }
                        .font(.caption.bold())
                    } else {
                        Divider().overlay(.white.opacity(0.05))
                        Text(settings.t("quality")).font(.caption.weight(.medium))
                            .foregroundStyle(OyakonTheme.muted)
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
                                        .background(OyakonTheme.cyan, in: Capsule())
                                        .foregroundStyle(OyakonTheme.background)
                                }
                                .buttonStyle(.plain)
                                HStack(spacing: 8) {
                                    Button { openVLC(link) } label: {
                                        Label(settings.t("openVLC"), systemImage: "play.rectangle.on.rectangle")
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
                            .foregroundStyle(OyakonTheme.muted)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 20)
            }
        }
        .background(active ? OyakonTheme.raised : OyakonTheme.surface,
                    in: RoundedRectangle(cornerRadius: 22))
        .overlay {
            RoundedRectangle(cornerRadius: 22)
                .stroke(active ? OyakonTheme.cyan.opacity(0.28) : .white.opacity(0.045))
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
        let session = UUID()
        playbackSession = session
        playingStream = stream
        let item = AVPlayerItem(url: url)
        player = AVPlayer(playerItem: item)
        playerNote = ""
        showPlayer = true
        // Explicit stalled-state feedback instead of a permanently black player.
        Task {
            try? await Task.sleep(for: .seconds(18))
            guard showPlayer, playbackSession == session else { return }
            if item.status == .failed || player?.timeControlStatus == .waitingToPlayAtSpecifiedRate {
                playerNote = settings.t("playbackTip")
            }
        }
    }

    private func stopPlayback() {
        playbackSession = UUID()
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
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .semibold))
                            .frame(width: 44, height: 44)
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.glass)
                    .accessibilityLabel(settings.t("close"))
                    Spacer()
                    if let stream = playingStream {
                        Button {
                            copy(stream)
                        } label: {
                            Image(systemName: "link").foregroundStyle(OyakonTheme.cyan)
                                .frame(width: 44, height: 44)
                        }
                        .buttonStyle(.glass)
                        .accessibilityLabel(settings.t("copyLink"))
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
                        .foregroundStyle(OyakonTheme.cyan)
                        .padding(.horizontal, 25)
                }
            }
            .padding(.bottom, 28)
        }
        .preferredColorScheme(.dark)
    }
}
