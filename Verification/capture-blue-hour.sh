#!/usr/bin/env bash
# Capture only frames that actually contain the corresponding native planner content.
set -euo pipefail
simulator="$1"
bundle_id="$2"
output="$3"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$output"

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

capture() {
  local name="$1" title="$2" detail="$3"
  shift 3
  xcrun simctl launch --terminate-running-process "$simulator" "$bundle_id" \
    --demo -AppleLanguages '(en)' -AppleLocale en_US "$@"
  local stop=$((SECONDS + 90))
  while (( SECONDS < stop )); do
    sleep 2
    xcrun simctl io "$simulator" screenshot "$work/frame.png"
    if "$work/read-screen" "$work/frame.png" "$title" "$detail"; then
      cp "$work/frame.png" "$output/$name.png"
      return 0
    fi
  done
  echo "Weekplan never rendered $title and $detail together on $name" >&2
  return 1
}

capture 14-blue-hour-light "the new logo" "Piano lesson" --preview-blue-hour --preview-blue-light
capture 15-blue-hour-busy "the homepage" "Call the printer" --preview-blue-hour
capture 16-blue-hour-routine "Drink a glass of water" "Make the bed" --preview-blue-hour --preview-blue-checklist
capture 17-premium-today "Review design brief" "Morning reset" --preview-premium-day
capture 18-premium-routine "Drink a glass of water" "Make the bed" --preview-premium-day --preview-premium-checklist
xcrun simctl terminate "$simulator" "$bundle_id"
