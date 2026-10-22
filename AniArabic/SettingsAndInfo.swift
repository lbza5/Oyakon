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
                            SettingsRowLabel(title: settings.t("language"), symbol: "globe", color: settings.accentColor)
                        }
                        .accessibilityIdentifier("languagePicker")
                        Picker(selection: $settings.provider) {
                            ForEach(AppSource.allCases) { source in
                                Text(source.title).tag(source.rawValue)
                            }
                        } label: {
                            SettingsRowLabel(title: settings.t("provider"),
                                             symbol: "dot.radiowaves.left.and.right",
                                             color: settings.accentColor)
                        }
                        .accessibilityIdentifier("settingsSourcePicker")
                    } header: {
                        Text(copy("تفضيلاتك", "Your preferences"))
                    }
                    .listRowBackground(OyakonTheme.surface)

                    Section {
                        Picker(selection: $settings.appearance) {
                            ForEach(AppAppearance.allCases) { appearance in
                                Text(appearance.title(language: settings.language)).tag(appearance)
                            }
                        } label: {
                            SettingsRowLabel(title: settings.t("appearance"),
                                             symbol: "circle.lefthalf.filled",
                                             color: settings.accentColor)
                        }
                        .pickerStyle(.menu)
                        .accessibilityIdentifier("appearancePicker")

                        VStack(alignment: .leading, spacing: 16) {
                            Text(copy("لون التطبيق", "Accent color"))
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(OyakonTheme.text)
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 12) {
                                ForEach(AppAccent.allCases) { accent in
                                    accentButton(accent)
                                }
                            }
                            HStack(spacing: 12) {
                                Image(systemName: "paintpalette.fill")
                                    .font(.body)
                                    .foregroundStyle(settings.accentColor)
                                ColorPicker(
                                    copy("لون مخصّص", "Custom color"),
                                    selection: Binding(
                                        get: { settings.customAccentColor },
                                        set: { settings.setCustomAccent($0) }
                                    ),
                                    supportsOpacity: false
                                )
                                .font(.subheadline.weight(.medium))
                                .accessibilityIdentifier("customAccentPicker")
                                if settings.useCustomAccent {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(settings.accentColor)
                                        .accessibilityLabel(copy("تم اختيار اللون المخصّص", "Custom color selected"))
                                }
                            }
                            .padding(.horizontal, 13)
                            .padding(.vertical, 11)
                            .background(OyakonTheme.raised.opacity(0.56),
                                        in: RoundedRectangle(cornerRadius: 14))
                        }
                        .padding(.vertical, 9)
                    } header: {
                        Text(copy("المظهر والألوان", "Appearance & color"))
                    } footer: {
                        Text(copy("اختر المظهر الفاتح أو الداكن، أو اتبع إعدادات جهازك. تُحفظ اختياراتك تلقائياً.",
                                  "Choose light, dark, or your device appearance. Your preferences are saved automatically."))
                    }
                    .listRowBackground(OyakonTheme.surface)

                    Section {
                        NavigationLink {
                            AboutContent()
                                .navigationTitle(settings.t("about"))
                                .navigationBarTitleDisplayMode(.inline)
                        } label: {
                            SettingsRowLabel(title: settings.t("about"), symbol: "info.circle.fill", color: settings.accentColor)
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
                .tint(settings.accentColor)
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
        .preferredColorScheme(settings.appearance.colorScheme)
        .tint(settings.accentColor)
        .presentationDragIndicator(.visible)
    }

    private func accentButton(_ accent: AppAccent) -> some View {
        let selected = settings.accent == accent && !settings.useCustomAccent
        return Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                settings.accent = accent
                settings.useCustomAccent = false
            }
        } label: {
            VStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(accent.color)
                        .frame(width: 38, height: 38)
                    if selected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 22, height: 22)
                            .background(.black.opacity(0.56), in: Circle())
                    }
                }
                .frame(width: 48, height: 48)
                .overlay {
                    Circle()
                        .strokeBorder(selected ? OyakonTheme.text.opacity(0.7) : .clear, lineWidth: 1.5)
                }
                Text(accent.title(language: settings.language))
                    .font(.caption)
                    .foregroundStyle(OyakonTheme.text)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: 78, alignment: .top)
            .padding(.vertical, 8)
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accent.title(language: settings.language))
        .accessibilityValue(selected ? copy("محدّد", "Selected") : "")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("accent-\(accent.rawValue)")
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
        .preferredColorScheme(settings.appearance.colorScheme)
        .tint(settings.accentColor)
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
                            .shadow(color: settings.accentColor.opacity(0.20), radius: 32, y: 12)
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
        .preferredColorScheme(settings.appearance.colorScheme)
        .tint(settings.accentColor)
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
                            .foregroundStyle(LinearGradient(colors: [OyakonTheme.text, sakura],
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
                            .tint(settings.accentColor)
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
