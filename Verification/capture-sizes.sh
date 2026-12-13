#!/usr/bin/env bash
# Use the same runtime, data and clock as the test runner. Reuse the typed
# simulator for compact frames. Only boot one additional size at a time.
set -euo pipefail
app="$1"
output="$2"
runner="$WEEKPLAN_SIMULATOR"
for size in compact large; do
  choice=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
groups = json.load(sys.stdin)["devices"]
size, runner = sys.argv[1:]
phones = next(group for group in groups.values() if any(d["udid"] == runner for d in group))
models = (["iPhone 17e", "iPhone 16e", "iPhone SE (3rd generation)", "iPhone 16"]
          if size == "compact" else ["iPhone 17 Pro Max", "iPhone 16 Pro Max", "iPhone 15 Pro Max"])
for model in models:
    phone = next((d for d in phones if d["name"] == model), None)
    if phone:
        print(phone["udid"], model.replace(" ", "-"))
        break
' "$size" "$runner")
  if [[ -z "$choice" ]]; then
    echo "::error::No $size iPhone on the simulator runtime"
    exit 1
  fi
  read -r device model <<< "$choice"
  echo "Checking $model"
  xcrun simctl bootstatus "$device" -b
  xcrun simctl install "$device" "$app"
  bash Verification/capture-today.sh "$device" app.weekplan.ios "$output/$model" sizes ||
    echo "::warning::Inspect the unmatched $model frames"
  bash Verification/capture-screens.sh "$device" app.weekplan.ios "$output/$model" sizes ||
    echo "::warning::Inspect the unmatched Review frames on $model"
  xcrun simctl shutdown "$device"
  for frame in 20-today-morning 29-today-large-text 05-review 05-review-ax2; do
    if [[ ! -s "$output/$model/$frame.png" && ! -s "$output/$model/$frame-unmatched.png" ]]; then
      echo "::error::Missing $frame on $model"
      exit 1
    fi
  done
done
