# OYAKON for iPhone — 1.0.0 beta

A native SwiftUI anime discovery and playback app. Built with iOS 26 Liquid Glass and a clear, consistent Obsidian / Pearl / Lilac design system.

## Features

- Fully localized in **Modern Standard Arabic and English**; switch language in Settings.
- Four main destinations: Home, Search, Categories, Favorites.
- Animated branded startup experience and reproducible **1024 × 1024** app icon.
- Categories use real provider genre requests and update when you choose a new category.
- Native iOS detail navigation with a single system back button.
- Favorites saved locally and indexed by **provider + anime ID**. Previous data (v1/v2) is migrated.
- Episode lists, quality selection, hosted HLS playback and a secondary VLC deep-link/copy-link option.
- Hamburger menu: Home, Search, Categories, Favorites, Settings, About, Support.
- About shows the actual **version** and **build** from the signed app's bundle.

## Architecture

- `AniArabic/Core.swift`: models, network client, catalog logic, favorites persistence.
- `AniArabic/DesignAndLocalization.swift`: styles, language data, category definitions.
- `AniArabic/ContentView.swift`: home, search, categories, favorites, navigation and shared image cards.
- `AniArabic/AnimeDetailPage.swift`: isolated detail/episode state, media playback.
- `AniArabic/SettingsAndInfo.swift`: settings, about and support.
- `AniArabic/LaunchExperience.swift`: animated splash.
- `scripts/generate_brand.py`: creates the iOS app icon and splash logo with Pillow + NumPy.
- `backend/`: existing FastAPI service and HLS proxy.

## Backend

The iPhone app uses `https://ani-arabic-api.onrender.com` directly, without showing API configuration to users. This service must remain deployed and reachable. Sources can change or become unavailable, and media rights and platform terms remain the responsibility of the operator.

`/browse?provider=hianime&genre=action` loads the Action category, while e.g. `genre=romance` loads a different genre. Some anime legitimately appear in several genres.

## Build

Push to GitHub, open **Actions → Build unsigned iOS IPA** and wait for the **OYAKON-unsigned-IPA** artifact. The workflow uses macOS/Xcode, creates raster assets from the icon source, builds and packages an **unsigned** IPA. Sign the IPA before installation, e.g. using the user's own Apple ID development signing.

Do not change `PRODUCT_BUNDLE_IDENTIFIER` unless you intentionally want to install a distinct app. Keeping the current ID permits upgrade and local favorites migration.

## Donations — suggested setup

Use a creator account on **Ko-fi**, create an official public profile and obtain a URL like `https://ko-fi.com/YOUR_PUBLIC_HANDLE`. Once verified, insert the exact URL in `SupportScreen.officialSupportURL`. Until then, the Support screen deliberately does not solicit or accept payments. Never collect card details inside the app.

## Testing status

- Xcode build on GitHub Actions is required before a release.
- Provider genre differentiation was verified in a separate GitHub workflow.
- FFmpeg previously decoded the HLS relay's H.264 video and AAC audio; individual playback on iPhone still requires device testing.
- After installing a new build: test Home → Search → Anime → Back, toggling favorites twice, language switching, Action vs Romance, and one video in AVPlayer and VLC.

## ملاحظات بالعربية

التطبيق يدعم العربية الفصحى والإنجليزية. يمكن تغيير اللغة من الإعدادات، وتحفظ المفضلة محلياً، ولا يتطلب إدخال عنوان API. الروابط والمصادر الخارجية قد تتغير دون إشعار. نسخة IPA الناتجة من GitHub غير موقعة وتحتاج إلى توقيع قبل التثبيت.

## OYAKON Liquid Glass redesign (v1.0.0)

This update adds a consistent Obsidian / Pearl / Lilac palette, native iOS 26 Liquid Glass for dock, genre chips, filters and floating buttons, a streaming-style featured rail, and a reproducible custom glass O/Play app icon at 1024×1024. The animated OYAKON start screen shares the same generated 512×512 brand asset.

The existing iPhone signing identifier remains `com.anianime.arabic` intentionally, to preserve previously installed user data and favorite migration. The upstream FastAPI and signed HLS relay are unchanged.

The repo's XcodeGen project, signed display name and generated IPA artifact now use `Oyakon` / `OYAKON-unsigned-IPA`.
