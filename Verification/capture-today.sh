#!/usr/bin/env bash
# Capture the Today screen in the states drawn in the approved mock.
# Each launch uses the fixed sample week (--preview-today) and a fixed clock, and a frame is kept only
# once on-screen text shows the expected content twice in a row, so no capture depends on a fixed sleep.
set -euo pipefail
simulator="$1"
bundle_id="$2"
output="$3"
work="$(mktemp -d)"
mkdir -p "$output"

cleanup() {
  xcrun simctl ui "$simulator" content_size large >/dev/null 2>&1 || true
  rm -rf "$work"
}
trap cleanup EXIT

cat > "$work/read-screen.swift" <<'SWIFT'
import Foundation
import Vision

let image = URL(fileURLWithPath: CommandLine.arguments[1])
let request = VNRecognizeTextRequest()
request.recognitionLevel = .accurate
request.recognitionLanguages = ["en-US"]
try VNImageRequestHandler(url: image, options: [:]).perform([request])
let text = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string.lowercased() }.joined(separator: " ")
exit(CommandLine.arguments.dropFirst(2).allSatisfy { text.contains($0.lowercased()) } ? 0 : 1)
SWIFT
xcrun --sdk macosx swiftc "$work/read-screen.swift" -o "$work/read-screen"

# capture NAME CLOCK "TEXT ONE" "TEXT TWO" [launch arguments...]
capture() {
  local name="$1" clock="$2" first="$3" second="$4"
  shift 4
  # The app takes a 24-hour clock; the status bar shows it the way an en_US iPhone does.
  local hour=$((10#${clock%%:*} % 12))
  (( hour == 0 )) && hour=12
  xcrun simctl status_bar "$simulator" override --time "$hour:${clock##*:}" --dataNetwork wifi --wifiMode active --wifiBars 3 \
    --cellularMode active --cellularBars 4 --batteryState discharging --batteryLevel 92 || true
  xcrun simctl launch --terminate-running-process "$simulator" "$bundle_id" \
    --demo --preview-today --preview-clock "$clock" -AppleLanguages '(en)' -AppleLocale en_US "$@"
  local stop=$((SECONDS + 90)) matched=0
  while (( SECONDS < stop )); do
    sleep 1
    xcrun simctl io "$simulator" screenshot "$work/frame.png" >/dev/null 2>&1 || continue
    if "$work/read-screen" "$work/frame.png" "$first" "$second"; then
      matched=$((matched + 1))
      # Two matching frames a second apart: launch and scroll animations have settled.
      if (( matched >= 2 )); then
        cp "$work/frame.png" "$output/$name.png"
        echo "Captured $name"
        return 0
      fi
    else
      matched=0
    fi
  done
  echo "::warning::Today never showed \"$first\" and \"$second\" for $name" >&2
  cp "$work/frame.png" "$output/$name-unmatched.png" 2>/dev/null || true
  return 1
}

if [[ "${4:-}" == sizes ]]; then
  failures=0
  capture 20-today-morning 08:42 "Good morning" "Make the bed" || failures=$((failures + 1))
  xcrun simctl ui "$simulator" content_size accessibility-large
  capture 29-today-large-text 08:42 "Monday" "Morning" || failures=$((failures + 1))
  exit "$failures"
fi

# The launch screen: one frame taken as soon as the app starts. On a fast runner it may already show Today.
xcrun simctl terminate "$simulator" "$bundle_id" >/dev/null 2>&1 || true
xcrun simctl launch "$simulator" "$bundle_id" --demo --preview-today --preview-clock 08:42 >/dev/null || true
xcrun simctl io "$simulator" screenshot "$output/19-launch.png" >/dev/null 2>&1 || true

failures=0
capture 20-today-morning 08:42 "Good morning" "Make the bed" || failures=$((failures + 1))
capture 21-today-scrolled 08:42 "Afternoon" "garage" --preview-scroll Afternoon || failures=$((failures + 1))
capture 30-today-mid-scroll 08:42 "Morning" "Review the homepage" --preview-scroll Morning@0.17 || failures=$((failures + 1))
capture 22-today-afternoon 13:42 "School pickup" "7 tasks" --preview-afternoon || failures=$((failures + 1))
capture 23-today-another-day 08:42 "December 9" "Send the invoice" --preview-day 2026-12-09 || failures=$((failures + 1))
capture 24-today-empty-day 08:42 "five days" "Slate" --preview-day 2026-12-12 --preview-pebble asleep || failures=$((failures + 1))
capture 25-today-all-done 21:10 "Everything is done" "Done today" --preview-all-done --preview-pebble happy || failures=$((failures + 1))
capture 26-today-from-earlier 08:42 "earlier" "Reschedule" --preview-overdue || failures=$((failures + 1))
capture 27-today-filtered 08:42 "Work" "printer" --preview-filter Work || failures=$((failures + 1))
capture 28-today-solid-glass 08:42 "Monday" "Morning reset" --preview-solid-glass --preview-pebble proud || failures=$((failures + 1))

# Accessibility text size AX2, as in the mock's large-text frame.
xcrun simctl ui "$simulator" content_size accessibility-large
capture 29-today-large-text 08:42 "Monday" "Morning" || failures=$((failures + 1))
xcrun simctl ui "$simulator" content_size large

xcrun simctl terminate "$simulator" "$bundle_id" || true
xcrun simctl status_bar "$simulator" override --time '9:41' || true
echo "Today captures that never matched: $failures"
exit "$failures"
