#!/usr/bin/env bash
# 3. Debug APK with the production configuration (live API, Razorpay, Maps,
#    Firebase), signed with the local debug key.
#
# Usage:  tool/build/debug.sh
# Output: ~/Desktop/Build/<YYYY-MM-DD>/BookMyPooja-v<version>-debug-<time>.apk
# Env:    SKIP_TESTS=1 skips the unit tests.

source "$(dirname "$0")/_common.sh"

VERSION="$(current_version)"
bold "Debug build ($APP_NAME $VERSION)"

check_env
run_unit_tests

bold "Building debug APK"
flutter pub get >/dev/null
flutter build apk --debug --dart-define-from-file="$ENV_FILE"

APK="build/app/outputs/flutter-apk/app-debug.apk"
[ -f "$APK" ] || die "Build finished but $APK is missing."

OUT="$(copy_output "$APK" "$APP_NAME-v$VERSION-debug-$NOW.apk")"
ok "Debug APK: $OUT"

offer_install "$OUT"
