#!/usr/bin/env bash
# Capture the real iOS app. Run after preparing its bundled image assets.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$REPO_DIR"
mkdir -p artifacts

run_with_timeout() {
  local limit="$1"
  shift
  python3 - "$limit" "$@" <<'PY'
import subprocess
import sys

try:
    result = subprocess.run(sys.argv[2:], timeout=int(sys.argv[1]))
    sys.exit(result.returncode)
except subprocess.TimeoutExpired:
    print("Timed out after " + sys.argv[1] + " seconds: " + sys.argv[2], file=sys.stderr)
    sys.exit(124)
PY
}

if [[ ! -d Oyakon.xcodeproj ]]; then
  xcodegen generate --spec project.yml
fi

run_with_timeout 900 xcodebuild \
  -project Oyakon.xcodeproj \
  -scheme Oyakon \
  -configuration Debug \
  -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath build/simulator \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  build 2>&1 | tee artifacts/simulator-build.log

xcrun simctl list devices available -j > artifacts/simulator-devices.json
SIMULATOR_ID="$(python3 - artifacts/simulator-devices.json <<'PY'
import json
import re
import sys

with open(sys.argv[1], encoding="utf-8") as file:
    inventory = json.load(file)
candidates = []
for runtime, devices in inventory.get("devices", {}).items():
    match = re.search(r"SimRuntime\.iOS-(26(?:-\d+)*)$", runtime)
    if not match:
        continue
    version = tuple(int(value) for value in match.group(1).split("-"))
    for device in devices:
        name = device.get("name", "")
        if not name.startswith("iPhone") or not device.get("isAvailable", False):
            continue
        preference = (name == "iPhone 17 Pro", name == "iPhone 16 Pro", "Pro" in name)
        candidates.append((version, preference, name, device["udid"]))
if not candidates:
    sys.exit("No available iOS 26 iPhone simulator is installed.")
print(max(candidates)[-1])
PY
)"
echo "Using iOS 26 iPhone simulator $SIMULATOR_ID"

BOOTED_BY_SCRIPT=false
cleanup() {
  xcrun simctl status_bar "$SIMULATOR_ID" clear >/dev/null 2>&1 || true
  if [[ "$BOOTED_BY_SCRIPT" == true ]]; then
    xcrun simctl shutdown "$SIMULATOR_ID" >/dev/null 2>&1 || true
  fi
}
trap cleanup EXIT

if xcrun simctl boot "$SIMULATOR_ID" > artifacts/simulator-boot.log 2>&1; then
  BOOTED_BY_SCRIPT=true
fi
run_with_timeout 180 xcrun simctl bootstatus "$SIMULATOR_ID" -b \
  2>&1 | tee -a artifacts/simulator-boot.log
xcrun simctl ui "$SIMULATOR_ID" appearance dark
xcrun simctl status_bar "$SIMULATOR_ID" override \
  --time '9:41' --dataNetwork wifi --wifiMode active --wifiBars 3 \
  --batteryState charged --batteryLevel 100

APP_PATH="build/simulator/Build/Products/Debug-iphonesimulator/Oyakon.app"
test -d "$APP_PATH"
run_with_timeout 120 xcrun simctl install "$SIMULATOR_ID" "$APP_PATH"
APP_DATA="$(xcrun simctl get_app_container "$SIMULATOR_ID" com.anianime.arabic data)"
# Stop any prior debug instance so that the splash is always captured on cold launch.
xcrun simctl terminate "$SIMULATOR_ID" com.anianime.arabic >/dev/null 2>&1 || true
run_with_timeout 60 xcrun simctl launch "$SIMULATOR_ID" com.anianime.arabic \
  2>&1 | tee artifacts/simulator-launch.log
sleep 1
run_with_timeout 60 xcrun simctl io "$SIMULATOR_ID" screenshot artifacts/splash.png
sleep 3
run_with_timeout 60 xcrun simctl io "$SIMULATOR_ID" screenshot artifacts/home.png
cp artifacts/home.png artifacts/home-ar.png

