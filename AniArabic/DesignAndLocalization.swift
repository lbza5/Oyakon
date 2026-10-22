import SwiftUI
import Combine
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

enum OyakonTheme {
    // Sakura at midnight: solid reading surfaces, luminous native navigation.
    static let background = adaptive(light: (0.96, 0.97, 0.99), dark: (0.031, 0.047, 0.094))
    static let surface = adaptive(light: (1, 1, 1), dark: (0.065, 0.086, 0.145))
    static let raised = adaptive(light: (0.90, 0.92, 0.96), dark: (0.102, 0.125, 0.200))
    static let cyan = Color.accentColor
    static let violet = adaptive(light: (0.15, 0.42, 0.77), dark: (0.529, 0.788, 1))
    static let ice = violet
    static let sakura = Color(red: 0.973, green: 0.690, blue: 0.800)
    static let text = Color.primary
    static let muted = Color.secondary
    static let border = Color.primary.opacity(0.09)
    static let accentGradient = LinearGradient(
        colors: [Color(red: 0.98, green: 0.95, blue: 1.00), cyan, violet],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )
    static let backgroundGradient = LinearGradient(
        stops: [
            .init(color: raised.opacity(0.45), location: 0.00),
            .init(color: background, location: 0.48),
            .init(color: background, location: 1.00)
        ],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )

    private static func adaptive(light: (Double, Double, Double), dark: (Double, Double, Double)) -> Color {
        #if canImport(UIKit)
        return Color(uiColor: UIColor { traits in
            let rgb = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: rgb.0, green: rgb.1, blue: rgb.2, alpha: 1)
        })
        #elseif canImport(AppKit)
        return Color(nsColor: NSColor(name: nil) { appearance in
            let rgb = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return NSColor(red: rgb.0, green: rgb.1, blue: rgb.2, alpha: 1)
        })
        #else
        return Color(red: light.0, green: light.1, blue: light.2)
        #endif
    }
}

struct OyakonBackdrop: View {
    var body: some View {
        ZStack {
            OyakonTheme.backgroundGradient
            RadialGradient(
                colors: [OyakonTheme.cyan.opacity(0.07), .clear],
                center: .topTrailing, startRadius: 12, endRadius: 420
            )
            RadialGradient(
                colors: [OyakonTheme.violet.opacity(0.04), .clear],
                center: .bottomLeading, startRadius: 10, endRadius: 440
            )
        }.ignoresSafeArea()
    }
}

enum AppLanguage: String, CaseIterable, Identifiable {
    case arabic = "ar"
    case english = "en"
    var id: String { rawValue }
    var direction: LayoutDirection { self == .arabic ? .rightToLeft : .leftToRight }
    var nativeName: String { self == .arabic ? "العربية" : "English" }
}

enum AppAppearance: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
    func title(language: AppLanguage) -> String {
        switch self {
        case .system: return language == .arabic ? "تلقائي" : "System"
        case .light: return language == .arabic ? "فاتح" : "Light"
        case .dark: return language == .arabic ? "داكن" : "Dark"
        }
    }
}

enum AppAccent: String, CaseIterable, Identifiable {
    case sakura, iris, sky, mint, amber, rose
    var id: String { rawValue }
    var color: Color {
        switch self {
        case .sakura: return Color(red: 0.72, green: 0.32, blue: 0.54)
        case .iris: return Color(red: 0.47, green: 0.38, blue: 0.90)
        case .sky: return Color(red: 0.10, green: 0.46, blue: 0.86)
        case .mint: return Color(red: 0.10, green: 0.56, blue: 0.44)
        case .amber: return Color(red: 0.72, green: 0.43, blue: 0.08)
        case .rose: return Color(red: 0.84, green: 0.23, blue: 0.35)
        }
    }
    func title(language: AppLanguage) -> String {
        let ar = language == .arabic
        switch self {
        case .sakura: return ar ? "ساكورا" : "Sakura"
        case .iris: return ar ? "بنفسجي" : "Iris"
        case .sky: return ar ? "سماوي" : "Sky"
        case .mint: return ar ? "نعناعي" : "Mint"
        case .amber: return ar ? "كهرماني" : "Amber"
        case .rose: return ar ? "وردي" : "Rose"
        }
    }
}

