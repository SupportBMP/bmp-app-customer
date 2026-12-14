#!/usr/bin/env bash
# Shared helpers for tool/build/*.sh. Sourced, not run directly.
# Written for macOS's bash 3.2 (no mapfile, no associative arrays).

set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$PROJECT_DIR"

APP_ID="com.bookmypooja.bmp_app"
APP_NAME="BookMyPooja"
ENV_FILE="env/prod.json"
BUILD_ROOT="$HOME/Desktop/Build"
TODAY="$(date +%Y-%m-%d)"
NOW="$(date +%H%M%S)"
OUT_DIR="$BUILD_ROOT/$TODAY"

bold() { printf '\n\033[1m▶ %s\033[0m\n' "$*"; }
info() { printf '  %s\n' "$*"; }
ok()   { printf '\033[32m✔ %s\033[0m\n' "$*"; }
warn() { printf '\033[33m⚠ %s\033[0m\n' "$*" >&2; }
die()  { printf '\033[31m✖ %s\033[0m\n' "$*" >&2; exit 1; }

# ask "Question?" -> returns 0 for yes, 1 for no. Default is no.
ask() {
  local reply
  read -r -p "$1 [y/N] " reply
  case "$reply" in [yY]|[yY][eE][sS]) return 0 ;; *) return 1 ;; esac
}

# --- Version ----------------------------------------------------------------

current_version()      { grep -E '^version:' pubspec.yaml | head -1 | awk '{print $2}'; }
current_build_name()   { current_version | cut -d+ -f1; }
current_build_number() { current_version | cut -d+ -f2; }

# --- Environment / configuration --------------------------------------------

json_value() { # json_value KEY -> value from env/prod.json ("" if missing)
  python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get(sys.argv[2], ""))' "$ENV_FILE" "$1"
}

# Checks env/prod.json holds every production value and exports the Maps key
# Gradle puts into AndroidManifest.xml.
check_env() {
  bold "Checking production configuration ($ENV_FILE)"
  [ -f "$ENV_FILE" ] || die "$ENV_FILE not found. Copy env/prod.example.json and fill in the live values."
  python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$ENV_FILE" 2>/dev/null \
    || die "$ENV_FILE is not valid JSON."

  local key value missing=""
  for key in API_HOST SITE_URL RAZORPAY_KEY GOOGLE_API_KEY SANITY_PROJECT_ID; do
    value="$(json_value "$key")"
    case "$value" in
      ""|*xxxx*|your-*) missing="$missing $key" ;;
    esac
  done
  [ -z "$missing" ] || die "$ENV_FILE is missing or has placeholder values for:$missing"

  case "$(json_value RAZORPAY_KEY)" in
    rzp_live_*) info "Razorpay: live key" ;;
    rzp_test_*) warn "Razorpay key is a TEST key (rzp_test_…): payments will not be real." ;;
    *)          warn "Razorpay key does not start with rzp_live_ / rzp_test_." ;;
  esac

  # Google Maps key for the manifest: env var, else GOOGLE_MAPS_API_KEY in
  # prod.json, else the GOOGLE_API_KEY (Places) key.
  if [ -z "${GOOGLE_MAPS_API_KEY:-}" ]; then
    GOOGLE_MAPS_API_KEY="$(json_value GOOGLE_MAPS_API_KEY)"
    [ -n "$GOOGLE_MAPS_API_KEY" ] || GOOGLE_MAPS_API_KEY="$(json_value GOOGLE_API_KEY)"
  fi
  export GOOGLE_MAPS_API_KEY
  info "Google Maps key: set"

  if [ -f android/app/google-services.json ]; then
    info "Firebase (push notifications): google-services.json present"
  else
    warn "android/app/google-services.json missing: push notifications will be disabled."
  fi
  ok "Production configuration looks complete"
}

check_signing() {
  [ -f android/key.properties ] \
    || die "android/key.properties not found: the build would be signed with the debug key."
  info "Signing: upload key from android/key.properties"
}

# --- Tests ------------------------------------------------------------------

run_unit_tests() {
  if [ "${SKIP_TESTS:-0}" = "1" ]; then
    warn "SKIP_TESTS=1: unit tests skipped."
    return
  fi
  bold "Running unit / widget tests for the whole app"
  flutter pub get >/dev/null
  # Same gate as CI: every test plus the coverage thresholds.
  tool/check.sh unit || die "Unit tests failed. No build was created."
  ok "All unit tests passed"
}

# --- Build output -----------------------------------------------------------

