import SwiftUI

struct SettingsScreen: View {
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                OyakonBackdrop()
                Form {
                    Section {
                        HStack(spacing: 17) {
                            Image("BrandMark")
                                .resizable().scaledToFit()
                                .frame(width: 70, height: 70)
                                .clipShape(RoundedRectangle(cornerRadius: 19))
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 5) {
                                Text("OYAKON")
                                    .font(.system(size: 25, weight: .bold, design: .rounded))
                                    .tracking(1)
                                Text(settings.t("tagline"))
                                    .font(.subheadline)
                                    .foregroundStyle(OyakonTheme.muted)
                            }
                        }
                        .padding(.vertical, 14)
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))

                    Section {
                        Picker(selection: $settings.language) {
                            ForEach(AppLanguage.allCases) { language in
                                Text(language.nativeName).tag(language)
                            }
                        } label: {
                            SettingsRowLabel(title: settings.t("language"), symbol: "globe", color: OyakonTheme.cyan)
                        }
                        .accessibilityIdentifier("languagePicker")
                        Picker(selection: $settings.provider) {
                            ForEach(AppSource.allCases) { source in
                                Text(source.title).tag(source.rawValue)
                            }
                        } label: {
                            SettingsRowLabel(title: settings.t("provider"),
                                             symbol: "dot.radiowaves.left.and.right",
                                             color: OyakonTheme.violet)
                        }
                        .accessibilityIdentifier("settingsSourcePicker")
                        HStack {
                            SettingsRowLabel(title: settings.t("appearance"), symbol: "moon.fill", color: OyakonTheme.cyan)
                            Spacer()
                            Text(settings.t("darkMode"))
                                .font(.subheadline)
                                .foregroundStyle(OyakonTheme.muted)
                        }
                    } header: {
                        Text(copy("تفضيلاتك", "Your preferences"))
                    }
                    .listRowBackground(OyakonTheme.surface)

                    Section {
                        NavigationLink {
                            AboutContent()
                                .navigationTitle(settings.t("about"))
                                .navigationBarTitleDisplayMode(.inline)
                        } label: {
                            SettingsRowLabel(title: settings.t("about"), symbol: "info.circle.fill", color: OyakonTheme.cyan)
                        }
                        NavigationLink {
                            SupportContent()
                                .navigationTitle(settings.t("donate"))
                                .navigationBarTitleDisplayMode(.inline)
                        } label: {
                            HStack(spacing: 12) {
                                SettingsSymbol(symbol: "heart.fill", color: Color(red: 1, green: 0.66, blue: 0.79))
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(settings.t("supportTitle"))
                                        .foregroundStyle(OyakonTheme.text)
                                    Text(copy("ادعم التطوير عبر Ko-fi", "Support development on Ko-fi"))
                                        .font(.caption)
                                        .foregroundStyle(OyakonTheme.muted)
                                }
                                .padding(.vertical, 5)
                            }
                        }
                        .accessibilityIdentifier("supportLink")
                    } footer: {
                        Text("OYAKON · Joseph Fiki")
                            .font(.caption)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 18)
                    }
                    .listRowBackground(OyakonTheme.surface)
                }
                .scrollContentBackground(.hidden)
                .tint(OyakonTheme.cyan)
            }
            .foregroundStyle(OyakonTheme.text)
            .navigationTitle(settings.t("settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel(settings.t("close"))
                }
            }
        }
        .environment(\.layoutDirection, settings.language.direction)
        .preferredColorScheme(.dark)
        .presentationDragIndicator(.visible)
    }

    private func copy(_ ar: String, _ en: String) -> String {
        settings.language == .arabic ? ar : en
    }
}

private struct SettingsSymbol: View {
    let symbol: String
    let color: Color

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: 32, height: 32)
            .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 9))
            .accessibilityHidden(true)
    }
}

private struct SettingsRowLabel: View {
    let title: String
    let symbol: String
    let color: Color

    var body: some View {
        HStack(spacing: 12) {
            SettingsSymbol(symbol: symbol, color: color)
            Text(title).foregroundStyle(OyakonTheme.text)
        }
        .padding(.vertical, 3)
    }
}

struct AboutScreen: View {
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            AboutContent()
                .navigationTitle(settings.t("about"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { dismiss() } label: { Image(systemName: "xmark") }
                            .accessibilityLabel(settings.t("close"))
                    }
                }
        }
        .environment(\.layoutDirection, settings.language.direction)
        .preferredColorScheme(.dark)
        .presentationDragIndicator(.visible)
    }
}

