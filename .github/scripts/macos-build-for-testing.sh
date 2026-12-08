#!/usr/bin/env bash
# Compiles the app and its test bundles for the iOS Simulator with a fixed DerivedData path,
# then packs Build/Products (app, test runner, .xctestrun) for upload.
# Env: WEEKPLAN_DERIVED_DATA (required), COMPILATION_CACHE (YES/NO, default YES).
set -euo pipefail

cd "$(dirname "$0")/../.."
derived="${WEEKPLAN_DERIVED_DATA:?}"
log="$RUNNER_TEMP/ci-fast-build.log"
arch="$(uname -m)"

settings=(
  ARCHS="$arch" ONLY_ACTIVE_ARCH=NO
  CODE_SIGN_IDENTITY=-
  COMPILER_INDEX_STORE_ENABLE=NO
  OTHER_SWIFT_FLAGS="-Xfrontend -solver-expression-time-threshold=3000"
)
if [[ "${COMPILATION_CACHE:-YES}" == YES ]]; then
  settings+=(COMPILATION_CACHE_ENABLE_CACHING=YES)
fi

echo "xcodebuild build-for-testing for iOS Simulator ($arch), DerivedData $derived"
printf '  %s\n' "${settings[@]}"
started="$(date +%s)"
if ! xcodebuild -project Weekplan.xcodeproj -scheme Weekplan -configuration Debug \
    -destination 'generic/platform=iOS Simulator' -derivedDataPath "$derived" \
    -showBuildTimingSummary "${settings[@]}" build-for-testing > "$log" 2>&1; then
  echo "::group::Errors"
  grep -E '(error|fatal error):' "$log" | sort -u | head -n 60 || true
  echo "::endgroup::"
  tail -n 200 "$log"
  exit 1
fi
seconds=$(( $(date +%s) - started ))

echo "::group::Build timing summary"
sed -n '/Build Timing Summary/,$p' "$log" | head -n 60
echo "::endgroup::"
grep -E 'warning:' "$log" | sort -u | head -n 40 || true

products="$derived/Build/Products"
ls -la "$products" "$products"/Debug-iphonesimulator
xctestrun="$(ls "$products"/*.xctestrun 2>/dev/null | head -n 1 || true)"
if [[ -z "$xctestrun" ]]; then
  echo "::error::build-for-testing produced no .xctestrun in $products"
  exit 1
fi
test -d "$products/Debug-iphonesimulator/Weekplan.app"

# Pack with tar so executable bits and symlinks survive the artifact round trip.
tar -czf "$RUNNER_TEMP/weekplan-build-products.tar.gz" -C "$derived/Build" Products
products_size="$(du -sh "$RUNNER_TEMP/weekplan-build-products.tar.gz" | cut -f1)"

cas_size="none"
cas_dir="$(find "$derived" -maxdepth 2 -type d -name 'CompilationCache.noindex' 2>/dev/null | head -n 1 || true)"
if [[ -n "$cas_dir" ]]; then cas_size="$(du -sh "$cas_dir" | cut -f1) at ${cas_dir#"$derived"/}"; fi
# With a warm compilation cache, SwiftCompile drops from about a minute to under a second.
swift_compile="$(grep -m 1 -E '^SwiftCompile \(' "$log" | sed -E 's/^SwiftCompile \(([0-9]+) tasks?\) \| ([0-9.]+) seconds/\2 s in \1 tasks/' || true)"

{
  echo "Build: xcodebuild build-for-testing, ${seconds}s"
  echo "Products: $(basename "$xctestrun"), archive $products_size"
  echo "DerivedData: $(du -sh "$derived" | cut -f1); compilation cache: $cas_size; SwiftCompile: ${swift_compile:-not reported}"
} >> "$RUNNER_TEMP/ci-fast-facts"
