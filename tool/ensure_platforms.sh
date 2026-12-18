#!/usr/bin/env bash
# Creates the Android and iOS project folders with `flutter create` if they
# are missing, then applies this app's settings (camera permission, names).
# Safe to run more than once. Used by CI; also handy after a fresh clone.
set -euo pipefail
cd "$(dirname "$0")/.."

if [ ! -f android/app/src/main/AndroidManifest.xml ] || [ ! -f ios/Runner/Info.plist ]; then
  flutter create --no-pub --org io.github.orghon --project-name crosswalk_eyes \
    --platforms=android,ios .
fi

python3 tool/configure_platforms.py
