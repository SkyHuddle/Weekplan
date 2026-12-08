#!/usr/bin/env bash
# Runs the Foundation-only logic checks on Linux, the same way the existing CI runs them on macOS:
# app sources concatenated with an examples file and run as one Swift script.
#   - parser preflight      (simulator-preview.yml, "Verify sample capture parsing")
#   - TaggingExamples       (Verification/verify-models.sh)
#   - RoutineCaptureExamples (Verification/verify-models.sh)
# The SwiftData checks in verify-models.sh need Apple's SwiftData and stay on macOS.
# F07 replaces this script with `swift test` on the PlannerCore package.
set -euo pipefail

cd "$(dirname "$0")/../.."
checks="$(mktemp -d "${TMPDIR:-/tmp}/weekplan-linux-checks.XXXXXX")"
trap 'rm -rf "$checks"' EXIT

# Same concatenation as planning() in Verification/verify-models.sh.
planning() {
  cat Weekplan/RoutinePlanning.swift Weekplan/Planning.swift
  if [[ -f Weekplan/RoutineCapture.swift ]]; then cat Weekplan/RoutineCapture.swift; fi
}

run_check() {
  local name="$1" examples="$2"
  local started
  started="$(date +%s)"
  planning > "$checks/$name.swift"
  cat "$examples" >> "$checks/$name.swift"
  echo "::group::$name"
  if swift "$checks/$name.swift"; then
    echo "::endgroup::"
    echo "$name passed in $(( $(date +%s) - started ))s"
    echo "| $name | passed | $(( $(date +%s) - started )) |" >> "$checks/results.md"
  else
    echo "::endgroup::"
    echo "::error::$name failed"
    echo "| $name | **failed** | $(( $(date +%s) - started )) |" >> "$checks/results.md"
    return 1
  fi
}

status=0
run_check parser-preflight .github/scripts/parser-preflight.swift || status=1
run_check TaggingExamples Verification/TaggingExamples.swift || status=1
run_check RoutineCaptureExamples Verification/RoutineCaptureExamples.swift || status=1

if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
  {
    echo "### Logic checks on Linux"
    echo
    echo "| Check | Result | Seconds |"
    echo "|---|---|---|"
    cat "$checks/results.md"
    echo
  } >> "$GITHUB_STEP_SUMMARY"
fi
exit "$status"
