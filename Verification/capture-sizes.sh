#!/usr/bin/env bash
# Capture the same fixed-clock fixture at both size extremes without altering
# the main preview simulator or its Dynamic Type settings.
set -euo pipefail
app="$1"
output="$2"
active=""
cleanup() {
  if [[ -n "$active" ]]; then
    xcrun simctl shutdown "$active" || true
    xcrun simctl delete "$active" || true
    active=""
  fi
}
trap cleanup EXIT
runtime=$(xcrun simctl list devices available -j | python3 -c '
import json, os, sys
devices = json.load(sys.stdin)["devices"]
print(next(runtime for runtime, phones in devices.items()
           if any(d["udid"] == os.environ["WEEKPLAN_SIMULATOR"] for d in phones)))')
for size in compact large; do
  if [[ "$size" == compact ]]; then
    models=(iPhone-SE-3rd-generation iPhone-16e)
  else
    models=(iPhone-17-Pro-Max iPhone-16-Pro-Max)
  fi
  for model in "${models[@]}"; do
    if id=$(xcrun simctl create "M01-$size" "com.apple.CoreSimulator.SimDeviceType.$model" "$runtime"); then
      active="$id"
      break
    fi
  done
  if [[ -z "$active" ]]; then
    echo "::warning::No supported $size simulator on $runtime"
    continue
  fi
  echo "Checking $model ($runtime)"
  xcrun simctl bootstatus "$active" -b
  xcrun simctl install "$active" "$app"
  bash Verification/capture-today.sh "$active" app.weekplan.ios "$output/$model" sizes ||
    echo "::warning::Inspect the unmatched $model frames"
  cleanup
done