private struct AboutContent: View {
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        ZStack {
            OyakonBackdrop()
            ScrollView {
                VStack(spacing: 27) {
                    VStack(spacing: 17) {
                        Image("BrandMark")
                            .resizable().scaledToFit()
                            .frame(width: 126, height: 126)
                            .clipShape(RoundedRectangle(cornerRadius: 32))
                            .shadow(color: OyakonTheme.violet.opacity(0.20), radius: 32, y: 12)
                            .accessibilityHidden(true)
                        Text("OYAKON")
                            .font(.system(size: 35, weight: .bold, design: .rounded))
                            .tracking(3)
                        Text(settings.t("tagline"))
                            .font(.subheadline)
                            .foregroundStyle(OyakonTheme.muted)
                    }
                    .padding(.top, 20)

                    Text(settings.t("aboutCopy"))
                        .font(.body)
                        .foregroundStyle(OyakonTheme.muted)
                        .multilineTextAlignment(.center)
                        .lineSpacing(5)
                        .padding(.horizontal, 12)

                    VStack(spacing: 18) {
                        infoRow(settings.t("developer"), "Joseph Fiki")
                        Divider().overlay(OyakonTheme.border)
                        infoRow(settings.t("version"),
                                Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")
                        infoRow(settings.t("build"),
                                Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1")
                    }
                    .padding(22)
                    .background(OyakonTheme.surface, in: RoundedRectangle(cornerRadius: 24))
                    .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(OyakonTheme.border.opacity(0.6)))

                    Text(settings.t("thirdParty"))
                        .font(.caption)
                        .foregroundStyle(OyakonTheme.muted)
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                        .padding(.horizontal, 12)
                }
                .padding(24)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
        }
        .foregroundStyle(OyakonTheme.text)
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 20) {
            Text(title).foregroundStyle(OyakonTheme.muted)
            Spacer(minLength: 0)
            Text(value).fontWeight(.medium)
                .multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
    }
}

struct SupportScreen: View {
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            SupportContent()
                .navigationTitle(settings.t("donate"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { dismiss() } label: { Image(systemName: "xmark") }
                            .accessibilityLabel(settings.t("close"))
                    }
                }
        }
        .environment(\.layoutDirection, settings.language.direction)
        .preferredColorScheme(.dark)
        .presentationDragIndicator(.visible)
    }
}

private struct SupportContent: View {
    @EnvironmentObject private var settings: AppSettings
    private let sakura = Color(red: 1, green: 0.66, blue: 0.79)

    var body: some View {
        ZStack {
            OyakonBackdrop()
            ScrollView {
                VStack(spacing: 25) {
                    ZStack {
                        Circle().fill(sakura.opacity(0.09))
                            .frame(width: 158, height: 158)
                        Circle().strokeBorder(sakura.opacity(0.17), lineWidth: 1)
                            .frame(width: 158, height: 158)
                        Image(systemName: "heart.fill")
                            .font(.system(size: 63, weight: .regular))
                            .foregroundStyle(LinearGradient(colors: [.white, sakura],
                                                            startPoint: .topLeading, endPoint: .bottomTrailing))
                            .shadow(color: sakura.opacity(0.25), radius: 18, y: 5)
                    }
                    .accessibilityHidden(true)
                    .padding(.top, 25)

                    VStack(spacing: 12) {
                        Text(settings.t("supportTitle"))
                            .font(.system(size: 29, weight: .bold))
                            .multilineTextAlignment(.center)
                        Text(copy("مساهمتك تساعد على تطوير OYAKON وتحسين تجربة المشاهدة. شكراً لكونك جزءاً من الرحلة.",
                                  "Your support helps OYAKON grow and makes the viewing experience better. Thank you for being part of the journey."))
                            .font(.body)
                            .foregroundStyle(OyakonTheme.muted)
                            .multilineTextAlignment(.center)
                            .lineSpacing(5)
                    }

                    VStack(spacing: 20) {
                        HStack(spacing: 13) {
                            SettingsSymbol(symbol: "cup.and.saucer.fill", color: sakura)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(copy("OYAKON على Ko-fi", "OYAKON on Ko-fi")).font(.headline)
                                Text("Joseph Fiki")
                                    .font(.subheadline)
                                    .foregroundStyle(OyakonTheme.muted)
                            }
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(OyakonTheme.muted)
                                .accessibilityHidden(true)
                        }
                        if let url = SupportConfiguration.url {
                            Link(destination: url) {
                                HStack(spacing: 9) {
                                    Image(systemName: "heart.fill")
                                    Text(copy("الدعم عبر Ko-fi", "Support on Ko-fi"))
                                        .fontWeight(.semibold)
                                }
                                .frame(maxWidth: .infinity, minHeight: 44)
                            }
                            .buttonStyle(.glassProminent)
                            .tint(sakura)
                            .accessibilityIdentifier("kofiSupportButton")
                            Text(url.host.map { $0 + url.path } ?? "Ko-fi")
                                .font(.caption)
                                .foregroundStyle(OyakonTheme.muted)
                                .environment(\.layoutDirection, .leftToRight)
                        } else {
                            Text(settings.t("donationSoon"))
                                .font(.subheadline)
                                .foregroundStyle(OyakonTheme.muted)
                        }
                    }
                    .padding(23)
                    .background(OyakonTheme.surface, in: RoundedRectangle(cornerRadius: 26))
                    .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(sakura.opacity(0.14)))

                    Text(copy("سيفتح Ko-fi في المتصفح لإتمام الدعم بأمان.",
                              "Ko-fi opens in your browser to complete your support securely."))
                        .font(.caption)
                        .foregroundStyle(OyakonTheme.muted)
                        .multilineTextAlignment(.center)
                        .lineSpacing(3)
                        .padding(.horizontal, 15)
                }
                .padding(24)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
        }
        .foregroundStyle(OyakonTheme.text)
    }

    private func copy(_ ar: String, _ en: String) -> String {
        settings.language == .arabic ? ar : en
    }
}
