# Ani Arabic iOS prototype

SwiftUI iOS 26+ native Liquid Glass interface (Arabic RTL). Search, episodes, stream quality selection, and AVPlayer playback through the original Python provider engine exposed as an HTTP API.

## Important limitations
- This is source code, not a built or tested IPA.
- Requires a reachable Python backend; it does not run the Python scraping providers on the iPhone.
- Stream URLs may require headers, cookies, or unsupported codecs and may fail in AVPlayer. VLC integration and downloads/favorites/history are not implemented yet.
- iOS signing is required to install an unsigned IPA; a free Apple ID does not automatically provide reusable p12/mobileprovision files.
- Only stream content you have permission to access. Never expose this unauthenticated API publicly.

## Run backend (on PC or server)
Copy `backend/server.py` into the root of the original ani-cli-arabic repo as `ios_server.py`, then:

```sh
python -m pip install -r requirements.txt fastapi uvicorn
python -m uvicorn ios_server:app --host 0.0.0.0 --port 8765
```

Connect iPhone to the same Wi-Fi and enter `http://YOUR_PC_LOCAL_IP:8765` in app Settings. For remote hosting use HTTPS and add authentication.

## Build IPA with GitHub Actions
Push these files to a GitHub repo and run Actions > Build unsigned iOS IPA > Run workflow. Download the `AniArabic-unsigned-IPA` artifact. The resulting IPA is unsigned and cannot be installed until appropriately signed. The workflow requires an available compatible Xcode version on GitHub macOS runners; update runner/Xcode if necessary.

## Build signed iOS app
Use Xcode on a Mac, generate project using `xcodegen generate`, open AniArabic.xcodeproj, set your Apple development team and unique bundle ID, build to device or archive and export according to your account entitlements. An ordinary Apple ID has development provisioning limitations; exporting a distributable IPA may require paid developer membership.
