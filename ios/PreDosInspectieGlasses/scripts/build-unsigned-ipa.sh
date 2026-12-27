#!/usr/bin/env bash
# Bouwt de Sideload-variant zonder code signing en verpakt PreDosInspectieBril-sideload.ipa.
# Bedoeld voor macOS (lokaal, GitHub Actions of Codemagic). Sideloadly of AltStore tekent daarna met een gratis Apple ID.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Dit script vereist macOS met Xcode." >&2
  exit 1
fi

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "xcodebuild ontbreekt. Installeer Xcode en de command line tools." >&2
  exit 1
fi

if [[ ! -f Config/Secrets.xcconfig ]]; then
  cp Config/Secrets.xcconfig.example Config/Secrets.xcconfig
  echo "Config/Secrets.xcconfig ontbrak; example-waarden gekopieerd (MetaAppID 0, Developer Mode)."
fi

if command -v xcodegen >/dev/null 2>&1; then
  echo "Xcode-project vernieuwen met xcodegen…"
  xcodegen generate
elif [[ ! -d PreDosInspectieGlasses.xcodeproj ]]; then
  echo "Xcode-project ontbreekt; genereren met scripts/generate_xcodeproj.py…"
  python3 scripts/generate_xcodeproj.py
fi

SCHEME="PreDosInspectieGlasses-Sideload"
CONFIGURATION="Sideload"
DERIVED_DATA="$ROOT/build/DerivedData"
IPA_DIR="$ROOT/build"
IPA_PATH="$IPA_DIR/PreDosInspectieBril-sideload.ipa"
PAYLOAD_DIR="$ROOT/build/ipa-payload"

mkdir -p "$DERIVED_DATA" "$IPA_DIR"

echo "Swift-packages ophalen…"
xcodebuild \
  -project PreDosInspectieGlasses.xcodeproj \
  -scheme "$SCHEME" \
  -configuration "$CONFIGURATION" \
  -resolvePackageDependencies \
  -derivedDataPath "$DERIVED_DATA"

echo "Sideload-variant compileren zonder code signing…"
xcodebuild \
  -project PreDosInspectieGlasses.xcodeproj \
  -scheme "$SCHEME" \
  -configuration "$CONFIGURATION" \
  -destination "generic/platform=iOS" \
  -derivedDataPath "$DERIVED_DATA" \
  -disableAutomaticPackageResolution \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  CODE_SIGN_ENTITLEMENTS="" \
  DEVELOPMENT_TEAM="" \
  ONLY_ACTIVE_ARCH=NO \
  build

APP_PATH="$(find "$DERIVED_DATA/Build/Products" -type d -name "*.app" -path "*Sideload-iphoneos*" | head -n 1)"
if [[ -z "$APP_PATH" ]]; then
  APP_PATH="$(find "$DERIVED_DATA/Build/Products" -type d -name "*.app" -path "*iphoneos*" | head -n 1)"
fi
if [[ -z "$APP_PATH" || ! -d "$APP_PATH" ]]; then
  echo "Geen .app gevonden na de Sideload-build." >&2
  find "$DERIVED_DATA/Build/Products" -maxdepth 3 -print >&2 || true
  exit 1
fi

INFO_PLIST="$APP_PATH/Info.plist"
if [[ ! -f "$INFO_PLIST" ]]; then
  echo "Info.plist ontbreekt in $APP_PATH." >&2
  exit 1
fi

python3 - "$INFO_PLIST" <<'PY'
import plistlib
import sys
from pathlib import Path

info = plistlib.loads(Path(sys.argv[1]).read_bytes())
modes = info.get("UIBackgroundModes") or []
protocols = info.get("UISupportedExternalAccessoryProtocols") or []
missing = []
if "external-accessory" not in modes:
    missing.append("UIBackgroundModes.external-accessory")
if "com.meta.ar.wearable" not in protocols:
    missing.append("UISupportedExternalAccessoryProtocols.com.meta.ar.wearable")
if missing:
    raise SystemExit("Sideload-IPA mist verplichte Bluetooth Classic-sleutels: " + ", ".join(missing))
print("Sideload Info.plist bevat Bluetooth Classic-sleutels voor een gratis Apple ID.")
PY

rm -rf "$PAYLOAD_DIR"
mkdir -p "$PAYLOAD_DIR/Payload"
cp -R "$APP_PATH" "$PAYLOAD_DIR/Payload/"
rm -f "$IPA_PATH"
(
  cd "$PAYLOAD_DIR"
  zip -qry "$IPA_PATH" Payload
)
rm -rf "$PAYLOAD_DIR"

if [[ -n "${GITHUB_WORKSPACE:-}" ]]; then
  cp "$IPA_PATH" "$GITHUB_WORKSPACE/PreDosInspectieBril-sideload.ipa"
fi
if [[ -n "${CM_BUILD_DIR:-}" ]]; then
  mkdir -p "$CM_BUILD_DIR/build"
  cp "$IPA_PATH" "$CM_BUILD_DIR/build/PreDosInspectieBril-sideload.ipa"
fi

echo "Klaar: $IPA_PATH"
ls -lh "$IPA_PATH"