# Confirms the Razorpay key was compiled into libapp.so (1.0.2 shipped without it).
verify_keys_in_artifact() { # verify_keys_in_artifact <apk|aab> <path>
  local tmp so key
  tmp="$(mktemp -d)"
  key="$(json_value RAZORPAY_KEY)"
  if [ "$1" = "aab" ]; then so="base/lib/arm64-v8a/libapp.so"; else so="lib/arm64-v8a/libapp.so"; fi
  unzip -q -o "$2" "$so" -d "$tmp" 2>/dev/null || { rm -rf "$tmp"; die "Could not find $so in $2"; }
  if LC_ALL=C grep -q -a -F "$key" "$tmp/$so"; then
    ok "Verified: Razorpay key is compiled into the build"
  else
    rm -rf "$tmp"
    die "Razorpay key NOT found in $so: this build would break payments. Do not ship it."
  fi
  rm -rf "$tmp"
}

copy_output() { # copy_output <source> <dest file name> -> prints the dest path
  mkdir -p "$OUT_DIR"
  cp "$1" "$OUT_DIR/$2"
  printf '%s\n' "$OUT_DIR/$2"
}

# --- Device install ---------------------------------------------------------

find_adb() {
  if command -v adb >/dev/null 2>&1; then command -v adb; return; fi
  local sdk
  for sdk in "${ANDROID_HOME:-}" "${ANDROID_SDK_ROOT:-}" "$HOME/Library/Android/sdk"; do
    if [ -n "$sdk" ] && [ -x "$sdk/platform-tools/adb" ]; then echo "$sdk/platform-tools/adb"; return; fi
  done
  return 1
}

# Picks one connected device; sets DEVICE_SERIAL.
pick_device() {
  local adb="$1" devices count i choice
  while true; do
    devices="$("$adb" devices | awk 'NR>1 && $2=="device" {print $1}')"
    count="$(printf '%s' "$devices" | grep -c . || true)"
    if [ "$count" -ge 1 ]; then break; fi
    if "$adb" devices | awk 'NR>1' | grep -q unauthorized; then
      warn "Device is connected but unauthorized: accept the USB debugging prompt on the phone."
    else
      warn "No Android device found. Connect your phone with USB debugging on."
    fi
    read -r -p "Press Enter to retry, or type s to skip installing: " choice
    [ "$choice" = "s" ] && return 1
  done

  if [ "$count" -eq 1 ]; then
    DEVICE_SERIAL="$devices"
  else
    echo "Connected devices:"
    i=1
    for d in $devices; do
      printf '  %d) %s  (%s)\n' "$i" "$d" "$("$adb" -s "$d" shell getprop ro.product.model | tr -d '\r')"
      i=$((i + 1))
    done
    while true; do
      read -r -p "Install on which device? [1-$count] " choice
      case "$choice" in ''|*[!0-9]*) continue ;; esac
      if [ "$choice" -ge 1 ] && [ "$choice" -le "$count" ]; then break; fi
    done
    DEVICE_SERIAL="$(printf '%s\n' $devices | sed -n "${choice}p")"
  fi
}

# Asks, then uninstalls any existing copy and installs the APK.
offer_install() { # offer_install <apk path>
  local apk="$1" adb model
  echo
  ask "Install this build on your device?" || { info "Not installing. Build is at: $apk"; return 0; }

  adb="$(find_adb)" || die "adb not found. Install Android platform-tools or set ANDROID_HOME."
  pick_device "$adb" || { info "Skipped install. Build is at: $apk"; return 0; }
  model="$("$adb" -s "$DEVICE_SERIAL" shell getprop ro.product.model | tr -d '\r')"

  bold "Installing on $model ($DEVICE_SERIAL)"
  if "$adb" -s "$DEVICE_SERIAL" shell pm list packages "$APP_ID" | tr -d '\r' | grep -qx "package:$APP_ID"; then
    info "$APP_NAME is already installed: uninstalling it first (app data will be cleared)"
    "$adb" -s "$DEVICE_SERIAL" uninstall "$APP_ID" >/dev/null || die "Uninstall failed."
    ok "Uninstalled the old version"
  else
    info "$APP_NAME is not installed on this device"
  fi

  "$adb" -s "$DEVICE_SERIAL" install "$apk" || die "Install failed."
  ok "Installed on $model"
  "$adb" -s "$DEVICE_SERIAL" shell monkey -p "$APP_ID" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1 \
    && info "Launched $APP_NAME" || true
}
