#!/usr/bin/env bash
# Lists what the macOS runner image actually has: hardware, Xcode installs and simulator runtimes.
# Output goes to the log and, folded, to the job summary. It takes a few seconds and catches image drift.
set -uo pipefail

report="$(mktemp)"
{
  echo "Runner label: ${RUNNER_LABEL:-unknown}"
  echo "Image: ${ImageOS:-?} ${ImageVersion:-?}"
  echo "macOS: $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m)"
  echo "CPU: $(sysctl -n machdep.cpu.brand_string 2>/dev/null), $(sysctl -n hw.ncpu) logical cores, $(( $(sysctl -n hw.memsize) / 1073741824 )) GB memory"
  echo "Default developer dir: $(xcode-select -p)"
  echo
  echo "Xcode installs (path, version, build, symlink target):"
  for app in /Applications/Xcode*.app; do
    version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist" 2>/dev/null)"
    build="$(/usr/libexec/PlistBuddy -c 'Print :ProductBuildVersion' "$app/Contents/version.plist" 2>/dev/null)"
    if [[ -L "$app" ]]; then target=" -> $(readlink "$app")"; else target=""; fi
    echo "  $app  $version  $build$target"
  done
  echo
  echo "Simulator runtimes:"
  xcrun simctl list runtimes 2>&1 | sed 's/^/  /'
} > "$report" 2>&1

cat "$report"
if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
  {
    echo "<details><summary>Runner image diagnostic (${RUNNER_LABEL:-macOS})</summary>"
    echo
    echo '```'
    cat "$report"
    echo '```'
    echo "</details>"
    echo
  } >> "$GITHUB_STEP_SUMMARY"
fi
rm -f "$report"
exit 0
