#!/usr/bin/env bash
# Guard rail: no Swift file may grow past MAX_LINES (default 800).
# Files that were already larger when the guard rail arrived are listed in
# file-size-allowlist.txt with their line count on that day. They may shrink,
# but they may not grow; the split packages (F11, F13) remove them from the list.
set -euo pipefail

cd "$(dirname "$0")/../.."
max="${MAX_LINES:-800}"
allowlist=".github/scripts/file-size-allowlist.txt"

declare -A ceiling=()
while read -r path lines _; do
  [[ -z "${path:-}" || "$path" == \#* ]] && continue
  ceiling["$path"]="$lines"
done < "$allowlist"

failures=0
checked=0
while IFS= read -r -d '' file; do
  file="${file#./}"
  lines="$(awk 'END { print NR }' "$file")"
  checked=$((checked + 1))
  limit="${ceiling[$file]:-$max}"
  if (( lines > limit )); then
    failures=$((failures + 1))
    if [[ -n "${ceiling[$file]:-}" ]]; then
      echo "::error file=$file::$file has $lines lines. It is allow-listed at $limit and may not grow; move code out instead."
    else
      echo "::error file=$file::$file has $lines lines (limit $max). Split it into smaller files."
    fi
  elif [[ -n "${ceiling[$file]:-}" ]]; then
    echo "allow-listed: $file $lines/$limit lines"
  fi
done < <(find . \( -name .git -o -name .build -o -name DerivedData -o -name build \) -prune -o -name '*.swift' -type f -print0 | sort -z)

for path in "${!ceiling[@]}"; do
  if [[ ! -f "$path" ]]; then
    echo "::notice::$path is in $allowlist but no longer exists; remove it from the list."
  fi
done

echo "Checked $checked Swift files against a limit of $max lines; $failures over."
(( failures == 0 ))
