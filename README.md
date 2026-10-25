# OYAKON for iPhone — 1.6.0 beta

A native SwiftUI anime discovery and playback app. Built with iOS 26 Liquid Glass and a clear, consistent Obsidian / Pearl / Lilac design system.

## Features

- Fully localized in **Modern Standard Arabic and English**; switch language in Settings.
- Four main destinations: Home, Search, Categories, Favorites.
- Animated branded startup experience and reproducible **1024 × 1024** app icon.
- Categories use real provider genre requests and update when you choose a new category.
- Native iOS detail navigation with a single system back button.
- Favorites saved locally and indexed by **provider + anime ID**. Previous data (v1/v2) is migrated.
- Episode lists, verified hosted HLS playback, quality selection and an in-app compatibility video renderer.
- Hamburger menu: Home, Search, Categories, Favorites, Settings, About, Support.
- About shows the actual **version** and **build** from the signed app's bundle.

## Architecture

- `AniArabic/Core.swift`: models, network client, catalog logic, favorites persistence.
- `AniArabic/DesignAndLocalization.swift`: styles, language data, category definitions.
- `AniArabic/ContentView.swift`: home, search, categories, favorites, navigation and shared image cards.
- `AniArabic/AnimeDetailPage.swift`: isolated detail/episode state, media playback.
- `AniArabic/SettingsAndInfo.swift`: settings, about and support.
- `AniArabic/LaunchExperience.swift`: animated splash.
- `scripts/prepare_brand.py`: prepares the original app artwork and transparent Ouroboros splash asset.
- `backend/`: existing FastAPI service and HLS proxy.

## Backend

The iPhone app uses `https://ani-arabic-api.onrender.com` directly, without showing API configuration to users. This service must remain deployed and reachable. Sources can change or become unavailable, and media rights and platform terms remain the responsibility of the operator.

`/browse?provider=hianime&genre=action` loads the Action category, while e.g. `genre=romance` loads a different genre. Some anime legitimately appear in several genres.

## Build

Use Codemagic with branch `fix/oyakon-v1-6-playback-providers-oroboros` and workflow **OYAKON 1.6 — Unsigned IPA**. A repository webhook is required for automatic builds on source pushes; the YAML trigger alone does not create that webhook. The workflow runs regression checks, builds the native app and packages an **unsigned** IPA. Build 18 is named `OYAKON-v1.6.0-build18-unsigned.ipa`, so it is distinguishable from earlier 1.6 builds. Sign the IPA before installation using the user's own development signing.

The separate **OYAKON 1.6 — Native Video Frame QA (manual)** workflow builds the real iPhone simulator app and exercises both Apple's reference HLS and a live anime provider. It is manual to avoid consuming minutes on every source push.

Do not change `PRODUCT_BUNDLE_IDENTIFIER` unless you intentionally want to install a distinct app. Keeping the current ID permits upgrade and local favorites migration.

## Donations — suggested setup

Use a creator account on **Ko-fi**, create an official public profile and obtain a URL like `https://ko-fi.com/YOUR_PUBLIC_HANDLE`. Once verified, insert the exact URL in `SupportScreen.officialSupportURL`. Until then, the Support screen deliberately does not solicit or accept payments. Never collect card details inside the app.

## Testing status

- A successful Codemagic/Xcode device build is required before distributing a new IPA.
- Provider genre differentiation was verified in a separate GitHub workflow.
- FFmpeg previously decoded the HLS relay's H.264 video and AAC audio; individual playback on iPhone still requires device testing.
- After installing a new build: test Home → Search → Anime → Back, toggling favorites twice, language switching, Action vs Romance, playback in both in-app renderers, and rapidly changing qualities and episodes.

## ملاحظات بالعربية

التطبيق يدعم العربية الفصحى والإنجليزية. يمكن تغيير اللغة من الإعدادات، وتحفظ المفضلة محلياً، ولا يتطلب إدخال عنوان API. الروابط والمصادر الخارجية قد تتغير دون إشعار. نسخة IPA الناتجة من Codemagic غير موقعة وتحتاج إلى توقيع قبل التثبيت.

## OYAKON Liquid Glass redesign (v1.0.0)

This update adds a consistent Obsidian / Pearl / Lilac palette, native iOS 26 Liquid Glass for dock, genre chips, filters and floating buttons, a streaming-style featured rail, and a reproducible custom glass O/Play app icon at 1024×1024. The animated OYAKON start screen shares the same generated 512×512 brand asset.

The existing iPhone signing identifier remains `com.anianime.arabic` intentionally, to preserve previously installed user data and favorite migration. The upstream FastAPI and signed HLS relay are unchanged.

The repo's XcodeGen project, signed display name and generated IPA artifact now use `Oyakon` / `OYAKON-unsigned-IPA`.

## OYAKON 1.6 — source and playback reliability overhaul

- Native Apple tab navigation stays icon-only. Body uses iOS system typography; OYAKON uses a restrained serif wordmark.
- Splash has no character artwork or square spinning icon. It uses the user's transparent dragon Ouroboros silhouette rotating over a simple burgundy vignette, with Reduce Motion support.
- Before opening AVPlayer, `StreamProbe` verifies that the signed HTTPS URL yields real HLS playlist bytes (`#EXTM3U`), not a 200-OK HTML challenge. Up to three candidate qualities are checked concurrently.
- The player has native `AVPlayerViewController` plus a **persistent Compatibility renderer** using `AVPlayerLayer` and accessible playback controls. The user can switch with one tap when video stays black; this remains within the app, with no VLC.
- When changing episodes/qualities, keep the old video available until the replacement URL validates; use a generation token to avoid race conditions.
- A separate source picker checks actual search -> episodes -> streams -> playlist before marking providers Available. Dead/unverified sources are not selectable; last-known statuses are refreshed on demand.
- The simulator smoke test now checks real visible video pixels after playback, not only advancement of the AVPlayer clock.

### Troubleshooting and limitations

The anime host may change links, serve HTML instead of media, reject the iPhone connection or return unplayable formats. Stream checking prevents *some* black screens and the alternate renderer helps with UIKit display issues, but neither is a DRM bypass nor a guarantee all external sources will play.

Use the Codemagic workflows above for current builds. The app remains unsigned and uses the existing bundle ID for data migration. Never present a CI run that fails before acquiring a runner as a successful app build.

### Build 18: switching and fresh playback evidence

Quality changes, episode changes and automatic fallback now share a request generation. Superseded preflights cannot replace the current episode or update a dismissed player. The current video keeps playing while a replacement episode is checked; failed replacements retain the prior video's play/pause state.

Simulator playback reports carry a unique launch ID. The QA workflow waits for the matching report, rejects stale/reference-only successes and invalid playback clocks, then checks five live-provider screenshots for visible video. These are smoke checks; they do not guarantee every provider, episode, network or physical device will work. See `QA.md` for validation status and device checks.
