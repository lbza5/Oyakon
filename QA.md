# OYAKON 1.1 — Sakura Glass

The UI was rebuilt around three icon-only tabs: Home, Search and Favorites. Home features a swipeable editorial hero, poster shelf and collection shortcut. Search debounces queries, and saved titles retain their original source. Favorites can be added or removed directly from cards.

The new original app icon uses a pearl glass O, midnight blue and sakura inspired by the user's reference. The launch animation adds drifting petals, orbital glints, a light sweep and staggered lettering; Reduce Motion gets a static scene. Detail and Settings screens were rebuilt with solid reading surfaces and native Liquid Glass controls.

Ko-fi is connected to the user-supplied https://ko-fi.com/oyakon through the Info.plist configuration in project.yml. About credits Joseph Fiki.

Bundle ID remains com.anianime.arabic. Existing favorites v1/v2/v3 and source/language preferences are preserved. All legacy versions deduplicate provider-qualified favorites.

CI builds the unsigned device IPA and runs favorites migration/persistence checks. A separate simulator job captures the real app in Arabic and English plus Search, Favorites and Ko-fi support. Debug routing arguments exist only in Debug builds and never substitute catalog or playback data.

Physical iPhone playback, live provider availability, accessibility with VoiceOver and every Dynamic Type size remain manual QA. The HLS API/proxy and player URL path were retained.
