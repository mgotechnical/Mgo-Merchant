#!/usr/bin/env bash
# Builds the Google Play bundle, and refuses one that must not reach merchants:
# sample data, a local server, test sign-in or the debug signing key.
#
#   tool/build_android_release.sh https://your-server/api/v1
set -euo pipefail

cd "$(dirname "$0")/.."

api="${1:-}"
stop() { echo "Not built: $1" >&2; exit 1; }

[[ "$api" == https://*/api/v1 ]] || stop "pass the live server as https://…/api/v1"
host="${api#https://}"
host="${host%%/*}"
host="$(printf '%s' "${host##*@}" | tr '[:upper:]' '[:lower:]')"
host="${host%%:*}"
case "$host" in
  localhost | *.localhost | *.local | *.test | 127.* | 0.0.0.0 | 10.* | 192.168.* | \
    172.1[6-9].* | 172.2[0-9].* | 172.3[01].* | \[*) stop "that is a local server" ;;
  *.*) ;;
  *) stop "that is a local server" ;;
esac

firebase=android/app/google-services.json
[[ -f "$firebase" ]] || stop "$firebase is missing (register com.mgo.merchant in Firebase)"
grep -Eq '"package_name": *"com\.mgo\.merchant"' "$firebase" ||
  stop "$firebase has no com.mgo.merchant app"
! grep -Eq '"project_id": *"demo-' "$firebase" || stop "$firebase is for a test project"

keys=android/key.properties
[[ -f "$keys" ]] ||
  stop "$keys is missing, so the build would carry the debug key (README, Android release)"
# Values are read to check them, and never printed.
property() {
  sed -n "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*//p" "$keys" | tr -d '\r' | tail -n 1
}
for name in storeFile storePassword keyAlias keyPassword; do
  [[ -n "$(property "$name")" ]] || stop "$keys has no $name"
done
store="$(property storeFile)"
# As Gradle reads it: a relative path starts in the android folder.
[[ "$store" == /* ]] || store="android/$store"
[[ -f "$store" ]] || stop "the signing key file $store does not exist"
[[ "${store##*/}" != debug.keystore && "$(property keyAlias)" != androiddebugkey ]] ||
  stop "that is the debug key"

flutter build appbundle --release \
  --dart-define=APP_MODE=live \
  --dart-define=API_BASE_URL="$api"