@MainActor
final class AppSettings: ObservableObject {
    private let defaults: UserDefaults
    @Published var appearance: AppAppearance {
        didSet { defaults.set(appearance.rawValue, forKey: "oyakon.appearance") }
    }
    @Published var accent: AppAccent {
        didSet { defaults.set(accent.rawValue, forKey: "oyakon.accent") }
    }
    @Published var useCustomAccent: Bool {
        didSet { defaults.set(useCustomAccent, forKey: "oyakon.customAccentEnabled") }
    }
    @Published var customAccentHex: String {
        didSet { defaults.set(customAccentHex, forKey: "oyakon.customAccentHex") }
    }
    @Published var language: AppLanguage {
        didSet { defaults.set(language.rawValue, forKey: "anilandar.language") }
    }
    @Published var provider: String {
        didSet { defaults.set(provider, forKey: "anilandar.provider") }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        appearance = AppAppearance(rawValue: defaults.string(forKey: "oyakon.appearance") ?? "") ?? .system
        accent = AppAccent(rawValue: defaults.string(forKey: "oyakon.accent") ?? "") ?? .iris
        useCustomAccent = defaults.bool(forKey: "oyakon.customAccentEnabled")
        customAccentHex = defaults.string(forKey: "oyakon.customAccentHex") ?? "8C76E8"
        language = AppLanguage(rawValue: defaults.string(forKey: "anilandar.language") ?? "") ?? .arabic
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let index = args.firstIndex(of: "-oyakon-preview-language"), index + 1 < args.count,
           let previewLanguage = AppLanguage(rawValue: args[index + 1]) { language = previewLanguage }
        #endif
        let stored = defaults.string(forKey: "anilandar.provider")
        provider = ["hianime", "anime3rb", "anime_slayer", "animeify"].contains(stored ?? "") ? stored! : "hianime"
        #if DEBUG
        if let index = args.firstIndex(of: "-oyakon-preview-appearance"), index + 1 < args.count,
           let value = AppAppearance(rawValue: args[index + 1]) { appearance = value }
        if let index = args.firstIndex(of: "-oyakon-preview-accent"), index + 1 < args.count,
           let value = AppAccent(rawValue: args[index + 1]) { accent = value }
        #endif
    }

    var customAccentColor: Color { Self.color(hex: customAccentHex) }

    var accentColor: Color {
        useCustomAccent ? customAccentColor : accent.color
    }

    func setCustomAccent(_ color: Color) {
        #if canImport(UIKit)
        let native = UIColor(color)
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        guard native.getRed(&r, green: &g, blue: &b, alpha: &a) else { return }
        #elseif canImport(AppKit)
        guard let native = NSColor(color).usingColorSpace(.deviceRGB) else { return }
        let r = native.redComponent
        let g = native.greenComponent
        let b = native.blueComponent
        #else
        return
        #endif
        func component(_ x: CGFloat) -> Int { min(255, max(0, Int((x * 255).rounded()))) }
        customAccentHex = String(format: "%02X%02X%02X", component(r), component(g), component(b))
        useCustomAccent = true
    }

