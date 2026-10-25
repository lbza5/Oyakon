import SwiftUI
import AVKit
import Combine

// One retained session owns all player observations and asynchronous metadata requests.
@MainActor
final class NativePlaybackSession: ObservableObject {
    let player = AVPlayer()
    @Published private(set) var stream: Stream
    @Published private(set) var isBuffering = true
    // Changes on EVERY reload, including retrying the same stream ID.
    @Published private(set) var loadID = UUID()
    @Published private(set) var isPlaying = false
    @Published private(set) var playbackSeconds: Double = 0
    @Published private(set) var durationSeconds: Double = 0
    @Published private(set) var failed = false
    @Published private(set) var errorDetails: String?
    @Published private(set) var finished = false
    @Published private(set) var audioOptions: [AVMediaSelectionOption] = []
    @Published private(set) var subtitleOptions: [AVMediaSelectionOption] = []
    @Published private(set) var selectedAudio = -1
    @Published private(set) var selectedSubtitle = -1
    @Published private(set) var subtitlesCanBeDisabled = false
    @Published var speed: Float = 1 {
        didSet {
            player.defaultRate = speed
            if player.rate > 0, abs(player.rate - speed) > 0.01 { player.rate = speed }
        }
    }
    private var audioGroup: AVMediaSelectionGroup?
    private var subtitleGroup: AVMediaSelectionGroup?
    private var observations: [NSKeyValueObservation] = []
    private var notifications: [NSObjectProtocol] = []
    private var positionObserver: Any?
    private var metadataTask: Task<Void, Never>?
    private var generation = UUID()

    init(stream: Stream) { self.stream = stream }