capture_screen() {
  local tab="$1"
  local language="$2"
  local filename="$3"
  shift 3
  xcrun simctl terminate "$SIMULATOR_ID" com.anianime.arabic >/dev/null 2>&1 || true
  run_with_timeout 60 xcrun simctl launch "$SIMULATOR_ID" com.anianime.arabic \
    -oyakon-preview-tab "$tab" -oyakon-preview-language "$language" "$@" \
    2>&1 | tee -a artifacts/simulator-launch.log
  sleep 3.5
  run_with_timeout 60 xcrun simctl io "$SIMULATOR_ID" screenshot "artifacts/$filename"
}

# Debug-only routing changes navigation/language, without substituting catalog data.
capture_screen home ar home-ar.png
capture_screen home en home-en.png
capture_screen search en search-en.png
capture_screen categories en categories-en.png
capture_screen categories ar categories-ar.png
capture_screen favorites en favorites-en.png
capture_screen home en support-en.png -oyakon-preview-settings support
capture_screen home en home-light.png -oyakon-preview-appearance light -oyakon-preview-accent sky
capture_screen search en search-dark.png -oyakon-preview-appearance dark -oyakon-preview-accent mint
capture_screen home en settings-light.png -oyakon-preview-settings preferences -oyakon-preview-appearance light -oyakon-preview-accent sky
capture_screen home ar settings-dark-ar.png -oyakon-preview-settings preferences -oyakon-preview-appearance dark -oyakon-preview-accent sakura
capture_player() {
  local screenshot="$1"
  local report="$2"
  shift 2
  local run_id
  run_id="$(python3 -c 'import uuid; print(uuid.uuid4())')"
  # A failed/cold provider setup must never reuse the reference stream's result.
  rm -f "$APP_DATA/Documents/player-qa.json"
  capture_screen home en "$screenshot" -oyakon-preview-player -oyakon-player-smoke \
    -oyakon-skip-intro -oyakon-player-qa-id "$run_id" "$@"
  # Provider requests may need a cold backend start; fixed sleeps used to copy stale results.
  python3 scripts/wait_for_player_report.py "$APP_DATA/Documents/player-qa.json" \
    "artifacts/$report" --run-id "$run_id" --timeout 240
}

capture_player player.png player-qa.json
capture_screen home en player-options.png -oyakon-preview-player -oyakon-preview-player-options -oyakon-skip-intro

# Unlike the Apple sample stream above, this exercises real /search -> /episodes ->
# /streams -> signed HLS relay -> AVPlayer on the iPhone simulator.
capture_player player-provider.png player-provider-qa.json -oyakon-live-player
for frame in 1 2 3 4 5; do
  run_with_timeout 60 xcrun simctl io "$SIMULATOR_ID" screenshot "artifacts/player-provider-frame-$frame.png"
  sleep 1
done
cp artifacts/player-provider-frame-5.png artifacts/player-provider-after-playback.png
python3 - <<'PY'
import glob
import json
from PIL import Image, ImageStat
r=json.load(open("artifacts/player-provider-qa.json"))
print("Real anime provider playback:",r)
assert r.get("passed"), "Provider video did not actually advance >2 seconds inside AVPlayer"
# A timeline can advance while AVPlayer renders black frames. Screen-pixel QA
# catches that blind spot on the real iPhone simulator without assuming codec success.
visible_frames = 0
for path in sorted(glob.glob("artifacts/player-provider-frame-*.png")):
    img=Image.open(path).convert("RGB")
    w,h=img.size
    center=img.crop((int(w*.19),int(h*.42),int(w*.81),int(h*.57)))
    stats=ImageStat.Stat(center)
    brightness=sum(stats.mean)/3
    contrast=sum(stats.stddev)/3
    print(f"{path}: brightness={brightness:.1f} contrast={contrast:.1f}")
    visible_frames += brightness > 13 and contrast > 11
assert visible_frames > 0, "Player is advancing time but every captured video frame is mostly black!"
PY

echo 'Saved OYAKON screens and verified reference + real-provider player playback.'
