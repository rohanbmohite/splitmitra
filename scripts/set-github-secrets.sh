#!/usr/bin/env bash
# Uploads every secret the CI and release workflows need to GitHub.
# Values are piped straight into `gh`: nothing is printed or written to disk.
#
# Requires: GitHub CLI (`gh auth login` done) and these local files:
#   android/key.properties, android/app/google-services.json, lib/firebase_options.dart
#
# Usage (from Git Bash, in the repo root):
#   bash scripts/set-github-secrets.sh                       # app + signing secrets
#   bash scripts/set-github-secrets.sh path/to/play-key.json # ...plus the Play service account
set -euo pipefail
cd "$(dirname "$0")/.."

command -v gh >/dev/null || { echo "GitHub CLI not found: install it from https://cli.github.com"; exit 1; }
gh auth status >/dev/null 2>&1 || { echo "Run 'gh auth login' first."; exit 1; }

for f in android/key.properties android/app/google-services.json lib/firebase_options.dart; do
  [ -f "$f" ] || { echo "Missing $f"; exit 1; }
done

prop() { sed -n "s/^$1=//p" android/key.properties | tr -d '\r'; }

keystore=$(prop storeFile)
# A relative storeFile is resolved from android/app, as Gradle does.
case "$keystore" in /*|[A-Za-z]:*) ;; *) keystore="android/app/$keystore" ;; esac
[ -f "$keystore" ] || { echo "Keystore not found at: $keystore"; exit 1; }

if command -v keytool >/dev/null; then
  keytool -list -keystore "$keystore" -storepass "$(prop storePassword)" -alias "$(prop keyAlias)" >/dev/null \
    || { echo "Keystore password or alias in key.properties is wrong; nothing uploaded."; exit 1; }
  echo "Keystore password and alias verified."
fi

set_secret() { gh secret set "$1" >/dev/null && echo "  set $1"; }

echo "Uploading secrets to $(gh repo view --json nameWithOwner -q .nameWithOwner):"
base64 -w0 android/app/google-services.json | set_secret GOOGLE_SERVICES_JSON
base64 -w0 lib/firebase_options.dart        | set_secret FIREBASE_OPTIONS_DART
base64 -w0 "$keystore"                       | set_secret ANDROID_KEYSTORE_BASE64
printf '%s' "$(prop storePassword)"          | set_secret ANDROID_KEYSTORE_PASSWORD
printf '%s' "$(prop keyAlias)"               | set_secret ANDROID_KEY_ALIAS
printf '%s' "$(prop keyPassword)"            | set_secret ANDROID_KEY_PASSWORD

if [ $# -ge 1 ]; then
  [ -f "$1" ] || { echo "Play service account file not found: $1"; exit 1; }
  set_secret PLAY_SERVICE_ACCOUNT_JSON < "$1"
fi

echo "Done. Current secrets:"
gh secret list
