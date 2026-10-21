import SwiftUI
import UIKit

private enum RootSection: String, CaseIterable {
    case home, search, favorites
    var symbol: String {
        switch self {
        case .home: return "house"
        case .search: return "magnifyingglass"
        case .favorites: return "heart"
        }
    }
}

struct ContentView: View {
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var catalog = AnimeCatalog()
    @StateObject private var favorites = FavoritesStore()
    @State private var section: RootSection = .home
    @State private var path: [AnimeRoute] = []
    @State private var showingSettings = false
    @State private var showingSupportPreview = false
    @State private var heroIndex = 0
    @FocusState private var searchFocused: Bool
    @Namespace private var dockSelection

    private let grid = [GridItem(.adaptive(minimum: 145), spacing: 16)]
    private var arabic: Bool { settings.language == .arabic }

    var body: some View {
        NavigationStack(path: $path) {
            ZStack(alignment: .bottom) {
                OyakonBackdrop()
                ScrollView {
                    VStack(alignment: .leading, spacing: 30) {
                        header
                        switch section {
                        case .home: homePage
                        case .search: searchPage
                        case .favorites: favoritesPage
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 10)
                    .padding(.bottom, 116)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
                .refreshable {
                    if section == .search {
                        await catalog.search(provider: settings.provider)
                    } else {
                        await catalog.refresh(provider: settings.provider)
                    }
                }
                floatingDock
                    .padding(.bottom, 10)
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: AnimeRoute.self) { route in
                AnimeDetailView(route: route)
                    .environmentObject(settings)
                    .environmentObject(favorites)
            }
        }
        .environment(\.layoutDirection, settings.language.direction)
        .preferredColorScheme(.dark)
        .tint(OyakonTheme.cyan)
        .sheet(isPresented: $showingSettings) { SettingsScreen().environmentObject(settings) }
        .sheet(isPresented: $showingSupportPreview) { SupportScreen().environmentObject(settings) }
        .onAppear {
            #if DEBUG
            let args = ProcessInfo.processInfo.arguments
            if let index = args.firstIndex(of: "-oyakon-preview-tab"), index + 1 < args.count,
               let tab = RootSection(rawValue: args[index + 1]) { section = tab }
            if let index = args.firstIndex(of: "-oyakon-preview-settings"), index + 1 < args.count {
                showingSupportPreview = args[index + 1] == "support"
            }
            #endif
        }
        .task { await catalog.refresh(provider: settings.provider) }
        .onChange(of: catalog.featured.map(\.id)) { _, items in
            if heroIndex >= min(4, items.count) { heroIndex = 0 }
        }
        .onChange(of: settings.provider) { _, provider in
            heroIndex = 0
            catalog.invalidateSource()
            Task { await catalog.refresh(provider: provider) }
            Task {
                guard settings.provider == provider else { return }
                if section == .search && !catalog.searchQuery.isEmpty {
                    await catalog.search(provider: provider)
                }
            }
        }
        .alert(settings.t("errorTitle"), isPresented: Binding(
            get: { catalog.error != nil },
            set: { if !$0 { catalog.error = nil } }
        )) {
            Button(settings.t("retry")) {
                Task {
                    if section == .search { await catalog.search(provider: settings.provider) }
                    else { await catalog.refresh(provider: settings.provider) }
                }
            }
            Button(settings.t("close"), role: .cancel) { catalog.error = nil }
        } message: { Text(settings.t("requestError")) }
    }

    private var header: some View {
        HStack(spacing: 11) {
            Image("BrandMark").resizable().scaledToFill()
                .frame(width: 43, height: 43)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("OYAKON")
                    .font(.system(size: 20, weight: .bold, design: .rounded)).tracking(1.5)
                Text(settings.providerName)
                    .font(.caption.weight(.medium)).foregroundStyle(OyakonTheme.muted)
            }
            Spacer(minLength: 4)
            GlassEffectContainer(spacing: 12) {
                HStack(spacing: 10) {
                    Menu {
                        Picker(settings.t("provider"), selection: $settings.provider) {
                            ForEach(AppSource.allCases) { source in
                                Text(source.title).tag(source.rawValue)
                            }
                        }
                    } label: { headerSymbol("dot.radiowaves.left.and.right") }
                    .accessibilityLabel(settings.t("changeSource"))
                    .accessibilityValue(settings.providerName)
                    .accessibilityIdentifier("sourceButton")
                    Button { showingSettings = true } label: { headerSymbol("gearshape") }
                        .accessibilityLabel(settings.t("settings"))
                        .accessibilityIdentifier("settingsButton")
                }
            }
        }
        .foregroundStyle(OyakonTheme.text)
    }

    private func headerSymbol(_ symbol: String) -> some View {
        Image(systemName: symbol).font(.system(size: 18, weight: .medium))
            .frame(width: 44, height: 44)
            .glassEffect(.regular.interactive(), in: .circle)
    }

    private var floatingDock: some View {
        GlassEffectContainer {
            HStack(spacing: 4) {
                ForEach(RootSection.allCases, id: \.self) { tab in
                    let active = section == tab
                    Button {
                        searchFocused = false
                        withAnimation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.78)) {
                            section = tab
                        }
                        UISelectionFeedbackGenerator().selectionChanged()
                    } label: {
                        Image(systemName: active && tab != .search ? tab.symbol + ".fill" : tab.symbol)
                            .font(.system(size: 23, weight: .medium))
                            .symbolEffect(.bounce, options: .nonRepeating, value: active && !reduceMotion)
                            .foregroundStyle(active ? OyakonTheme.text : OyakonTheme.muted)
                            .frame(width: 76, height: 54)
                            .background {
                                if active {
                                    Capsule().fill(.white.opacity(0.14))
                                        .matchedGeometryEffect(id: "selected", in: dockSelection)
                                }
                            }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(settings.t(tab.rawValue))
                    .accessibilityAddTraits(active ? .isSelected : [])
                    .accessibilityIdentifier("tab-\(tab.rawValue)")
                }
            }
            .padding(7)
            .glassEffect(.regular, in: .capsule)
        }
        .shadow(color: .black.opacity(0.35), radius: 24, y: 12)
    }