    func load(_ stream: Stream, preservePosition: Bool = false, resumePlayback: Bool? = nil) {
        let oldPosition = player.currentTime().seconds
        let shouldPlay = resumePlayback ?? (player.currentItem == nil || player.rate > 0)
        clearObservers()
        generation = UUID()
        let request = generation
        self.stream = stream
        loadID = request
        failed = false
        errorDetails = nil
        finished = false
        isBuffering = true
        playbackSeconds = 0
        durationSeconds = 0
        audioOptions = []; subtitleOptions = []
        audioGroup = nil; subtitleGroup = nil
        selectedAudio = -1; selectedSubtitle = -1
        guard let url = URL(string: stream.playableURL),
              ["https", "http"].contains(url.scheme?.lowercased() ?? "") else {
            player.pause(); player.replaceCurrentItem(with: nil)
            errorDetails = "The stream URL is invalid."
            failed = true; isBuffering = false; return
        }
        // HLS URLs already contain the proxy/header handling supplied by the API.
        let item = AVPlayerItem(url: url)
        item.audioTimePitchAlgorithm = .timeDomain
        player.replaceCurrentItem(with: item)
        player.allowsExternalPlayback = true
        player.defaultRate = speed
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        try? AVAudioSession.sharedInstance().setActive(true)

        observations.append(item.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
            Task { @MainActor [weak self] in
                guard let self, self.generation == request else { return }
                if item.status == .failed {
                    self.errorDetails = item.error?.localizedDescription
                    self.failed = true
                    self.isBuffering = false
                }
            }
        })
        observations.append(player.observe(\.timeControlStatus, options: [.initial, .new]) { [weak self] player, _ in
            Task { @MainActor [weak self] in
                guard let self, self.generation == request else { return }
                self.isBuffering = !self.failed && player.timeControlStatus == .waitingToPlayAtSpecifiedRate
            }
        })
        observations.append(player.observe(\.rate, options: [.initial, .new]) { [weak self] player, _ in
            Task { @MainActor [weak self] in
                guard let self, self.generation == request else { return }
                self.isPlaying = player.rate > 0
                if player.rate > 0, abs(self.speed - player.rate) > 0.01 {
                    self.speed = player.rate
                }
            }
        })
        positionObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.5, preferredTimescale: 600), queue: .main
        ) { [weak self] current in
            Task { @MainActor [weak self] in
                guard let self, self.generation == request else { return }
                if current.seconds.isFinite { self.playbackSeconds = max(0, current.seconds) }
                let duration = self.player.currentItem?.duration.seconds ?? 0
                self.durationSeconds = duration.isFinite && duration > 0 ? duration : 0
            }
        }
        notifications.append(NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime, object: item, queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.generation == request else { return }
                self.errorDetails = item.error?.localizedDescription
                self.failed = true; self.isBuffering = false
            }
        })
        notifications.append(NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.generation == request else { return }
                self.finished = true
            }
        })
        metadataTask = Task { [weak self, weak item] in
            guard let item else { return }
            async let audio = try? item.asset.loadMediaSelectionGroup(for: .audible)
            async let subtitles = try? item.asset.loadMediaSelectionGroup(for: .legible)
            let groups = await (audio, subtitles)
            guard let self, !Task.isCancelled, self.generation == request else { return }
            self.audioGroup = groups.0
            self.subtitleGroup = groups.1
            self.audioOptions = groups.0?.options ?? []
            self.subtitleOptions = groups.1?.options ?? []
            self.subtitlesCanBeDisabled = groups.1?.allowsEmptySelection ?? false
            self.refreshMediaSelection()
        }
        if preservePosition, oldPosition.isFinite, oldPosition > 0 {
            player.seek(to: CMTime(seconds: oldPosition, preferredTimescale: 600)) { [weak self] completed in
                Task { @MainActor [weak self] in
                    guard let self, completed, self.generation == request else { return }
                    if shouldPlay { self.player.play() }
                }
            }
        } else if shouldPlay {
            player.play()
        }
    }

    func skip(seconds: Double) {
        guard let item = player.currentItem, item.status == .readyToPlay else { return }
        let current = player.currentTime().seconds
        guard current.isFinite else { return }
        var target = max(0, current + seconds)
        let duration = item.duration.seconds
        if duration.isFinite { target = min(target, max(0, duration)) }
        if let range = item.seekableTimeRanges.last?.timeRangeValue {
            let lower = range.start.seconds
            let upper = CMTimeRangeGetEnd(range).seconds
            if lower.isFinite, upper.isFinite { target = min(max(target, lower), upper) }
        }
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600))
        finished = false
    }

    func selectAudio(_ index: Int) {
        guard let item = player.currentItem, let group = audioGroup else { return }
        if index == -1 { item.selectMediaOptionAutomatically(in: group) }
        else if audioOptions.indices.contains(index) { item.select(audioOptions[index], in: group) }
        else { return }
        selectedAudio = index
    }

    func selectSubtitle(_ index: Int) {
        guard let item = player.currentItem, let group = subtitleGroup else { return }
        if subtitleOptions.indices.contains(index) {
            item.select(subtitleOptions[index], in: group)
        } else if index == -2 {
            item.selectMediaOptionAutomatically(in: group)
        } else if index == -1, group.allowsEmptySelection {
            item.select(nil, in: group)
        } else { return }
        selectedSubtitle = index
    }

    func refreshMediaSelection() {
        guard let item = player.currentItem else { return }
        if let group = audioGroup,
           let selected = item.currentMediaSelection.selectedMediaOption(in: group) {
            selectedAudio = audioOptions.firstIndex(of: selected) ?? -1
        }
        if let group = subtitleGroup {
            let selected = item.currentMediaSelection.selectedMediaOption(in: group)
            selectedSubtitle = selected.flatMap { subtitleOptions.firstIndex(of: $0) }
                ?? (group.allowsEmptySelection ? -1 : -2)
        }
    }

    func togglePlayPause() {
        if player.rate > 0 { player.pause() } else { player.play() }
    }

    func stop() {
        generation = UUID()
        clearObservers()
        player.pause()
        player.replaceCurrentItem(with: nil)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func clearObservers() {
        if let positionObserver {
            player.removeTimeObserver(positionObserver)
            self.positionObserver = nil
        }
        metadataTask?.cancel(); metadataTask = nil
        observations.forEach { $0.invalidate() }; observations = []
        notifications.forEach { NotificationCenter.default.removeObserver($0) }; notifications = []
    }

    deinit {
        if let positionObserver { player.removeTimeObserver(positionObserver) }
        metadataTask?.cancel()
        observations.forEach { $0.invalidate() }
        notifications.forEach { NotificationCenter.default.removeObserver($0) }
    }
}