    private static func color(hex: String) -> Color {
        let clean = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        guard clean.count == 6, let value = UInt32(clean, radix: 16) else {
            return Color(red: 0.55, green: 0.46, blue: 0.91)
        }
        return Color(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }

    func t(_ key: String) -> String { LocalizedCopy.text(key, language: language) }

    var providerName: String {
        switch provider {
        case "anime3rb": return "Anime3rb"
        case "anime_slayer": return "AnimeSlayer"
        case "animeify": return "Animeify"
        default: return "HiAnime"
        }
    }
}

enum LocalizedCopy {
    private static let dictionary: [String: (String, String)] = [
        "tagline": ("عالم الأنمي بين يديك", "Anime, beautifully yours"),
        "home": ("الرئيسية", "Home"),
        "search": ("البحث", "Search"),
        "categories": ("التصنيفات", "Categories"),
        "favorites": ("المفضلة", "Favorites"),
        "settings": ("الإعدادات", "Settings"),
        "about": ("حول التطبيق", "About"),
        "donate": ("الدعم والتبرع", "Support"),
        "language": ("اللغة", "Language"),
        "provider": ("المصدر", "Source"),
        "changeSource": ("تغيير المصدر", "Choose source"),
        "welcome": ("اكتشف عوالم جديدة", "Discover new worlds"),
        "featured": ("مختارات اليوم", "Featured today"),
        "explore": ("اكتشف الأنمي", "Explore anime"),
        "newStories": ("قصص تستحق المشاهدة", "Stories worth watching"),
        "watch": ("عرض الحلقات", "View episodes"),
        "searchHint": ("ابحث عن مسلسل أو فيلم أنمي", "Search anime titles"),
        "searchAction": ("ابحث", "Search"),
        "results": ("نتائج البحث", "Search results"),
        "emptySearch": ("ابدأ بالبحث عن الأنمي المفضل لديك", "Search for your next favorite"),
        "emptyResults": ("لم نعثر على نتائج. جرّب اسماً آخر.", "No results. Try a different title."),
        "retry": ("إعادة المحاولة", "Try again"),
        "loading": ("جارٍ التحميل…", "Loading…"),
        "loadingResults": ("جارٍ البحث…", "Searching…"),
        "loadingEpisodes": ("جارٍ تحميل الحلقات…", "Loading episodes…"),
        "genres": ("استكشف حسب التصنيف", "Explore by genre"),
        "genreInfo": ("أنميات مخصصة للتصنيف الذي تختاره", "Titles in your selected genre"),
        "genreOnlyHiAnime": ("التصنيفات متوفرة حالياً عبر HiAnime.", "Genres are currently available via HiAnime."),
        "switchHiAnime": ("استخدام HiAnime", "Use HiAnime"),
        "emptyGenre": ("لا توجد نتائج لهذا التصنيف حالياً.", "No titles in this category right now."),
        "emptyFavorites": ("لم تضف أي أنمي إلى المفضلة بعد.", "You haven't saved any anime yet."),
        "favoritesInfo": ("احتفظ بعناوينك المفضلة في مكان واحد", "Your collection, all in one place"),
        "addFavorite": ("إضافة إلى المفضلة", "Add to favorites"),
        "removeFavorite": ("إزالة من المفضلة", "Remove from favorites"),
        "added": ("تمت الإضافة إلى المفضلة", "Added to favorites"),
        "removed": ("تمت الإزالة من المفضلة", "Removed from favorites"),
        "back": ("رجوع", "Back"),
        "episodes": ("الحلقات", "Episodes"),
        "episode": ("الحلقة", "Episode"),
        "noEpisodes": ("لا توجد حلقات متوفرة من هذا المصدر.", "No episodes are available from this source."),
        "quality": ("اختر الجودة أو المشغّل", "Choose quality or player"),
        "play": ("تشغيل", "Play"),
        "playInternal": ("التشغيل داخل التطبيق", "Play in app"),
        "openVLC": ("فتح بواسطة VLC", "Open with VLC"),
        "copyLink": ("نسخ رابط الفيديو", "Copy stream link"),
        "copied": ("تم نسخ الرابط", "Link copied"),
        "streamUnavailable": ("رابط الفيديو غير متوفر حالياً. جرّب خادماً آخر.", "No playable stream right now. Try another server."),
        "vlcHint": ("يمكنك لصق الرابط في VLC من قسم الشبكة.", "Paste the copied URL into VLC's Network screen."),
        "playbackTip": ("إذا تعذّر التشغيل، جرّب VLC أو انسخ الرابط.", "If playback fails, try VLC or copy the URL."),
        "close": ("إغلاق", "Close"),
        "errorTitle": ("حدث خطأ", "Something went wrong"),
        "requestError": ("تعذّر جلب البيانات. تحقق من اتصال الإنترنت وأعد المحاولة.", "Unable to load data. Check your connection and try again."),
        "networkError": ("تعذّر الاتصال بالخادم.", "Unable to reach the server."),
        "browseSources": ("المصادر", "Sources"),
        "noPoster": ("صورة غير متوفرة", "No poster available"),
        "version": ("الإصدار", "Version"),
        "build": ("رقم البناء", "Build"),
        "aboutCopy": ("تطبيق مستقل لاستكشاف الأنمي ومتابعة الحلقات. المحتوى وروابط التشغيل تأتي من مصادر خارجية.", "An independent anime discovery and playback app. Content and streams are provided by third-party sources."),
        "thirdParty": ("هذا التطبيق غير تابع لأي منصة بث أخرى.", "Not affiliated with any third-party streaming platform."),
        "supportTitle": ("ادعم تطوير OYAKON", "Support OYAKON"),
        "supportCopy": ("دعمك يساهم في تطوير OYAKON وتحسين تجربة المشاهدة. شكراً لكونك جزءاً من الرحلة.", "Your support helps OYAKON grow and makes every detail better. Thank you for being part of the journey."),
        "donationSoon": ("التبرعات غير مفعّلة حالياً", "Donations are not enabled yet"),
        "donationMethod": ("تابع إلى صفحة OYAKON الرسمية على Ko-fi لإتمام دعمك.", "Continue to OYAKON’s official Ko-fi page to support development."),
        "appearance": ("المظهر", "Appearance"),
        "darkMode": ("مظهر ليلي", "Dark appearance"),
        "action": ("أكشن", "Action"),
        "adventure": ("مغامرات", "Adventure"),
        "comedy": ("كوميديا", "Comedy"),
        "drama": ("دراما", "Drama"),
        "fantasy": ("فانتازيا", "Fantasy"),
        "romance": ("رومانسي", "Romance"),
        "sci-fi": ("خيال علمي", "Sci-Fi"),
        "mystery": ("غموض", "Mystery"),
        "sports": ("رياضة", "Sports"),
        "horror": ("رعب", "Horror"),
        "noStreams": ("لم يعثر المصدر على روابط تشغيل.", "No streaming links returned by this source."),
        "serviceStatus": ("حالة الخدمة", "Service status"),
        "developer": ("المطوّر", "Developer"),
        "continue": ("متابعة", "Continue"),
    ]