    private var homePage: some View {
        VStack(alignment: .leading, spacing: 28) {
            pageHeading(arabic ? "عالمك، بلا حدود." : "Your next obsession.",
                        subtitle: arabic ? "قصص تدهشك. وعوالم تنتظرك." : "Great stories. New worlds.")
            if catalog.discovering {
                loadingHome
            } else if !catalog.featured.isEmpty {
                featuredCarousel
                HStack {
                    Text(arabic ? "اكتشف المزيد" : "Worth discovering")
                        .font(.title2.bold())
                    Spacer()
                    Button {
                        withAnimation { section = .search }
                    } label: {
                        Image(systemName: arabic ? "arrow.left" : "arrow.right")
                            .font(.body.weight(.semibold)).frame(width: 44, height: 44)
                    }
                    .accessibilityLabel(settings.t("search"))
                }
                posterRail
                collectionShortcut
            } else {
                emptyState(symbol: "sparkles", title: settings.t("explore"),
                           message: settings.t("requestError"))
                HStack(spacing: 12) {
                    Button(settings.t("retry")) { Task { await catalog.refresh(provider: settings.provider) } }
                        .buttonStyle(.glassProminent)
                    Button(settings.t("search")) { section = .search }.buttonStyle(.glass)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var featuredCarousel: some View {
        VStack(spacing: 15) {
            TabView(selection: $heroIndex) {
                ForEach(Array(catalog.featured.prefix(4).enumerated()), id: \.element.id) { index, anime in
                    feature(anime).tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: 440)
            HStack(spacing: 6) {
                ForEach(0..<min(4, catalog.featured.count), id: \.self) { index in
                    Capsule().fill(index == heroIndex ? OyakonTheme.cyan : .white.opacity(0.18))
                        .frame(width: index == heroIndex ? 22 : 5, height: 5)
                }
            }
            .accessibilityLabel(arabic ? "مختارات اليوم" : "Featured today")
            .accessibilityValue("\(heroIndex + 1) / \(min(4, catalog.featured.count))")
        }
    }

    private func feature(_ anime: Anime) -> some View {
        ZStack(alignment: .bottomLeading) {
            RemotePoster(anime: anime, aspect: .landscape)
            LinearGradient(stops: [
                .init(color: .clear, location: 0.22),
                .init(color: .black.opacity(0.30), location: 0.45),
                .init(color: OyakonTheme.background.opacity(0.97), location: 1)
            ], startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 14) {
                Label(settings.t("featured"), systemImage: "sparkle")
                    .font(.caption.weight(.semibold)).foregroundStyle(OyakonTheme.cyan)
                Text(anime.displayTitle(for: settings.language))
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .lineLimit(3).multilineTextAlignment(.leading)
                HStack(spacing: 12) {
                    Button { open(anime) } label: {
                        Label(settings.t("watch"), systemImage: "play.fill")
                            .font(.subheadline.bold()).padding(.vertical, 7).padding(.horizontal, 8)
                    }
                    .buttonStyle(.glassProminent).tint(OyakonTheme.cyan)
                    Spacer(minLength: 0)
                    saveButton(anime, provider: settings.provider, size: 46)
                }
            }
            .padding(23)
        }
        .frame(height: 440)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 30).strokeBorder(.white.opacity(0.08)))
    }

    private var posterRail: some View {
        ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: 15) {
                ForEach(Array(catalog.featured.dropFirst(4).prefix(14))) { anime in
                    poster(anime, provider: settings.provider).frame(width: 146)
                }
            }
        }
        .scrollIndicators(.hidden)
        .contentMargins(.vertical, 2)
    }

    private var collectionShortcut: some View {
        Button {
            withAnimation { section = .favorites }
        } label: {
            HStack(spacing: 15) {
                Image(systemName: "heart.fill").font(.title2)
                    .foregroundStyle(OyakonTheme.sakura)
                    .frame(width: 53, height: 53)
                    .background(OyakonTheme.sakura.opacity(0.09), in: RoundedRectangle(cornerRadius: 18))
                VStack(alignment: .leading, spacing: 5) {
                    Text(arabic ? "قصصك المفضلة" : "A collection of your own").font(.headline)
                    Text(settings.t("favoritesInfo")).font(.caption).foregroundStyle(OyakonTheme.muted)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward").font(.caption.bold()).foregroundStyle(OyakonTheme.muted)
            }
            .padding(18)
            .background(OyakonTheme.surface, in: RoundedRectangle(cornerRadius: 26))
        }
        .buttonStyle(.plain)
    }

    private var searchPage: some View {
        VStack(alignment: .leading, spacing: 25) {
            pageHeading(settings.t("search"), subtitle: arabic ? "قصة جديدة تبدأ باسم." : "Every new story starts here.")
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass").foregroundStyle(OyakonTheme.cyan)
                TextField(settings.t("searchHint"), text: $catalog.searchQuery)
                    .font(.body).textInputAutocapitalization(.never).autocorrectionDisabled()
                    .focused($searchFocused).submitLabel(.search)
                    .onSubmit { searchFocused = false; Task { await catalog.search(provider: settings.provider) } }
                    .accessibilityIdentifier("animeSearchField")
                if !catalog.searchQuery.isEmpty {
                    Button { catalog.searchQuery = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(OyakonTheme.muted)
                            .frame(width: 28, height: 32)
                    }
                    .accessibilityLabel(arabic ? "مسح البحث" : "Clear search")
                }
            }
            .padding(.horizontal, 18).padding(.vertical, 13)
            .glassEffect(.regular, in: .capsule)
            .task(id: catalog.searchQuery) {
                let query = catalog.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !query.isEmpty else { await catalog.search(provider: settings.provider); return }
                do { try await Task.sleep(for: .milliseconds(450)) } catch { return }
                guard !Task.isCancelled else { return }
                await catalog.search(provider: settings.provider)
            }
            if catalog.searching {
                ProgressView(settings.t("loadingResults")).frame(maxWidth: .infinity, minHeight: 200)
            } else if catalog.results.isEmpty {
                emptyState(symbol: "sparkle.magnifyingglass",
                           title: catalog.searchQuery.isEmpty ? settings.t("emptySearch") : settings.t("emptyResults"),
                           message: arabic ? "ابحث بالعنوان عبر \(settings.providerName)" : "Find a title on \(settings.providerName)")
            } else {
                Text("\(settings.t("results")) · \(catalog.results.count)")
                    .font(.subheadline.weight(.medium)).foregroundStyle(OyakonTheme.muted)
                LazyVGrid(columns: grid, spacing: 24) {
                    ForEach(catalog.results) { anime in poster(anime, provider: settings.provider) }
                }
            }
        }
    }

    private var favoritesPage: some View {
        VStack(alignment: .leading, spacing: 26) {
            pageHeading(arabic ? "قصص تستحق العودة." : "Keep the ones you love.",
                        subtitle: settings.t("favoritesInfo"))
            if favorites.records.isEmpty {
                emptyState(symbol: "heart", title: settings.t("emptyFavorites"),
                           message: arabic ? "اضغط على القلب لحفظ أي عمل هنا." : "Tap a heart to make a story part of your collection.")
                Button(settings.t("explore")) { withAnimation { section = .home } }
                    .buttonStyle(.glassProminent).frame(maxWidth: .infinity)
            } else {
                HStack {
                    Text(settings.t("favorites")).font(.title3.bold())
                    Spacer()
                    Text("\(favorites.records.count)").font(.subheadline.monospacedDigit())
                        .foregroundStyle(OyakonTheme.muted)
                }
                LazyVGrid(columns: grid, spacing: 24) {
                    ForEach(favorites.records) { record in
                        poster(record.anime, provider: record.provider)
                    }
                }
            }
        }
    }

    private func poster(_ anime: Anime, provider: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Button { open(anime, provider: provider) } label: {
                RemotePoster(anime: anime, aspect: .portrait)
                    .aspectRatio(0.68, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 21, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(anime.displayTitle(for: settings.language))
            .overlay(alignment: .topTrailing) {
                saveButton(anime, provider: provider, size: 38).padding(8)
            }
            Text(anime.displayTitle(for: settings.language))
                .font(.subheadline.weight(.semibold)).lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: 42, alignment: .topLeading)
            Text(AppSource(rawValue: provider)?.title ?? provider)
                .font(.caption2).foregroundStyle(OyakonTheme.muted)
        }
    }

    private func saveButton(_ anime: Anime, provider: String, size: CGFloat) -> some View {
        let saved = favorites.isFavorite(anime, provider: provider)
        return Button {
            withAnimation(reduceMotion ? nil : .spring(response: 0.3)) { _ = favorites.toggle(anime, provider: provider) }
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        } label: {
            Image(systemName: saved ? "heart.fill" : "heart")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(saved ? OyakonTheme.sakura : OyakonTheme.text)
                .frame(width: size, height: size)
                .glassEffect(.regular.interactive(), in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(settings.t(saved ? "removeFavorite" : "addFavorite"))
        .accessibilityValue(anime.displayTitle(for: settings.language))
    }

    private func pageHeading(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(title).font(.system(size: 33, weight: .bold, design: .rounded))
                .tracking(arabic ? 0 : -0.8).fixedSize(horizontal: false, vertical: true)
            Text(subtitle).font(.subheadline).foregroundStyle(OyakonTheme.muted)
        }
    }

    private func emptyState(symbol: String, title: String, message: String) -> some View {
        VStack(spacing: 18) {
            Image(systemName: symbol).font(.system(size: 46, weight: .ultraLight))
                .foregroundStyle(OyakonTheme.cyan)
                .frame(width: 100, height: 100)
                .background(OyakonTheme.cyan.opacity(0.06), in: Circle())
            Text(title).font(.title3.bold()).multilineTextAlignment(.center)
            Text(message).font(.subheadline).foregroundStyle(OyakonTheme.muted)
                .multilineTextAlignment(.center).lineSpacing(4)
        }
        .padding(.horizontal, 20).padding(.vertical, 46)
        .frame(maxWidth: .infinity)
    }

    private var loadingHome: some View {
        VStack(spacing: 22) {
            RoundedRectangle(cornerRadius: 30).fill(OyakonTheme.surface)
                .frame(height: 360)
                .overlay { ProgressView(settings.t("loading")) }
            HStack(spacing: 15) {
                ForEach(0..<2, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 21).fill(OyakonTheme.surface).frame(height: 190)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(settings.t("loading"))
    }

    private func open(_ anime: Anime, provider: String? = nil) {
        searchFocused = false
        path.append(AnimeRoute(anime: anime, provider: provider ?? settings.provider))
    }
}

struct RemotePoster: View {
    enum PosterAspect { case portrait, landscape }
    let anime: Anime
    let aspect: PosterAspect

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                LinearGradient(colors: [OyakonTheme.raised, OyakonTheme.surface],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                AsyncImage(url: anime.posterURL) { phase in
                    if case .success(let image) = phase {
                        image.resizable().scaledToFill()
                    } else {
                        Image("BrandMark").resizable().scaledToFit()
                            .frame(width: 65, height: 65).clipShape(RoundedRectangle(cornerRadius: 20))
                            .opacity(0.42)
                    }
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height).clipped()
        }
        .accessibilityHidden(true)
    }
}

struct AnimePosterCard: View {
    let anime: Anime
    let language: AppLanguage
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            RemotePoster(anime: anime, aspect: .portrait)
                .aspectRatio(0.68, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 21, style: .continuous))
            Text(anime.displayTitle(for: language)).font(.subheadline.weight(.semibold))
                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: 42, alignment: .topLeading)
        }
        .foregroundStyle(OyakonTheme.text)
    }
}