private struct NativeVideoSurface: UIViewControllerRepresentable {
    let player: AVPlayer

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = player
        controller.showsPlaybackControls = true
        controller.videoGravity = .resizeAspect
        controller.allowsPictureInPicturePlayback = true
        controller.canStartPictureInPictureAutomaticallyFromInline = true
        controller.entersFullScreenWhenPlaybackBegins = false
        controller.exitsFullScreenWhenPlaybackEnds = false
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: AVPlayerViewController, context: Context) {
        if controller.player !== player { controller.player = player }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    static func dismantleUIViewController(_ controller: AVPlayerViewController, coordinator: Coordinator) {
        controller.player = nil
        controller.delegate = nil
    }

    final class Coordinator: NSObject, AVPlayerViewControllerDelegate {
        // Keep the full-screen SwiftUI host available behind PiP, ready for restoration.
        func playerViewControllerShouldAutomaticallyDismissAtPictureInPictureStart(
            _ playerViewController: AVPlayerViewController
        ) -> Bool { false }

        func playerViewController(_ playerViewController: AVPlayerViewController,
                                  restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void) {
            completionHandler(true)
        }
    }
}

/// AVPlayerLayer uses a different UIKit presentation path. Useful on devices
/// where AVPlayerViewController displays a black surface despite valid HLS.
private struct CompatibilityVideoSurface: UIViewRepresentable {
    let player: AVPlayer

    final class HostView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var videoLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }

    func makeUIView(context: Context) -> HostView {
        let view = HostView()
        view.backgroundColor = .black
        view.videoLayer.videoGravity = .resizeAspect
        view.videoLayer.player = player
        return view
    }

    func updateUIView(_ view: HostView, context: Context) {
        if view.videoLayer.player !== player { view.videoLayer.player = player }
    }

    static func dismantleUIView(_ view: HostView, coordinator: ()) {
        view.videoLayer.player = nil
    }
}

