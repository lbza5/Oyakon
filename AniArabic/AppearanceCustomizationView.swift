import SwiftUI

/// A dedicated destination launched from Settings. Preferences persist immediately.
struct AppearanceCustomizationView: View {
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func copy(_ ar: String, _ en: String) -> String {
        settings.language == .arabic ? ar : en
    }

    var body: some View {
        Form {
            Section {
                preview
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .listRowBackground(Color.clear)
            } header: {
                Text(copy("معاينة", "Live preview"))
            }

            Section {
                Picker(copy("المظهر", "Appearance"), selection: $settings.appearance) {
                    ForEach(AppAppearance.allCases) { style in
                        Text(style.title(language: settings.language)).tag(style)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("appearancePicker")

                HStack(spacing: 12) {
                    Image(systemName: "iphone.gen3")
                        .foregroundStyle(settings.accentColor)
                    Text(copy("استخدام إعدادات الجهاز", "Follow device setting"))
                    Spacer()
                    if settings.appearance == .system {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(settings.accentColor)
                    }
                }
                .font(.footnote)
            } header: {
                Text(copy("الوضع", "Theme"))
            } footer: {
                Text(copy("اختر الفاتح أو الداكن، أو اسمح للتطبيق باتباع إعدادات iPhone.",
                          "Use light, dark, or follow your iPhone's appearance automatically."))
            }

            Section {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 12) {
                    ForEach(AppAccent.allCases) { accent in
                        preset(accent)
                    }
                }
                .padding(.vertical, 8)

                ColorPicker(
                    copy("لون مخصص", "Custom color"),
                    selection: Binding(
                        get: { settings.customAccentColor },
                        set: { settings.setCustomAccent($0) }
                    ),
                    supportsOpacity: false
                )
                .accessibilityIdentifier("customAccentPicker")
                .padding(.vertical, 6)

                if settings.useCustomAccent {
                    HStack(spacing: 10) {
                        Circle().fill(settings.accentColor).frame(width: 22, height: 22)
                        Text("#" + settings.customAccentHex)
                            .font(.system(.subheadline, design: .monospaced))
                        Spacer()
                        Button(copy("استعادة الافتراضي", "Use preset")) {
                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                                settings.useCustomAccent = false
                            }
                        }
                        .font(.footnote.weight(.semibold))
                    }
                    .accessibilityIdentifier("customColorSelected")
                }
            } header: {
                Text(copy("اللون الرئيسي", "App accent"))
            } footer: {
                Text(copy("يتم حفظ المظهر واللون تلقائياً.", "Your selections are saved automatically."))
            }
        }
        .navigationTitle(copy("تخصيص التطبيق", "Customize appearance"))
        .navigationBarTitleDisplayMode(.inline)
        .scrollContentBackground(.hidden)
        .background(OyakonBackdrop())
        .tint(settings.accentColor)
        .preferredColorScheme(settings.appearance.colorScheme)
        .environment(\.layoutDirection, settings.language.direction)
    }

    private var preview: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Image("BrandMark")
                    .resizable().scaledToFit()
                    .frame(width: 40, height: 40)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 2) {
                    Text("OYAKON").font(.headline.bold())
                    Text(copy("تجربة المعاينة", "Live preview"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "sparkles")
                    .foregroundStyle(settings.accentColor)
            }
            .padding(14)
            .glassEffect(.regular, in: .rect(cornerRadius: 20))

            HStack(spacing: 8) {
                Image(systemName: "play.fill")
                Text(copy("بدء المشاهدة", "Start watching"))
                Spacer()
                Image(systemName: "arrow.up.right")
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .padding(13)
            .background(settings.accentColor, in: RoundedRectangle(cornerRadius: 14))
            .accessibilityHidden(true)
        }
        .padding(16)
        .background(OyakonTheme.surface.opacity(0.65), in: RoundedRectangle(cornerRadius: 25))
    }

    private func preset(_ option: AppAccent) -> some View {
        let selected = settings.accent == option && !settings.useCustomAccent
        return Button {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                settings.accent = option
                settings.useCustomAccent = false
            }
        } label: {
            VStack(spacing: 7) {
                ZStack {
                    Circle().fill(option.color).frame(width: 43, height: 43)
                    if selected {
                        Image(systemName: "checkmark")
                            .font(.caption.bold())
                            .foregroundStyle(.white)
                            .frame(width: 24, height: 24)
                            .background(.black.opacity(0.48), in: Circle())
                    }
                }
                Text(option.title(language: settings.language))
                    .font(.caption)
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: 78)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(option.title(language: settings.language))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("accent-" + option.rawValue)
    }
}
