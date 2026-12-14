#!/usr/bin/env bash
# 1. Play Store release: bumps the version in pubspec.yaml and builds a
#    signed App Bundle (.aab) with the production configuration.
#
# Usage:  tool/build/playstore.sh [patch|minor|major|build|<x.y.z>]
#         (no argument = asks which part of the version to bump)
# Output: ~/Desktop/Build/<YYYY-MM-DD>/BookMyPooja-v<version>-playstore-<time>.aab
#         plus mapping.txt (upload it in Play Console to deobfuscate crashes).
# Env:    SKIP_TESTS=1 skips the unit tests (not recommended).

source "$(dirname "$0")/_common.sh"

bold "Play Store release build"

if [ -n "$(git status --porcelain 2>/dev/null)" ]; then
  warn "You have uncommitted changes; they will be included in this build."
  ask "Continue anyway?" || exit 1
fi

check_env
check_signing
run_unit_tests

# --- Version bump -----------------------------------------------------------
OLD_VERSION="$(current_version)"
OLD_NAME="$(current_build_name)"
OLD_NUMBER="$(current_build_number)"
MAJOR="$(echo "$OLD_NAME" | cut -d. -f1)"
MINOR="$(echo "$OLD_NAME" | cut -d. -f2)"
PATCH="$(echo "$OLD_NAME" | cut -d. -f3)"
NEW_NUMBER=$((OLD_NUMBER + 1))

choice="${1:-}"
if [ -z "$choice" ]; then
  bold "Current version: $OLD_VERSION"
  echo "  1) patch  -> $MAJOR.$MINOR.$((PATCH + 1))+$NEW_NUMBER"
  echo "  2) minor  -> $MAJOR.$((MINOR + 1)).0+$NEW_NUMBER"
  echo "  3) major  -> $((MAJOR + 1)).0.0+$NEW_NUMBER"
  echo "  4) build number only -> $OLD_NAME+$NEW_NUMBER"
  echo "  5) enter a version name"
  read -r -p "Choose [1-5] (default 1): " choice
fi
case "${choice:-1}" in
  1|patch) NEW_NAME="$MAJOR.$MINOR.$((PATCH + 1))" ;;
  2|minor) NEW_NAME="$MAJOR.$((MINOR + 1)).0" ;;
  3|major) NEW_NAME="$((MAJOR + 1)).0.0" ;;
  4|build) NEW_NAME="$OLD_NAME" ;;
  5) read -r -p "Version name (x.y.z): " NEW_NAME ;;
  *) NEW_NAME="$choice" ;;
esac
echo "$NEW_NAME" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$' || die "Invalid version name: $NEW_NAME"
NEW_VERSION="$NEW_NAME+$NEW_NUMBER"

ask "Build $APP_NAME $NEW_VERSION (was $OLD_VERSION) for the Play Store?" || exit 1

sed -i '' -E "s/^version: .*/version: $NEW_VERSION/" pubspec.yaml
# Put the old version back if the build fails or is cancelled.
restore_version() {
  sed -i '' -E "s/^version: .*/version: $OLD_VERSION/" pubspec.yaml
  warn "Build did not finish: pubspec.yaml restored to $OLD_VERSION"
}
trap restore_version EXIT
ok "pubspec.yaml version: $OLD_VERSION -> $NEW_VERSION"

# --- Build ------------------------------------------------------------------
bold "Building release App Bundle"
flutter clean >/dev/null
flutter pub get >/dev/null
flutter build appbundle --release --dart-define-from-file="$ENV_FILE"

AAB="build/app/outputs/bundle/release/app-release.aab"
[ -f "$AAB" ] || die "Build finished but $AAB is missing."
verify_keys_in_artifact aab "$AAB"

BASE="$APP_NAME-v$NEW_NAME+$NEW_NUMBER-playstore-$NOW"
OUT="$(copy_output "$AAB" "$BASE.aab")"
MAPPING="build/app/outputs/mapping/release/mapping.txt"
[ -f "$MAPPING" ] && copy_output "$MAPPING" "$BASE-mapping.txt" >/dev/null

trap - EXIT

bold "Done"
ok "Play Store bundle: $OUT"
[ -f "$MAPPING" ] && info "R8 mapping:        $OUT_DIR/$BASE-mapping.txt"
info "Version $NEW_VERSION is now in pubspec.yaml. Commit it:"
info "  git commit -am \"Release $NEW_VERSION\" && git tag v$NEW_NAME+$NEW_NUMBER"
open "$OUT_DIR" 2>/dev/null || true
