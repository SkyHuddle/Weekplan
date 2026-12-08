#!/usr/bin/env bash
# Guard rail: views under Features/ never write to SwiftData directly.
# They call the store and service layer instead (F10).
# Mode comes from GUARD_VIEW_WRITES: off (default), warn, or enforce.
# Turn it to enforce in the PR that finishes F10, once Features/ exists and its writes go through PlannerStore.
set -euo pipefail

cd "$(dirname "$0")/../.."
mode="${GUARD_VIEW_WRITES:-off}"
if [[ "$mode" == off ]]; then
  echo "View-write guard rail is off until F10 moves writes into the store layer (see docs/ci.md)."
  exit 0
fi

# context.insert(...), context.delete(...), try context.save(), and the modelContext spellings.
pattern='\b[A-Za-z_]*[Cc]ontext\.(insert|delete)\(|\btry[!?]?[[:space:]]+[A-Za-z_]*[Cc]ontext\.save\('
level=warning
[[ "$mode" == enforce ]] && level=error

hits=0
while IFS= read -r -d '' file; do
  file="${file#./}"
  case "/$file/" in */Features/*) ;; *) continue ;; esac
  while IFS=: read -r line _; do
    hits=$((hits + 1))
    echo "::$level file=$file,line=$line::SwiftData write in a feature view. Call the store or a service instead."
  done < <(grep -nE "$pattern" "$file" || true)
done < <(find . \( -name .git -o -name .build -o -name DerivedData -o -name build \) -prune -o -name '*.swift' -type f -print0 | sort -z)

echo "$hits SwiftData write(s) under Features/ (mode: $mode)."
[[ "$mode" != enforce ]] || (( hits == 0 ))
