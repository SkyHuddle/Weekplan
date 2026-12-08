#!/usr/bin/env bash
# Guard rail: no raw colour literals outside DesignSystem/.
# Mode comes from GUARD_RAW_COLOURS: off (default), warn, or enforce.
# Turn it to enforce in the F16 token-pass PR, once every colour lives in DesignSystem/.
set -euo pipefail

cd "$(dirname "$0")/../.."
mode="${GUARD_RAW_COLOURS:-off}"
if [[ "$mode" == off ]]; then
  echo "Raw colour guard rail is off until F16 moves every colour into DesignSystem/ (see docs/ci.md)."
  exit 0
fi

pattern='\b(UI|NS)?Color\((red|hue|white|hex|rgb|0x|\.sRGB|\.displayP3|\.sRGBLinear)\b|#colorLiteral\('
level=warning
[[ "$mode" == enforce ]] && level=error

hits=0
while IFS= read -r -d '' file; do
  file="${file#./}"
  case "/$file/" in */DesignSystem/*) continue ;; esac
  while IFS=: read -r line _; do
    hits=$((hits + 1))
    echo "::$level file=$file,line=$line::Raw colour literal outside DesignSystem/. Use a design token."
  done < <(grep -nE "$pattern" "$file" || true)
done < <(find . \( -name .git -o -name .build -o -name DerivedData -o -name build -o -name Verification \) -prune -o -name '*.swift' -type f -print0 | sort -z)

echo "$hits raw colour literal(s) outside DesignSystem/ (mode: $mode)."
[[ "$mode" != enforce ]] || (( hits == 0 ))
