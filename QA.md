# OYAKON 1.6.0 — build 18 validation

## Changed behavior

- A late quality/server request cannot replace a newly selected episode or load after the player closes.
- New episode requests keep the current video available until a replacement playlist validates. Failed requests do not forcibly resume a paused video.
- Empty relay URLs do not bypass the check for header-dependent source URLs.
- Every simulator playback run has a unique ID. Reference-stream results cannot be reused as proof of live-provider playback.
- The live-provider screenshot check samples five frames to allow for a momentarily dark scene.

## Verified locally

- Five Python regression tests passed: stale success, delayed fresh results, provider failures, invalid playback clocks, and missing/partial reports.
- Simulator capture shell syntax and YAML configuration parsing passed.

## Required before distributing build 18

- Codemagic workflow `oyakon-ios-unsigned`: Swift model/localization checks, native Release compilation, bundle/version checks and unsigned IPA packaging.
- Codemagic workflow `oyakon-video-simulator-qa` (manual): reference HLS, fresh live-provider report and visible video screenshots.
- Physical iPhone: rapidly switch quality A → B, select the next episode during quality validation, close the player during validation, retry an expired stream, and switch renderers.
- While paused, choose a broken quality or episode; the old video must remain paused. A successful explicit episode change starts the chosen episode.
- Home/Search/Back navigation, favorites migration, language/appearance/accent persistence, Dynamic Type and VoiceOver.

Native compilation, live simulator checks and physical-device playback are **not yet verified for build 18**. Passing the local report tests is not an Xcode build or proof that the external provider currently plays.

Bundle ID remains `com.anianime.arabic`; local favorites and preferences are preserved. Ko-fi remains `https://ko-fi.com/oyakon`. Credits remain Joseph Fiki.
