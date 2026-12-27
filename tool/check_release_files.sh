#!/usr/bin/env bash
# Run before CI injects platform credentials. Check the index, not local files.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
tracked=$(git ls-files -- 'android/app/google-services.json' 'ios/Runner/GoogleService-Info.plist' \
  'ios/Flutter/GoogleSignIn.xcconfig' 'key.properties' '*/key.properties' '*.jks' '*.keystore' '*.p12' '*.p8')
if [[ -n "$tracked" ]]; then
  printf '%s\n' 'Remove these local configuration or signing files from the Git index:' "$tracked" >&2
  exit 1
fi
for path in android/app/google-services.json ios/Runner/GoogleService-Info.plist android/key.properties android/app/release.jks android/release.keystore; do
  if ! git check-ignore --no-index -q -- "$path"; then
    printf 'Missing .gitignore rule for %s\n' "$path" >&2
    exit 1
  fi
done
