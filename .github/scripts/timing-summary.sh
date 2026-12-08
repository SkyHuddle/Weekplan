#!/usr/bin/env bash
# Writes the job's phase timings to the job summary.
# Steps record phase ends with:  echo "<phase> $(date +%s)" >> "$RUNNER_TEMP/ci-fast-marks"
# and free-form facts with:      echo "<fact>" >> "$RUNNER_TEMP/ci-fast-facts"
# Usage: timing-summary.sh "<job title>"
set -uo pipefail

title="${1:-Job}"
marks="${RUNNER_TEMP:-/tmp}/ci-fast-marks"
facts="${RUNNER_TEMP:-/tmp}/ci-fast-facts"
out="$(mktemp)"
echo "summary $(date +%s)" >> "$marks"

queue=""
if command -v gh > /dev/null && command -v python3 > /dev/null && [[ -n "${GH_TOKEN:-}" ]]; then
  # Time between the job being queued and a runner picking it up.
  queue="$(gh api "repos/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID/attempts/${GITHUB_RUN_ATTEMPT:-1}/jobs" 2>/dev/null |
    python3 -c '
import json, sys, datetime
name = sys.argv[1]
parse = lambda s: datetime.datetime.fromisoformat(s.replace("Z", "+00:00"))
for job in json.load(sys.stdin)["jobs"]:
    if job.get("runner_name") == name and job.get("started_at") and job.get("created_at"):
        print(int((parse(job["started_at"]) - parse(job["created_at"])).total_seconds()))
        break
' "${RUNNER_NAME:-}" 2>/dev/null)"
fi

{
  echo "### $title"
  echo
  if [[ -s "$facts" ]]; then
    sed 's/^/- /' "$facts"
    echo
  fi
  echo "| Phase | Seconds |"
  echo "|---|---:|"
  [[ -n "$queue" ]] && echo "| Queued before a runner started | $queue |"
  first=""
  previous=""
  while read -r mark; do
    # Labels may contain spaces; the epoch is the last field.
    stamp="${mark##* }"
    label="${mark% *}"
    [[ "$stamp" =~ ^[0-9]+$ ]] || continue
    if [[ -z "$first" ]]; then
      first="$stamp"
    else
      echo "| $label | $(( stamp - previous )) |"
    fi
    previous="$stamp"
  done < "$marks"
  if [[ -n "$first" ]]; then
    total=$(( previous - first ))
    echo "| **Steps total** | **$total ($(( total / 60 ))m $(( total % 60 ))s)** |"
  fi
  echo
} >> "$out"

# Same table in the log and in the job summary.
cat "$out"
if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then cat "$out" >> "$GITHUB_STEP_SUMMARY"; fi
rm -f "$out"
