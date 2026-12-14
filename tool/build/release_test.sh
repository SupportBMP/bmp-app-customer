#!/usr/bin/env bash
# 2. Release APK for final testing by developers: same code, configuration and
#    signing as the Play Store build, but an installable .apk and no version bump.
#
# Usage:  tool/build/release_test.sh
# Output: ~/Desktop/Build/<YYYY-MM-DD>/BookMyPooja-v<version>-release-test-<time>.apk
# Env:    SKIP_TESTS=1 skips the unit tests (not recommended).

source "$(dirname "$0")/_common.sh"

VERSION="$(current_version)"
bold "Release test build ($APP_NAME $VERSION)"

check_env
check_signing
run_unit_tests

bold "Building release APK"
flutter pub get >/dev/null
flutter build apk --release --dart-define-from-file="$ENV_FILE"

APK="build/app/outputs/flutter-apk/app-release.apk"
[ -f "$APK" ] || die "Build finished but $APK is missing."
verify_keys_in_artifact apk "$APK"

OUT="$(copy_output "$APK" "$APP_NAME-v$VERSION-release-test-$NOW.apk")"
ok "Release test APK: $OUT"

offer_install "$OUT"
