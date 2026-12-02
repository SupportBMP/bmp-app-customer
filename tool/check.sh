#!/usr/bin/env bash
# The app's quality gate, in the order CI runs it:
#
#   1. Lint   — flutter analyze; lint rules and warnings fail the build
#   2. Types  — the analyzer's type errors alone (fast signal when lint is noisy)
#   3. Unit   — every unit / widget / theme test, with coverage; every lib/
#               file must be exercised and total coverage must stay above MIN_COVERAGE
#   4. Build  — a debug APK, so a broken Gradle/plugin setup is caught too
#
# Usage:  tool/check.sh [lint|types|unit|build ...]   (no args = all four)
# Env:    MIN_COVERAGE (default 70), MIN_FILE_COVERAGE (default 10),
#         SKIP_BUILD=1 to skip the APK on machines without an Android SDK.
set -euo pipefail
cd "$(dirname "$0")/.."

MIN_COVERAGE="${MIN_COVERAGE:-70}"
MIN_FILE_COVERAGE="${MIN_FILE_COVERAGE:-10}"
steps=("$@")
[ ${#steps[@]} -eq 0 ] && steps=(lint types unit build)

bold() { printf '\n\033[1m▶ %s\033[0m\n' "$*"; }

flutter pub get >/dev/null

for step in "${steps[@]}"; do
  case "$step" in
    lint)
      bold "Lint (flutter analyze, warnings are fatal)"
      flutter analyze --fatal-warnings --no-fatal-infos
      ;;
    types)
      bold "Types (analyzer errors only)"
      flutter analyze --no-fatal-warnings --no-fatal-infos
      ;;
    unit)
      bold "Unit + widget tests with coverage"
      flutter test --coverage
      bold "Coverage gate (total ≥ ${MIN_COVERAGE}%, each file ≥ ${MIN_FILE_COVERAGE}%)"
      dart run tool/coverage.dart --min="$MIN_COVERAGE" --per-file="$MIN_FILE_COVERAGE"
      ;;
    build)
      if [ "${SKIP_BUILD:-0}" = "1" ]; then
        bold "Build skipped (SKIP_BUILD=1)"
        continue
      fi
      bold "Build (debug APK)"
      defines=()
      [ -f env/prod.json ] && defines=(--dart-define-from-file=env/prod.json)
      flutter build apk --debug "${defines[@]}"
      ;;
    *)
      echo "Unknown step: $step (expected lint, types, unit or build)" >&2
      exit 2
      ;;
  esac
done

bold "All checks passed: ${steps[*]}"