    static func text(_ key: String, language: AppLanguage) -> String {
        guard let pair = dictionary[key] else { return key }
        return language == .arabic ? pair.0 : pair.1
    }
}

struct Genre: Identifiable, Hashable {
    let id: String
    let icon: String
    let tint: Color

    static let all: [Genre] = [
        .init(id:"action", icon:"bolt.fill", tint:OyakonTheme.cyan),
        .init(id:"adventure", icon:"safari.fill", tint:OyakonTheme.violet),
        .init(id:"comedy", icon:"face.smiling.fill", tint:Color(red: 1, green: 0.80, blue: 0.51)),
        .init(id:"drama", icon:"theatermasks.fill", tint:Color(red: 0.93, green: 0.48, blue: 0.71)),
        .init(id:"fantasy", icon:"sparkles", tint:OyakonTheme.violet),
        .init(id:"romance", icon:"heart.fill", tint:Color(red: 1, green: 0.54, blue: 0.64)),
        .init(id:"sci-fi", icon:"moon.stars.fill", tint:OyakonTheme.cyan),
        .init(id:"mystery", icon:"eye.fill", tint:Color(red: 0.68, green: 0.77, blue: 1)),
        .init(id:"sports", icon:"figure.run", tint:Color(red: 0.68, green: 0.98, blue: 0.70)),
        .init(id:"horror", icon:"flame.fill", tint:Color(red: 1, green: 0.62, blue: 0.52))
    ]
}

enum AppSource: String, CaseIterable, Identifiable {
    case hianime, anime3rb, anime_slayer, animeify
    var id: String { rawValue }
    var title: String {
        switch self {
        case .hianime: return "HiAnime"
        case .anime3rb: return "Anime3rb"
        case .anime_slayer: return "AnimeSlayer"
        case .animeify: return "Animeify"
        }
    }
}

enum SupportConfiguration {
    // Set OYAKON_KOFI_URL in project.yml to the developer's verified public Ko-fi page.
    static var url: URL? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "OYAKON_KOFI_URL") as? String,
              let url = URL(string: value), url.scheme == "https",
              url.host?.lowercased() == "ko-fi.com", url.path.count > 1 else { return nil }
        return url
    }
}
