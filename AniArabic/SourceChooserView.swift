import SwiftUI
import Combine

/// Source availability is derived from real video endpoints, never hardcoded stars
/// or assumptions about which external website happens to be online today.
@MainActor
final class SourceHealthStore: ObservableObject {
    enum State: Equatable {
        case checking, ready, unavailable, unchecked
    }
    @Published private(set) var states: [String: State] = [:]
    @Published private(set) var messages: [String: String] = [:]
    @Published private(set) var isChecking = false
    private var lastChecked: Date = .distantPast
    private var scanID = UUID()

    func status(for source: AppSource) -> State { states[source.rawValue] ?? .unchecked }

    func scan(force: Bool = false) async {
        if isChecking { return }
        if !force && Date().timeIntervalSince(lastChecked) < 900 { return }
        isChecking = true
        lastChecked = Date()
        let generation = UUID()
        scanID = generation
        for p in AppSource.allCases { states[p.rawValue] = .checking }
        defer { isChecking = false }
        await withTaskGroup(of: (String, Bool, String).self) { group in
            for source in AppSource.allCases {
                group.addTask {
                    do {
                        let configuration = URLSessionConfiguration.ephemeral
                        configuration.timeoutIntervalForRequest = 13
                        configuration.timeoutIntervalForResource = 18
                        let api = AnimeAPI(session: URLSession(configuration: configuration))
                        let anime = try await api.search("naruto", provider: source.rawValue)
                        guard let first = anime.first(where: { $0.title_en.lowercased().contains("naruto") })
                                ?? anime.first else { return (source.rawValue, false, "No search results") }
                        let episodes = try await api.episodes(anime: first, provider: source.rawValue)
                        guard let episode = episodes.first else {
                            return (source.rawValue, false, "No episodes")
                        }
                        let streams = try await api.streams(anime: first, episode: episode,
                                                             provider: source.rawValue)
                        guard !streams.isEmpty else {
                            return (source.rawValue, false, "No playable URLs")
                        }
                        // Only label an external source ready after the link itself loads.
                        _ = try await StreamProbe.firstPlayable(in: streams.prefix(2).map { $0 })
                        return (source.rawValue, true, "HLS tested")
                    } catch {
                        return (source.rawValue, false, error.localizedDescription)
                    }
                }
            }
            for await (id, available, info) in group {
                guard scanID == generation else { continue }
                states[id] = available ? .ready : .unavailable
                messages[id] = info
            }
        }
    }
}

struct SourceChooserView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var sourceHealth: SourceHealthStore
    @Environment(\.dismiss) private var dismiss

    private var ar: Bool { settings.language == .arabic }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(AppSource.allCases) { source in
                        let state = sourceHealth.status(for: source)
                        Button {
                            guard state != .unavailable else { return }
                            settings.provider = source.rawValue
                            dismiss()
                        } label: {
                            HStack(spacing: 14) {
                                Image(systemName: source.rawValue == "hianime" ? "play.rectangle.fill" :
                                        "server.rack")
                                    .font(.system(size: 17))
                                    .foregroundStyle(state == .ready ? settings.accentColor : .secondary)
                                    .frame(width: 32)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(source.title).foregroundStyle(.primary)
                                        .font(.body.weight(.medium))
                                    Text(statusLabel(state))
                                        .font(.caption)
                                        .foregroundStyle(state == .unavailable ? .orange : .secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                if state == .checking {
                                    ProgressView().controlSize(.small)
                                } else if settings.provider == source.rawValue {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(settings.accentColor)
                                } else {
                                    Image(systemName: state == .ready ? "checkmark.circle" :
                                            "exclamationmark.circle")
                                        .foregroundStyle(state == .ready ? .green : .secondary)
                                }
                            }
                            .padding(.vertical, 7)
                        }
                        .disabled(state == .unavailable)
                    }
                } header: {
                    Text(ar ? "المصادر المتوفرة" : "Available sources")
                } footer: {
                    Text(ar
                         ? "يختبر OYAKON البحث والحلقات وروابط الفيديو. المصادر غير المتاحة تتوقف مؤقتاً."
                         : "OYAKON checks search, episodes, and actual playlists. Unavailable sources are temporarily disabled.")
                }
                Section {
                    Button {
                        Task { await sourceHealth.scan(force: true) }
                    } label: {
                        Label(ar ? "إعادة فحص المصادر" : "Check sources again",
                              systemImage: "arrow.clockwise")
                    }
                    .disabled(sourceHealth.isChecking)
                }
            }
            .navigationTitle(ar ? "مصادر الأنمي" : "Anime sources")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(ar ? "إغلاق" : "Done") { dismiss() }
                }
            }
            .task {
                await sourceHealth.scan()
                // Prevent persisting a dead provider across sessions.
                let current = AppSource(rawValue: settings.provider) ?? .hianime
                if sourceHealth.status(for: current) == .unavailable,
                   sourceHealth.status(for: .hianime) == .ready {
                    settings.provider = AppSource.hianime.rawValue
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func statusLabel(_ state: SourceHealthStore.State) -> String {
        switch state {
        case .checking: return ar ? "جارٍ فحص الفيديو…" : "Checking video…"
        case .ready: return ar ? "متاح • تم فحص الفيديو" : "Available • media verified"
        case .unavailable: return ar ? "غير متاح حالياً" : "Unavailable right now"
        case .unchecked: return ar ? "لم يتم فحصه بعد" : "Not checked yet"
        }
    }
}
