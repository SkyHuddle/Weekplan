#!/usr/bin/env bash
# Selects Xcode by exact path (XCODE_APP) and fails loudly if the image no longer has it.
# Writes DEVELOPER_DIR and XCODE_BUILD to GITHUB_ENV; XCODE_BUILD is part of the DerivedData cache key.
set -euo pipefail

app="${XCODE_APP:?Set XCODE_APP to the exact Xcode path, for example /Applications/Xcode_26.6.app}"
if [[ ! -d "$app" ]]; then
  echo "::error::$app is not on this runner image. Installed:" >&2
  ls -1d /Applications/Xcode*.app >&2 || true
  echo "Pick one from the list above (or from the runner-images README) and update XCODE_APP in ci-fast.yml and docs/ci.md." >&2
  exit 1
fi

developer_dir="$app/Contents/Developer"
export DEVELOPER_DIR="$developer_dir"
build="$(xcodebuild -version | awk '/Build version/ { print $3 }')"
version="$(xcodebuild -version | awk '/^Xcode/ { print $2 }')"
swift_version="$(xcrun swift --version 2>/dev/null | head -n 1)"
sdk="$(xcrun --sdk iphonesimulator --show-sdk-version)"

echo "Xcode $version ($build) at $app"
echo "iOS Simulator SDK $sdk"
echo "$swift_version"

{
  echo "DEVELOPER_DIR=$developer_dir"
  echo "XCODE_BUILD=$build"
} >> "$GITHUB_ENV"
{
  echo "Xcode: $version ($build), iOS Simulator SDK $sdk"
  echo "Swift: $swift_version"
} >> "$RUNNER_TEMP/ci-fast-facts"