struct NativePlayerScreen: View {
    let route: AnimeRoute
    @ObservedObject var model: AnimeDetailModel
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.dismiss) private var dismiss
    @StateObject private var session: NativePlaybackSession
    @State private var optionsPresented = false
    @State private var episodeTask: Task<Void, Never>?
    @State private var qualityTask: Task<Void, Never>?
    @State private var recoveryTask: Task<Void, Never>?
    @State private var playbackRequestID = UUID()
    @State private var changingEpisode = false
    @State private var changingQuality = false
    @State private var episodeChangeFailed = false
    @State private var stalled = false
    @State private var delayedSpinner = false
    @AppStorage("oyakon.player.useCompatibilityLayer") private var compatibilityMode = false
    @State private var attemptedStreams: Set<String> = []
    @State private var pendingEpisode: Episode?
    @State private var currentEpisode: Episode?
    @State private var availableStreams: [Stream]

    init(route: AnimeRoute, model: AnimeDetailModel, stream: Stream) {
        self.route = route
        self.model = model
        _session = StateObject(wrappedValue: NativePlaybackSession(stream: stream))
        _currentEpisode = State(initialValue: model.selected)
        _availableStreams = State(initialValue: model.streams)
    }

    private var episodeIndex: Int? {
        model.episodes.firstIndex { $0.id == currentEpisode?.id }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                if compatibilityMode {
                    CompatibilityVideoSurface(player: session.player)
                        .overlay(alignment: .bottom) {
                            VStack(spacing: 9) {
                                if session.durationSeconds > 0 {
                                    ProgressView(value: session.playbackSeconds,
                                                 total: session.durationSeconds)
                                        .tint(.white)
                                        .padding(.horizontal, 22)
                                }
                                HStack(spacing: 29) {
                                    Button { session.skip(seconds: -10) } label: {
                                        Image(systemName: "gobackward.10")
                                    }
                                    Button { session.togglePlayPause() } label: {
                                        Image(systemName: session.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                                            .font(.system(size: 47))
                                    }
                                    Button { session.skip(seconds: 10) } label: {
                                        Image(systemName: "goforward.10")
                                    }
                                }
                                .font(.system(size: 26, weight: .medium))
                                .foregroundStyle(.white)
                            }
                            .padding(.vertical, 15)
                            .frame(maxWidth: .infinity)
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
                            .padding(.horizontal, 16)
                            .padding(.bottom, 10)
                        }
                } else {
                    NativeVideoSurface(player: session.player)
                }
                if changingEpisode || changingQuality || (delayedSpinner && !session.failed && !stalled) {
                    VStack(spacing: 13) {
                        ProgressView().controlSize(.large)
                            .tint(.white)
                        Text(settings.t("loading"))
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(22)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 19))
                    .allowsHitTesting(false)
                }
            }
            .navigationTitle(currentEpisode.map { $0.displayHeading(for: settings.language) } ?? settings.t("play"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.black, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 15, weight: .semibold))
                            .frame(width: 44, height: 44)
                            .glassEffect(.regular.interactive(), in: .circle)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(settings.t("close"))
                    .accessibilityIdentifier("playerCloseButton")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        session.refreshMediaSelection()
                        optionsPresented = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 17, weight: .medium))
                            .frame(width: 44, height: 44)
                            .glassEffect(.regular.interactive(), in: .circle)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(copy("خيارات التشغيل", "Playback options"))
                    .accessibilityIdentifier("playerOptionsButton")
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { playbackFooter }
        }
        .preferredColorScheme(.dark)
        .tint(settings.accentColor)
        .sheet(isPresented: $optionsPresented) { optionsSheet }
        .task {
            session.load(session.stream)
            #if DEBUG
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-oyakon-preview-player-options") {
                optionsPresented = true
            }
            if args.contains("-oyakon-player-smoke") {
                for _ in 0..<120 {
                    do { try await Task.sleep(for: .milliseconds(500)) } catch { return }
                    // Give the verified alternate server time to recover a failed load.
                    if !session.failed && session.player.currentTime().seconds > 2 { break }
                }
                guard !Task.isCancelled else { return }
                let seconds = session.player.currentTime().seconds
                let report: [String: Any] = [
                    "passed": !session.failed && seconds.isFinite && seconds > 2,
                    "playedSeconds": seconds.isFinite ? seconds : 0,
                    "audioTracks": session.audioOptions.count,
                    "subtitleTracks": session.subtitleOptions.count
                ]
                PlayerQAReport.write(report)
            }
            #endif
        }
        .task(id: session.isBuffering) {
            guard session.isBuffering else {
                delayedSpinner = false
                return
            }
            // Do not flash a blocking spinner on each normal HLS rebuffer.
            do { try await Task.sleep(for: .milliseconds(650)) } catch { return }
            if !Task.isCancelled && session.isBuffering { delayedSpinner = true }
        }
        .onChange(of: session.failed) { _, failed in
            if failed && !changingEpisode && !changingQuality {
                recoveryTask?.cancel()
                recoveryTask = Task { _ = await tryAlternateStream() }
            }
        }
        .task(id: session.loadID) {
            // A fresh retry of the same server must start a fresh stall watchdog.
            let requestID = playbackRequestID
            stalled = false
            do { try await Task.sleep(for: .seconds(18)) } catch { return }
            guard !Task.isCancelled, !session.failed, session.isBuffering,
                  !changingEpisode, !changingQuality,
                  playbackRequestID == requestID else { return }
            let recovered = await tryAlternateStream()
            if !Task.isCancelled && playbackRequestID == requestID && !recovered {
                stalled = true
            }
        }
        .onDisappear {
            playbackRequestID = UUID()
            episodeTask?.cancel()
            qualityTask?.cancel()
            recoveryTask?.cancel()
            session.stop()
        }
    }

    private var playbackFooter: some View {
        VStack(spacing: 12) {
            if session.finished, let index = episodeIndex,
               model.episodes.indices.contains(index + 1) {
                Button {
                    loadEpisode(model.episodes[index + 1])
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "play.fill")
                        Text(copy("تشغيل الحلقة التالية", "Play next episode"))
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Image(systemName: "arrow.right")
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 16))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 13)
            }
            if session.failed || episodeChangeFailed || stalled {
                VStack(spacing: 9) {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.yellow)
                        Text(copy("تعذّر تشغيل الفيديو. جرّب خادماً أو جودة أخرى.",
                                  "Playback could not start. Try another quality or server."))
                            .font(.caption)
                    }
                    if let detail = session.errorDetails, !detail.isEmpty {
                        Text(detail)
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.65))
                            .lineLimit(2)
                    }
                    HStack {
                        Button(settings.t("retry")) {
                            stalled = false
                            attemptedStreams = []
                            if let pendingEpisode {
                                loadEpisode(pendingEpisode)
                            } else if let currentEpisode {
                                // Fetch fresh signed HLS URLs on retry: older tokens can expire.
                                loadEpisode(currentEpisode)
                            } else {
                                playbackRequestID = UUID()
                                qualityTask?.cancel()
                                recoveryTask?.cancel()
                                changingQuality = false
                                session.load(session.stream, preservePosition: false, resumePlayback: true)
                            }
                        }
                        .font(.caption.weight(.semibold))
                        Spacer()
                        Button(copy("خيارات التشغيل", "Playback options")) {
                            optionsPresented = true
                        }
                        .font(.caption.weight(.semibold))
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 6)
            }
            HStack(spacing: 24) {
                Button { changeEpisode(offset: -1) } label: {
                    Image(systemName: "backward.end.fill")
                        .frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityLabel(copy("الحلقة السابقة", "Previous episode"))
                .disabled(changingEpisode || episodeIndex == nil || episodeIndex == 0)
                Spacer(minLength: 0)
                Text(session.stream.localizedName(for: settings.language))
                    .font(.caption.weight(.medium)).lineLimit(1)
                Spacer(minLength: 0)
                Button { changeEpisode(offset: 1) } label: {
                    Image(systemName: "forward.end.fill")
                        .frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityLabel(copy("الحلقة التالية", "Next episode"))
                .disabled(changingEpisode || episodeIndex == nil || episodeIndex == model.episodes.count - 1)
            }
            .padding(.horizontal, 22)

            Button {
                compatibilityMode.toggle()
            } label: {
                Label(
                    compatibilityMode
                        ? copy("المشغّل الأصلي", "System player")
                        : copy("الشاشة سوداء؟ جرّب عرضاً آخر", "Black screen? Switch video renderer"),
                    systemImage: "rectangle.on.rectangle"
                )
                .font(.caption.weight(.medium))
                .foregroundStyle(.white.opacity(0.7))
                .padding(.vertical, 7)
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("alternateRendererButton")
        }
        .foregroundStyle(.white)
        .padding(.vertical, 4)
        .background(.black)
    }

    private var optionsSheet: some View {
        NavigationStack {
            Form {
                Section(copy("التحكم بالتشغيل", "Playback")) {
                    Picker(copy("السرعة", "Speed"), selection: $session.speed) {
                        ForEach([Float(0.75), 1, 1.25, 1.5, 2], id: \.self) { rate in
                            Text(String(format: "%g×", rate)).tag(rate)
                        }
                    }
                    HStack {
                        Button { session.skip(seconds: -10) } label: {
                            Label(copy("رجوع ١٠ ثوانٍ", "Back 10 seconds"), systemImage: "gobackward.10")
                        }
                        Spacer()
                        Button { session.skip(seconds: 10) } label: {
                            Label(copy("تقديم ١٠ ثوانٍ", "Forward 10 seconds"), systemImage: "goforward.10")
                        }
                    }
                    .buttonStyle(.borderless)
                }
                if availableStreams.count > 1 {
                    Section(settings.t("quality")) {
                        ForEach(availableStreams) { stream in
                            Button {
                                selectQuality(stream)
                            } label: {
                                HStack {
                                    Text(stream.localizedName(for: settings.language))
                                    Spacer()
                                    if stream.id == session.stream.id { Image(systemName: "checkmark") }
                                }
                            }
                            .disabled(changingEpisode)
                        }
                    }
                }
                if !session.audioOptions.isEmpty {
                    Section(copy("الصوت", "Audio")) {
                        Picker(copy("المسار الصوتي", "Audio track"), selection: Binding(
                            get: { session.selectedAudio }, set: { session.selectAudio($0) }
                        )) {
                            Text(copy("تلقائي", "Automatic")).tag(-1)
                            ForEach(session.audioOptions.indices, id: \.self) { index in
                                Text(session.audioOptions[index].displayName).tag(index)
                            }
                        }
                    }
                }
                if !session.subtitleOptions.isEmpty {
                    Section(copy("الترجمة", "Subtitles")) {
                        Picker(copy("الترجمة", "Subtitles"), selection: Binding(
                            get: { session.selectedSubtitle }, set: { session.selectSubtitle($0) }
                        )) {
                            Text(copy("تلقائي", "Automatic")).tag(-2)
                            if session.subtitlesCanBeDisabled { Text(copy("إيقاف", "Off")).tag(-1) }
                            ForEach(session.subtitleOptions.indices, id: \.self) { index in
                                Text(session.subtitleOptions[index].displayName).tag(index)
                            }
                        }
                    }
                }
                Section(copy("عرض الفيديو", "Video rendering")) {
                    Toggle(isOn: $compatibilityMode) {
                        Label(copy("وضع التوافق عند ظهور شاشة سوداء", "Compatibility mode for black screens"),
                              systemImage: "rectangle.on.rectangle")
                    }
                    Text(copy("يستخدم طبقة فيديو مباشرة بدل مشغّل Apple المدمج، بنفس ملف الفيديو.",
                              "Uses a direct video layer instead of AVPlayerViewController, with the same stream."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let url = URL(string: session.stream.playableURL) {
                    Section {
                        ShareLink(item: url) {
                            Label(copy("مشاركة رابط الفيديو", "Share stream link"), systemImage: "square.and.arrow.up")
                        }
                    }
                }
            }
            .navigationTitle(copy("خيارات التشغيل", "Playback options"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(settings.t("close")) { optionsPresented = false }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .environment(\.layoutDirection, settings.language.direction)
    }

    private func changeEpisode(offset: Int) {
        guard let index = episodeIndex,
              model.episodes.indices.contains(index + offset), !changingEpisode else { return }
        let next = model.episodes[index + offset]
        loadEpisode(next)
    }

    private func loadEpisode(_ next: Episode) {
        episodeTask?.cancel()
        qualityTask?.cancel()
        recoveryTask?.cancel()
        let requestID = UUID()
        playbackRequestID = requestID
        changingEpisode = true
        changingQuality = false
        episodeChangeFailed = false
        pendingEpisode = next
        episodeTask = Task {
            defer {
                if playbackRequestID == requestID { changingEpisode = false }
            }
            await model.select(next, route: route)
            guard !Task.isCancelled, playbackRequestID == requestID else { return }
            guard model.selected?.id == next.id, !model.streams.isEmpty else {
                episodeChangeFailed = true
                return
            }
            // Switching episodes must pass the same HLS validation as initial playback.
            // A broken alternate episode should not replace the last working AVPlayerItem.
            let verified: StreamProbe.Result
            do {
                verified = try await StreamProbe.firstPlayable(in: model.streams)
            } catch {
                guard !Task.isCancelled, playbackRequestID == requestID else { return }
                episodeChangeFailed = true
                return
            }
            guard !Task.isCancelled, playbackRequestID == requestID else { return }
            currentEpisode = next
            pendingEpisode = nil
            availableStreams = model.streams
            attemptedStreams = [verified.stream.id]
            stalled = false
            episodeChangeFailed = false
            session.load(verified.stream, resumePlayback: true)
        }
    }

    private func selectQuality(_ stream: Stream) {
        guard !changingEpisode else { return }
        qualityTask?.cancel()
        recoveryTask?.cancel()
        let requestID = UUID()
        playbackRequestID = requestID
        changingQuality = true
        let episodeID = currentEpisode?.id
        qualityTask = Task {
            defer {
                if playbackRequestID == requestID { changingQuality = false }
            }
            do {
                _ = try await StreamProbe.check(stream)
                guard !Task.isCancelled, playbackRequestID == requestID,
                      !changingEpisode, currentEpisode?.id == episodeID else { return }
                let shouldResume = session.player.timeControlStatus != .paused || session.failed || stalled
                stalled = false
                episodeChangeFailed = false
                pendingEpisode = nil
                attemptedStreams = [stream.id]
                session.load(stream, preservePosition: true, resumePlayback: shouldResume)
            } catch {
                guard !Task.isCancelled, playbackRequestID == requestID,
                      currentEpisode?.id == episodeID else { return }
                episodeChangeFailed = true
            }
        }
    }

    @discardableResult
    private func tryAlternateStream() async -> Bool {
        let initiatingLoad = session.loadID
        let initiatingRequest = playbackRequestID
        attemptedStreams.insert(session.stream.id)

        // Some sources advertise dead/missing HLS qualities. Do NOT feed
        // another unverified URL to AVPlayer after one has already failed.
        for alternative in availableStreams where !attemptedStreams.contains(alternative.id) {
            guard !Task.isCancelled, !changingEpisode,
                  playbackRequestID == initiatingRequest,
                  session.loadID == initiatingLoad else { return false }
            attemptedStreams.insert(alternative.id)
            do {
                _ = try await StreamProbe.check(alternative)
                guard !Task.isCancelled, !changingEpisode,
                      playbackRequestID == initiatingRequest,
                      session.loadID == initiatingLoad else { return false }
                stalled = false
                session.load(alternative, preservePosition: true, resumePlayback: true)
                return true
            } catch {
                continue
            }
        }
        return false
    }

    private func copy(_ arabic: String, _ english: String) -> String {
        settings.language == .arabic ? arabic : english
    }
}
