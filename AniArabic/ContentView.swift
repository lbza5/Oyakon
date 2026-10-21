import SwiftUI

private enum RootSection: Hashable {
    case home, search, categories, favorites
}

struct ContentView: View {
    @EnvironmentObject private var settings: AppSettings
    @StateObject private var catalog = AnimeCatalog()
    @StateObject private var favorites = FavoritesStore()

    @State private var section: RootSection = .home
    @State private var path: [AnimeRoute] = []
    @State private var menuIsOpen = false
    @State private var showingAbout = false
    @State private var showingSupport = false
    @State private var showingSettings = false

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        NavigationStack(path: $path) {
            ZStack(alignment: .leading) {
                OyakonBackdrop()

                VStack(spacing: 0) {
                    header
                        .padding(.horizontal, 20)
                        .padding(.top, 8)
                        .padding(.bottom, 12)

                    ScrollView {
                        VStack(alignment: .leading, spacing: 25) {
                            switch section {
                            case .home: homePage
                            case .search: searchPage
                            case .categories: categoriesPage
                            case .favorites: favoritesPage
                            }
                        }
                        .padding(.horizontal, 18)
                        .padding(.bottom, 40)
                    }
                    .scrollIndicators(.hidden)
                    .scrollDismissesKeyboard(.interactively)

                    bottomBar
                        .padding(.horizontal, 14)
                        .padding(.bottom, 6)
                }

                if menuIsOpen {
                    Color.black.opacity(0.62)
                        .ignoresSafeArea()
                        .onTapGesture { withAnimation(.easeInOut(duration: 0.26)) { menuIsOpen = false } }
                        .transition(.opacity)
                        .zIndex(2)

                    drawer
                        .transition(.move(edge: .leading).combined(with: .opacity))
                        .zIndex(3)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: AnimeRoute.self) { selected in
                AnimeDetailView(route: selected)
                    .environmentObject(settings)
                    .environmentObject(favorites)
            }
        }
        .environment(\.layoutDirection, settings.language.direction)
        .tint(OyakonTheme.cyan)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showingAbout) { AboutScreen() }
        .sheet(isPresented: $showingSupport) { SupportScreen() }
        .sheet(isPresented: $showingSettings) { SettingsScreen() }
        .task { await catalog.refresh(provider: settings.provider) }
        .onChange(of: settings.provider) { _, value in
            Task {
                await catalog.sourceChanged(provider: value)
                if section == .categories { await catalog.chooseGenre(catalog.selectedGenre, provider: value) }
            }
        }
        .alert(settings.t("errorTitle"), isPresented: Binding(
            get: { catalog.error != nil },
            set: { if !$0 { catalog.error = nil } }
        )) {
            Button(settings.t("close"), role: .cancel) { catalog.error = nil }
        } message: { Text(settings.t("requestError")) }
    }

    // MARK: - Header, navigation, hamburger
    private var header: some View {
        HStack(spacing: 13) {
            Button {
                withAnimation(.spring(response: 0.33, dampingFraction: 0.86)) { menuIsOpen.toggle() }
            } label: {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 20, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .glassEffect(.regular, in: .rect(cornerRadius: 15))
            }
            .accessibilityLabel(settings.t("settings"))
            .accessibilityIdentifier("menuButton")

            Image("BrandMark")
                .resizable()
                .scaledToFit()
                .frame(width: 43, height: 43)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 2) {
                Text("OYAKON")
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                    .foregroundStyle(OyakonTheme.text)
                Text(settings.t("tagline"))
                    .font(.system(size: 10.5))
                    .lineLimit(1)
                    .foregroundStyle(OyakonTheme.muted)
            }
            Spacer(minLength: 4)
            Menu {
                ForEach([
                    ("hianime", "HiAnime"), ("anime3rb", "Anime3rb"),
                    ("anime_slayer", "AnimeSlayer"), ("animeify", "Animeify")
                ], id: \.0) { value in
                    Button {
                        settings.provider = value.0
                    } label: {
                        if value.0 == settings.provider {
                            Label(value.1, systemImage: "checkmark")
                        } else { Text(value.1) }
                    }
                }
            } label: {
                Image(systemName: "server.rack")
                    .font(.system(size: 17, weight: .semibold))
                    .frame(width: 42, height: 42)
                    .glassEffect(.regular, in: .rect(cornerRadius: 14))
            }
            .accessibilityLabel(settings.t("changeSource"))
        }
        .foregroundStyle(OyakonTheme.text)
    }

    private func changeSection(_ next: RootSection) {
        section = next
        menuIsOpen = false
        if next == .categories {
            Task { await catalog.chooseGenre(catalog.selectedGenre, provider: settings.provider) }
        }
    }

    private var drawer: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image("BrandMark").resizable().scaledToFit()
                    .frame(width: 58, height: 58)
                    .clipShape(RoundedRectangle(cornerRadius: 15))
                VStack(alignment: .leading, spacing: 3) {
                    Text("OYAKON").font(.title2.bold())
                    Text(settings.t("tagline")).font(.caption).foregroundStyle(OyakonTheme.muted)
                }
                Spacer(minLength: 0)
            }
            .padding(.bottom, 20)
            drawerButton("home", icon: "house.fill") { changeSection(.home) }
            drawerButton("search", icon: "magnifyingglass") { changeSection(.search) }
            drawerButton("categories", icon: "square.grid.2x2.fill") { changeSection(.categories) }
            drawerButton("favorites", icon: "heart.fill") { changeSection(.favorites) }
            Rectangle().fill(OyakonTheme.border).frame(height: 1).padding(.vertical, 13)
            drawerButton("settings", icon: "slider.horizontal.3") {
                menuIsOpen = false; showingSettings = true
            }
            drawerButton("about", icon: "info.circle.fill") {
                menuIsOpen = false; showingAbout = true
            }
            drawerButton("donate", icon: "gift.fill") {
                menuIsOpen = false; showingSupport = true
            }
            Spacer()
            HStack {
                Image(systemName: "sparkle")
                Text("OYAKON")
                    .tracking(2)
            }
            .font(.caption2.bold())
            .foregroundStyle(OyakonTheme.muted)
        }
        .padding(.horizontal, 22)
        .padding(.top, 24)
        .padding(.bottom, 28)
        .frame(width: 305)
        .frame(maxHeight: .infinity)
        .background(.regularMaterial, in: UnevenRoundedRectangle(
            topLeadingRadius: 0, bottomLeadingRadius: 0,
            bottomTrailingRadius: 27, topTrailingRadius: 27
        ))
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(LinearGradient(colors: [.white.opacity(0.30), OyakonTheme.violet.opacity(0.06)],
                                     startPoint: .top, endPoint: .bottom))
                .frame(width: 1)
        }
    }

    private func drawerButton(_ key: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .frame(width: 26)
                    .foregroundStyle(OyakonTheme.cyan)
                Text(settings.t(key))
                    .font(.system(size: 16, weight: .medium))
                Spacer()
            }
            .foregroundStyle(OyakonTheme.text)
            .padding(.vertical, 14)
            .padding(.horizontal, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var bottomBar: some View {
        HStack(spacing: 4) {
            tab(.home, "home", icon: "house.fill")
            tab(.search, "search", icon: "magnifyingglass")
            tab(.categories, "categories", icon: "square.grid.2x2.fill")
            tab(.favorites, "favorites", icon: "heart.fill")
        }
        .padding(7)
        .glassEffect(.regular, in: .rect(cornerRadius: 29))
        .overlay(RoundedRectangle(cornerRadius: 29).stroke(.white.opacity(0.23), lineWidth: 0.8))
        .shadow(color: .black.opacity(0.30), radius: 23, y: 8)
    }

    private func tab(_ value: RootSection, _ key: String, icon: String) -> some View {
        let active = section == value
        return Button {
            withAnimation(.easeInOut(duration: 0.19)) { changeSection(value) }
        } label: {
            VStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 19, weight: .semibold))
                Text(settings.t(key)).font(.system(size: 10, weight: .medium)).lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(active ? OyakonTheme.text : OyakonTheme.muted)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .background(active ? Color.white.opacity(0.18) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 21))
            .overlay {
                if active {
                    RoundedRectangle(cornerRadius: 21)
                        .stroke(OyakonTheme.cyan.opacity(0.5), lineWidth: 1)
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Pages
    private var homePage: some View {
        VStack(alignment: .leading, spacing: 23) {
            sectionTitle(settings.t("welcome"), subtitle: settings.t("newStories"))
            if catalog.discovering {
                ProgressView(settings.t("loading")).frame(maxWidth: .infinity, minHeight: 210)
            } else if let first = catalog.featured.first {
                hero(first)
                quickGenreRail
                sectionTitle(settings.t("featured"), subtitle: settings.t("explore"))
                trendingRail
                sectionTitle(settings.t("newStories"), subtitle: settings.t("explore"))
                posterGrid(Array(catalog.featured.dropFirst().prefix(12)))
            } else {
                homeEmptyState
            }
        }
    }

    private var quickGenreRail: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle(settings.t("genres"), subtitle: settings.t("genreInfo"))
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(Genre.all.prefix(6)) { genre in
                        Button {
                            section = .categories
                            Task {
                                await catalog.chooseGenre(genre.id, provider: settings.provider)
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: genre.icon)
                                    .foregroundStyle(genre.tint)
                                    .font(.system(size: 16, weight: .semibold))
                                Text(settings.t(genre.id))
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(OyakonTheme.text)
                            }
                            .padding(.horizontal, 15)
                            .padding(.vertical, 12)
                            .glassEffect(.regular, in: .capsule)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
            }
            .scrollIndicators(.hidden)
        }
    }

    private var trendingRail: some View {
        ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: 13) {
                ForEach(Array(catalog.featured.dropFirst().prefix(9))) { anime in
                    Button {
                        path.append(AnimeRoute(anime: anime, provider: settings.provider))
                    } label: {
                        AnimePosterCard(anime: anime, language: settings.language)
                            .frame(width: 154)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 3)
        }
        .scrollIndicators(.hidden)
    }

    private var homeEmptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "sparkles.tv.fill").font(.system(size: 46))
                .foregroundStyle(OyakonTheme.cyan)
            Text(settings.t("explore")).font(.title3.bold())
            Button(settings.t("searchAction")) { changeSection(.search) }
                .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, minHeight: 230)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
    }

    private func hero(_ anime: Anime) -> some View {
        Button {
            path.append(AnimeRoute(anime: anime, provider: settings.provider))
        } label: {
            ZStack(alignment: .bottomLeading) {
                RemotePoster(anime: anime, aspect: .landscape)
                    .frame(height: 330)
                LinearGradient(colors: [.clear, .black.opacity(0.8), OyakonTheme.background],
                               startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 12) {
                    Spacer()
                    Label(settings.t("featured"), systemImage: "sparkles")
                        .font(.caption.bold())
                        .foregroundStyle(OyakonTheme.cyan)
                    Text(anime.displayTitle(for: settings.language))
                        .font(.system(size: 29, weight: .heavy))
                        .foregroundStyle(.white)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                    HStack {
                        Label(settings.t("watch"), systemImage: "play.fill")
                            .font(.subheadline.bold())
                            .foregroundStyle(OyakonTheme.background)
                            .padding(.horizontal, 19)
                            .padding(.vertical, 12)
                            .background(OyakonTheme.accentGradient, in: Capsule())
                        Spacer()
                    }
                }
                .padding(21)
            }
            .frame(height: 330)
            .clipShape(RoundedRectangle(cornerRadius: 27))
            .overlay(RoundedRectangle(cornerRadius: 27).stroke(OyakonTheme.border))
        }
        .buttonStyle(.plain)
    }

    private var searchPage: some View {
        VStack(alignment: .leading, spacing: 18) {
            sectionTitle(settings.t("search"), subtitle: settings.t("searchHint"))
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass").foregroundStyle(OyakonTheme.cyan)
                TextField(settings.t("searchHint"), text: $catalog.searchQuery)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onSubmit { Task { await catalog.search(provider: settings.provider) } }
                    .accessibilityIdentifier("animeSearchField")
                if !catalog.searchQuery.isEmpty {
                    Button {
                        Task { await catalog.search(provider: settings.provider) }
                    } label: {
                        Image(systemName: "arrow.up").font(.subheadline.bold())
                            .foregroundStyle(OyakonTheme.background)
                            .frame(width: 34, height: 34)
                            .background(OyakonTheme.cyan, in: Circle())
                    }
                }
            }
            .padding(15)
            .glassEffect(.regular, in: .rect(cornerRadius: 18))
            if catalog.searching {
                ProgressView(settings.t("loadingResults"))
                    .frame(maxWidth: .infinity, minHeight: 160)
            } else if catalog.results.isEmpty {
                emptyState(icon: "magnifyingglass", text: catalog.searchQuery.isEmpty
                           ? settings.t("emptySearch") : settings.t("emptyResults"))
            } else {
                sectionTitle(settings.t("results"), subtitle: "\(catalog.results.count)")
                posterGrid(catalog.results)
            }
        }
    }

    private var categoriesPage: some View {
        VStack(alignment: .leading, spacing: 18) {
            sectionTitle(settings.t("genres"), subtitle: settings.t("genreInfo"))
            if settings.provider != "hianime" {
                emptyState(icon: "server.rack", text: settings.t("genreOnlyHiAnime"))
                Button(settings.t("switchHiAnime")) { settings.provider = "hianime" }
                    .buttonStyle(.borderedProminent)
            } else {
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(Genre.all) { genre in
                        Button {
                            Task { await catalog.chooseGenre(genre.id, provider: settings.provider) }
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: genre.icon)
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundStyle(genre.tint)
                                    .frame(width: 26)
                                Text(settings.t(genre.id))
                                    .font(.subheadline.bold())
                                    .foregroundStyle(OyakonTheme.text)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 12)
                            .frame(height: 58)
                            .glassEffect(.regular, in: .rect(cornerRadius: 18))
                            .overlay {
                                RoundedRectangle(cornerRadius: 16)
                                    .stroke(genre.id == catalog.selectedGenre
                                            ? OyakonTheme.cyan : OyakonTheme.border, lineWidth: 1.2)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                if catalog.loadingCategory {
                    ProgressView(settings.t("loading"))
                        .frame(maxWidth: .infinity, minHeight: 150)
                } else if catalog.categoryResults.isEmpty {
                    emptyState(icon: "square.grid.2x2", text: settings.t("emptyGenre"))
                } else {
                    let label = settings.t(catalog.selectedGenre)
                    sectionTitle(label, subtitle: "\(catalog.categoryResults.count)")
                    posterGrid(catalog.categoryResults)
                }
            }
        }
    }

    private var favoritesPage: some View {
        VStack(alignment: .leading, spacing: 20) {
            sectionTitle(settings.t("favorites"), subtitle: settings.t("favoritesInfo"))
            if favorites.records.isEmpty {
                emptyState(icon: "heart", text: settings.t("emptyFavorites"))
            } else {
                LazyVGrid(columns: columns, spacing: 17) {
                    ForEach(favorites.records) { record in
                        Button {
                            path.append(AnimeRoute(anime: record.anime, provider: record.provider))
                        } label: {
                            AnimePosterCard(anime: record.anime, language: settings.language)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func posterGrid(_ animes: [Anime]) -> some View {
        LazyVGrid(columns: columns, spacing: 17) {
            ForEach(animes) { anime in
                Button {
                    path.append(AnimeRoute(anime: anime, provider: settings.provider))
                } label: {
                    AnimePosterCard(anime: anime, language: settings.language)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func sectionTitle(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Capsule().fill(OyakonTheme.cyan).frame(width: 4, height: 23)
                Text(title)
                    .font(.system(size: 23, weight: .bold))
                    .foregroundStyle(OyakonTheme.text)
            }
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(OyakonTheme.muted)
        }
    }

    private func emptyState(icon: String, text: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 41, weight: .light))
                .foregroundStyle(OyakonTheme.cyan)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(OyakonTheme.muted)
                .multilineTextAlignment(.center)
        }
        .padding(30)
        .frame(maxWidth: .infinity, minHeight: 175)
        .glassEffect(.regular, in: .rect(cornerRadius: 22))
    }
}

// MARK: - Image presentation
struct RemotePoster: View {
    enum PosterAspect { case portrait, landscape }
    let anime: Anime
    let aspect: PosterAspect

    var body: some View {
        GeometryReader { bounds in
            ZStack {
                LinearGradient(colors: [OyakonTheme.raised,
                                        OyakonTheme.violet.opacity(0.43),
                                        OyakonTheme.background],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                if let url = anime.posterURL {
                    AsyncImage(url: url) { phase in
                        if case .success(let image) = phase {
                            image.resizable()
                                .scaledToFill()
                                .frame(width: bounds.size.width, height: bounds.size.height)
                                .clipped()
                        } else {
                            Image("BrandMark").resizable().scaledToFit()
                                .frame(width: 70, height: 70).opacity(0.54)
                        }
                    }
                } else {
                    Image("BrandMark").resizable().scaledToFit()
                        .frame(width: 70, height: 70).opacity(0.54)
                }
            }
            .frame(width: bounds.size.width, height: bounds.size.height)
            .clipped()
        }
    }
}

struct AnimePosterCard: View {
    let anime: Anime
    let language: AppLanguage

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            RemotePoster(anime: anime, aspect: .portrait)
                .aspectRatio(0.72, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .overlay {
                    RoundedRectangle(cornerRadius: 16).stroke(OyakonTheme.border)
                }
            Text(anime.displayTitle(for: language))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(OyakonTheme.text)
                .lineLimit(2)
                .frame(height: 40, alignment: .topLeading)
                .multilineTextAlignment(.leading)
            HStack(spacing: 5) {
                Circle().fill(OyakonTheme.cyan).frame(width: 5, height: 5)
                Text("ANIME").tracking(1)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(OyakonTheme.muted)
                Spacer()
            }
        }
    }
}
