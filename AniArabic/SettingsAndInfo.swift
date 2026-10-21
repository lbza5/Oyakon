import SwiftUI

struct SettingsScreen: View {
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                AnilandarTheme.backgroundGradient.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 23) {
                        settingsGroup(
                            title: settings.t("language"),
                            icon: "globe",
                            subtitle: settings.language.nativeName
                        ) {
                            HStack(spacing: 12) {
                                languageButton(.arabic)
                                languageButton(.english)
                            }
                        }
                        settingsGroup(
                            title: settings.t("provider"),
                            icon: "server.rack",
                            subtitle: settings.t("browseSources")
                        ) {
                            VStack(spacing: 10) {
                                ForEach([
                                    ("hianime", "HiAnime"), ("anime3rb", "Anime3rb"),
                                    ("anime_slayer", "AnimeSlayer"), ("animeify", "Animeify")
                                ], id: \.0) { source in
                                    Button {
                                        settings.provider = source.0
                                    } label: {
                                        HStack {
                                            Text(source.1)
                                            Spacer()
                                            if settings.provider == source.0 {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .foregroundStyle(AnilandarTheme.cyan)
                                            }
                                        }
                                        .padding(13)
                                        .background(AnilandarTheme.raised,
                                                    in: RoundedRectangle(cornerRadius: 13))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }

                        settingsGroup(title: settings.t("appearance"),
                                      icon: "moon.stars.fill",
                                      subtitle: settings.t("darkMode")) {
                            HStack {
                                Image(systemName: "moon.fill")
                                    .foregroundStyle(AnilandarTheme.cyan)
                                Text(settings.t("darkMode"))
                                Spacer()
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(AnilandarTheme.cyan)
                            }
                            .padding(13)
                            .background(AnilandarTheme.raised,
                                        in: RoundedRectangle(cornerRadius: 13))
                        }
                    }
                    .padding(18)
                    .padding(.bottom, 30)
                }
            }
            .foregroundStyle(AnilandarTheme.text)
            .navigationTitle(settings.t("settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(settings.t("close")) { dismiss() }
                }
            }
        }
        .environment(\.layoutDirection, settings.language.direction)
        .preferredColorScheme(.dark)
        .presentationDragIndicator(.visible)
    }

    private func languageButton(_ language: AppLanguage) -> some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) { settings.language = language }
        } label: {
            HStack {
                Image(systemName: "globe")
                Text(language.nativeName)
                if settings.language == language {
                    Spacer()
                    Image(systemName: "checkmark.circle.fill")
                }
            }
            .font(.subheadline.bold())
            .foregroundStyle(settings.language == language
                             ? AnilandarTheme.background : AnilandarTheme.text)
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(settings.language == language
                        ? AnilandarTheme.cyan : AnilandarTheme.raised,
                        in: RoundedRectangle(cornerRadius: 13))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("language-\(language.rawValue)")
    }

    private func settingsGroup<Content: View>(title: String,
                                               icon: String,
                                               subtitle: String,
                                               @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 10) {
                Image(systemName: icon).foregroundStyle(AnilandarTheme.cyan)
                Text(title).font(.headline.bold())
                Spacer()
            }
            Text(subtitle).font(.caption).foregroundStyle(AnilandarTheme.muted)
            content()
        }
        .padding(17)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(AnilandarTheme.border))
    }
}

struct AboutScreen: View {
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                AnilandarTheme.backgroundGradient.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 20) {
                        Image("BrandMark")
                            .resizable().scaledToFit()
                            .frame(width: 110, height: 110)
                            .clipShape(RoundedRectangle(cornerRadius: 27))
                            .shadow(color: AnilandarTheme.cyan.opacity(0.19), radius: 21)
                        Text("Anilandar")
                            .font(.system(size: 33, weight: .heavy, design: .rounded))
                        Text(settings.t("tagline"))
                            .font(.callout)
                            .foregroundStyle(AnilandarTheme.muted)
                        Text(settings.t("aboutCopy"))
                            .font(.subheadline)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(AnilandarTheme.text)
                            .padding(.top, 12)
                        Divider().overlay(AnilandarTheme.border)
                        versionRow(settings.t("version"),
                                   Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.9.0")
                        versionRow(settings.t("build"),
                                   Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "9")
                        versionRow(settings.t("appearance"), "Midnight / Aqua")
                        Text(settings.t("thirdParty"))
                            .font(.caption)
                            .foregroundStyle(AnilandarTheme.muted)
                            .multilineTextAlignment(.center)
                            .padding(.top, 5)
                    }
                    .padding(25)
                    .frame(maxWidth: .infinity)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 28))
                    .padding(19)
                }
            }
            .foregroundStyle(AnilandarTheme.text)
            .navigationTitle(settings.t("about"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) {
                Button(settings.t("close")) { dismiss() }
            }}
        }
        .environment(\.layoutDirection, settings.language.direction)
        .preferredColorScheme(.dark)
        .presentationDragIndicator(.visible)
    }

    private func versionRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(AnilandarTheme.muted)
            Spacer()
            Text(value).fontWeight(.semibold)
        }
        .font(.subheadline)
    }
}

struct SupportScreen: View {
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.dismiss) private var dismiss

    // Configure this only after the developer provides their *public* creator URL.
    // Do not guess a donation username or collect payment data in-app.
    private let officialSupportURL: URL? = nil

    var body: some View {
        NavigationStack {
            ZStack {
                AnilandarTheme.backgroundGradient.ignoresSafeArea()
                VStack(spacing: 23) {
                    Image(systemName: "heart.text.square.fill")
                        .font(.system(size: 79))
                        .foregroundStyle(AnilandarTheme.cyan)
                    Text(settings.t("supportTitle"))
                        .font(.title2.bold())
                    Text(settings.t("supportCopy"))
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(AnilandarTheme.muted)
                    Text(settings.t("donationMethod"))
                        .font(.caption)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(AnilandarTheme.muted)
                        .padding(15)
                        .background(.regularMaterial,
                                    in: RoundedRectangle(cornerRadius: 18))
                    if let url = officialSupportURL {
                        Link(settings.t("donate"), destination: url)
                            .buttonStyle(.borderedProminent)
                    } else {
                        Label(settings.t("donationSoon"), systemImage: "lock.shield")
                            .font(.subheadline.bold())
                            .foregroundStyle(AnilandarTheme.cyan)
                            .padding(14)
                    }
                }
                .padding(26)
            }
            .foregroundStyle(AnilandarTheme.text)
            .navigationTitle(settings.t("donate"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) {
                Button(settings.t("close")) { dismiss() }
            }}
        }
        .environment(\.layoutDirection, settings.language.direction)
        .preferredColorScheme(.dark)
        .presentationDragIndicator(.visible)
    }
}
