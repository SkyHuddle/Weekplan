#!/usr/bin/env bash
# Capture the other preview screens (01 to 13) once their content is on screen.
# A cold launch can take 8 to 10 seconds on a CI runner, so a frame is kept only when on-screen text shows the
# expected content, as capture-today.sh does, never after a fixed sleep.
set -euo pipefail
simulator="$1"
bundle_id="$2"
output="$3"
work="$(mktemp -d)"
recorder=""
mkdir -p "$output"

cleanup() {
  if [[ -n "$recorder" ]]; then kill -INT "$recorder" 2>/dev/null || true; fi
  rm -rf "$work"
}
trap cleanup EXIT

# The three launch scripts share one Vision executable on each CI runner.
reader="${RUNNER_TEMP:-$work}/weekplan-read-screen"
if [[ ! -x "$reader" ]]; then
  xcrun --sdk macosx swiftc "$(dirname "$0")/ReadScreen.swift" -o "$reader"
fi

# launch [launch arguments...]
launch() {
  xcrun simctl launch --terminate-running-process "$simulator" "$bundle_id" \
    --demo -AppleLanguages '(en)' -AppleLocale en_US "$@"
}

# wait_for NAME FRAMES "TEXT ONE" "TEXT TWO" [...]
# Keeps the screen once FRAMES frames in a row show the expected texts: 2 frames a second apart for a settled screen,
# 1 frame, taken as fast as possible, for a passing state such as Listening.
wait_for() {
  local name="$1" frames="$2"
  shift 2
  local pause=1 stop=$((SECONDS + 90)) matched=0
  (( frames > 1 )) || pause=0
  while (( SECONDS < stop )); do
    if xcrun simctl io "$simulator" screenshot "$work/frame.png" >/dev/null 2>&1 &&
      "$reader" "$work/frame.png" "$@"; then
      matched=$((matched + 1))
      if (( matched >= frames )); then
        cp "$work/frame.png" "$output/$name.png"
        echo "Captured $name"
        return 0
      fi
    else
      matched=0
    fi
    sleep "$pause"
  done
  echo "::warning::$name did not show all expected text: $*" >&2
  cp "$work/frame.png" "$output/$name-unmatched.png" 2>/dev/null || true
  return 1
}

failures=0
xcrun simctl terminate "$simulator" "$bundle_id" >/dev/null 2>&1 || true

# The size checks use the same two-item fixture and status bar as the main preview.
if [[ "${4:-}" == sizes ]]; then
  xcrun simctl ui "$simulator" appearance light
  xcrun simctl status_bar "$simulator" override --time '9:41' --dataNetwork wifi \
    --wifiMode active --wifiBars 3 --cellularMode active --cellularBars 4 \
    --batteryState discharging --batteryLevel 100 || true
  launch --preview-review-clean
  wait_for 05-review 2 "Review 2 items" "Dentist" "recipe" || failures=$((failures + 1))
  launch --preview-review-clean --preview-ax2
  wait_for 05-review-ax2 2 "Review" "Dentist" || failures=$((failures + 1))
  exit "$failures"
fi

# The cold launch, recorded until Today is on screen.
xcrun simctl io "$simulator" recordVideo --codec=h264 --force "$output/13-cold-launch.mov" &
recorder=$!
sleep 1
launch
wait_for 01-plan 2 "Pick up groceries" "Take kids to the park" || failures=$((failures + 1))
kill -INT "$recorder" 2>/dev/null || true
wait "$recorder" || true
recorder=""

launch --preview-ideas
wait_for 02-ideas 2 "Weekend at the lake" "Family recipe app" || failures=$((failures + 1))

# The labelled demo lasts only 2.2 seconds. Sample while Vision runs so an
# expensive recognition pass cannot consume the whole presentation.
launch --preview-review
(
  n=0
  stop=$((SECONDS + 45))
  while (( SECONDS < stop )) && [[ ! -e "$work/stop" ]]; do
    n=$((n + 1))
    xcrun simctl io "$simulator" screenshot "$work/sample-$n.png" >/dev/null 2>&1 || true
    sleep 0.35
  done
) &
sampler=$!
wait_for 04-review-duplicates 2 "Review 2 items" "Dentist" "another" || failures=$((failures + 1))
touch "$work/stop"
wait "$sampler"
for sample in "$work"/sample-*.png; do
  if [[ -f "$sample" ]] && "$reader" "$sample" "Sample capture" "Dentist"; then
    cp "$sample" "$output/03-listening.png"
    break
  fi
done
if [[ ! -s "$output/03-listening.png" ]]; then
  echo "::warning::Sample capture was not identified. Inspect 06-pebble.mov."
  failures=$((failures + 1))
fi

xcrun simctl io "$simulator" recordVideo --codec=h264 --force "$output/06-pebble.mov" &
recorder=$!
sleep 1
launch --preview-review-clean
wait_for 05-review 2 "Review 2 items" "Dentist" "recipe" || failures=$((failures + 1))
sleep 2
kill -INT "$recorder" 2>/dev/null || true
wait "$recorder" || true
recorder=""

launch --preview-tag-receipt
wait_for 07-tag-receipt 2 "Review 4 items" "Huddle" "signup" || failures=$((failures + 1))

launch --preview-tag-filter
wait_for 08-tag-filter 2 "Huddle" "signup" || failures=$((failures + 1))

launch --preview-history
wait_for 09-history 2 "History" "Pick up groceries" || failures=$((failures + 1))

launch --preview-routines
wait_for 10-routines-dense 2 "16 routines" "8 routines" || failures=$((failures + 1))

launch --preview-routine-review
wait_for 11-routine-review 2 "Review 4 items" "signup" "reading" || failures=$((failures + 1))

launch --preview-routine-history
wait_for 12-routine-history 2 "History" "Routine" || failures=$((failures + 1))

xcrun simctl terminate "$simulator" "$bundle_id" || true
echo "Screens that never matched: $failures"
exit "$failures"
