#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
baseline="${1:-dd61de2}"
checks="$(mktemp -d "${TMPDIR:-/tmp}/weekplan-verify.XXXXXX")"
trap 'rm -rf "$checks"' EXIT

audit_source() {
  git show "$baseline:$1"
}

entry_model() {
  sed -n '/^@Model/,/^@main/{ /^@main/!p; }'
}

entry_lifecycle() {
  sed '1d; /^enum EntryFeedback/,$d'
}

planning() {
  cat Weekplan/RoutinePlanning.swift Weekplan/Planning.swift
  if [[ -f Weekplan/RoutineCapture.swift ]]; then cat Weekplan/RoutineCapture.swift; fi
}

models() {
  echo 'import SwiftData'
  planning
  entry_model < Weekplan/WeekplanApp.swift
  cat Weekplan/TagStore.swift Weekplan/ReviewSession.swift Weekplan/Recurrence.swift Weekplan/RoutineStore.swift
  entry_lifecycle < Weekplan/HistoryScreen.swift
  sed '/^struct PlanningPreferencesScreen: View {/,$d' Weekplan/PlanningPreferences.swift
  cat Weekplan/RoutineAvailability.swift
}

planning > "$checks/tags.swift"
cat Verification/TaggingExamples.swift >> "$checks/tags.swift"
swift "$checks/tags.swift"

planning > "$checks/routine-capture.swift"
cat Verification/RoutineCaptureExamples.swift >> "$checks/routine-capture.swift"
swift "$checks/routine-capture.swift"

for check in TagStoreExamples ReviewSessionExamples RoutineExamples RoutinePlanningPreferencesExamples; do
  models > "$checks/$check.swift"
  cat "Verification/$check.swift" >> "$checks/$check.swift"
  swift "$checks/$check.swift"
done

{
  echo 'import SwiftData'
  audit_source Weekplan/Planning.swift
  audit_source Weekplan/WeekplanApp.swift | entry_model
  audit_source Weekplan/TagStore.swift
  audit_source Weekplan/ReviewSession.swift
  audit_source Weekplan/Recurrence.swift
  audit_source Weekplan/HistoryScreen.swift | entry_lifecycle
  cat Verification/RoutineMigrationFixture.swift
} > "$checks/baseline.swift"

models > "$checks/migration.swift"
cat Verification/RoutineMigrationExamples.swift >> "$checks/migration.swift"
swift "$checks/baseline.swift" "$checks/upgrade.store"
swift "$checks/migration.swift" "$checks/upgrade.store" --add-routine
swift "$checks/migration.swift" "$checks/upgrade.store"
