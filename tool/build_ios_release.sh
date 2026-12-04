#!/usr/bin/env bash
# Builds the App Store archive, and refuses a build that App Review would
# reject: sample data, a local server, or unfinished phone sign-in.
#
#   tool/build_ios_release.sh https://your-server/api/v1
set -euo pipefail

cd "$(dirname "$0")/.."

api="${1:-}"
stop() { echo "Not built: $1" >&2; exit 1; }

[[ "$api" == https://*/api/v1 ]] || stop "pass the live server as https://…/api/v1"
[[ "$api" != *localhost* && "$api" != *127.0.0.1* ]] || stop "that is a local server"

plist=ios/Runner/GoogleService-Info.plist
[[ -f "$plist" ]] || stop "$plist is missing (register com.mgo.merchant in Firebase)"
grep -q "GoogleService-Info.plist" ios/Runner.xcodeproj/project.pbxproj ||
  stop "add GoogleService-Info.plist to the Runner target in Xcode"
reversed="$(/usr/libexec/PlistBuddy -c 'Print :REVERSED_CLIENT_ID' "$plist" 2>/dev/null || true)"
app_id="$(/usr/libexec/PlistBuddy -c 'Print :GOOGLE_APP_ID' "$plist")"
scheme="${reversed:-app-${app_id//:/-}}"
grep -q "<string>$scheme</string>" ios/Runner/Info.plist ||
  stop "add the URL scheme $scheme to ios/Runner/Info.plist, or phone sign-in closes the app"
grep -rqs "aps-environment" ios/Runner ||
  stop "add the Push Notifications capability in Xcode"

flutter build ipa --release \
  --dart-define=APP_MODE=live \
  --dart-define=API_BASE_URL="$api"
