#!/usr/bin/env bash
# Capture only frames that actually contain the corresponding native planner content.
set -euo pipefail
simulator="$1"
bundle_id="$2"
output="$3"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$output"

# The three launch scripts share one Vision executable on each CI runner.
reader="${RUNNER_TEMP:-$work}/weekplan-read-screen"
if [[ ! -x "$reader" ]]; then
  xcrun --sdk macosx swiftc "$(dirname "$0")/ReadScreen.swift" -o "$reader"
fi

capture() {
  local name="$1" title="$2" detail="$3"
  shift 3
  xcrun simctl launch --terminate-running-process "$simulator" "$bundle_id" \
    --demo -AppleLanguages '(en)' -AppleLocale en_US "$@"
  local stop=$((SECONDS + 90)) frame="$work/$name.png"
  while (( SECONDS < stop )); do
    sleep 2
    xcrun simctl io "$simulator" screenshot "$frame"
    if "$reader" "$frame" "$title" "$detail"; then
      cp "$frame" "$output/$name.png"
      return 0
    fi
  done
  echo "Weekplan never rendered $title and $detail together on $name" >&2
  if [[ -s "$frame" ]]; then cp "$frame" "$output/$name-unmatched.png"; fi
  failures=$((failures + 1))
}

failures=0
capture 14-blue-hour-light "the new logo" "Piano lesson" --preview-blue-hour --preview-blue-light
capture 15-blue-hour-busy "the homepage" "Call the printer" --preview-blue-hour
capture 16-blue-hour-routine "Drink a glass of water" "Make the bed" --preview-blue-hour --preview-blue-checklist
capture 17-premium-today "Review design brief" "Morning reset" --preview-premium-day
capture 18-premium-routine "Drink a glass of water" "Make the bed" --preview-premium-day --preview-premium-checklist
xcrun simctl terminate "$simulator" "$bundle_id"
exit "$failures"
