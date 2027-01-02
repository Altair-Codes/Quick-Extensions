#!/usr/bin/env bash
set -euo pipefail

export PATH="$HOME/.cargo/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BASE_XCCONFIG="$REPO_ROOT/mac/Config/Base.xcconfig"

read_xcconfig_val() {
  local key="$1"
  grep -E "^${key}[[:space:]]*=" "$BASE_XCCONFIG" | tail -n 1 | sed -E "s/^${key}[[:space:]]*=[[:space:]]*//" | tr -d '\r'
}

VERSION="$(read_xcconfig_val MARKETING_VERSION)"
BUILD_NUM="$(read_xcconfig_val CURRENT_PROJECT_VERSION)"
REPO_SLUG="Altair-Codes/Quick-Extensions"
RELEASE_NOTES="QuickExtensions（快捷扩展）macOS Universal 通用发行版更新"
OUT_DIR="$REPO_ROOT/dist/release"

while [ "$#" -gt 0 ]; do
  case "$1" in
    --version)
      VERSION="$2"
      shift 2
      ;;
    --build)
      BUILD_NUM="$2"
      shift 2
      ;;
    --repo)
      REPO_SLUG="$2"
      shift 2
      ;;
    --notes)
      RELEASE_NOTES="$2"
      shift 2
      ;;
    --out-dir)
      OUT_DIR="$2"
      shift 2
      ;;
    -h|--help)
      cat <<'USAGE'
Usage: scripts/package-macos.sh [options]
  Builds a single Universal (arm64 + x86_64) QuickExtensions.app, DMG, ZIP, and update-manifest.json.

  --version <semver>      Override MARKETING_VERSION (default from Base.xcconfig)
  --build <int>           Override CURRENT_PROJECT_VERSION (default from Base.xcconfig)
  --repo <owner/repo>     GitHub repo slug (default: Altair-Codes/Quick-Extensions)
  --notes <text>          Release notes embedded in update-manifest.json
  --out-dir <path>        Output directory (default: dist/release)
USAGE
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 1
      ;;
  esac
done

APP_NAME="QuickExtensions"
HOST_BUNDLE_ID="com.altair.quickextensions"
EXT_BUNDLE_ID="com.altair.quickextensions.findersync"
XCODE_ARCHS="arm64 x86_64"
ARCH_KEY="universal"

DERIVED_DATA="$REPO_ROOT/build/ReleaseDerivedData"
STAGE_DMG_DIR="$REPO_ROOT/build/DmgStage"
rm -rf "$DERIVED_DATA" "$STAGE_DMG_DIR"
mkdir -p "$OUT_DIR" "$STAGE_DMG_DIR"

echo "==> Building ${APP_NAME} v${VERSION} (${BUILD_NUM}) Universal (arm64 + x86_64)..."
xcodebuild \
  -project "$REPO_ROOT/mac/FrostClick.xcodeproj" \
  -scheme FrostClick \
  -destination 'platform=macOS' \
  -configuration Release \
  -derivedDataPath "$DERIVED_DATA" \
  ARCHS="$XCODE_ARCHS" \
  ONLY_ACTIVE_ARCH=NO \
  MARKETING_VERSION="$VERSION" \
  CURRENT_PROJECT_VERSION="$BUILD_NUM" \
  build

APP_BUNDLE="$DERIVED_DATA/Build/Products/Release/${APP_NAME}.app"
EXT_BUNDLE="$APP_BUNDLE/Contents/PlugIns/QuickExtensionsFinder.appex"

if [ ! -d "$APP_BUNDLE" ] || [ ! -d "$EXT_BUNDLE" ]; then
  echo "Expected ${APP_NAME}.app and embedded QuickExtensionsFinder.appex not found." >&2
  exit 1
fi

echo "==> Verifying Info.plist metadata & bilingual localization..."
BUILT_VER="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP_BUNDLE/Contents/Info.plist")"
BUILT_BUILD="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP_BUNDLE/Contents/Info.plist")"
BUILT_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP_BUNDLE/Contents/Info.plist")"
BUILT_NAME="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleName' "$APP_BUNDLE/Contents/Info.plist")"
BUILT_LOCALIZED="$(/usr/libexec/PlistBuddy -c 'Print :LSHasLocalizedDisplayName' "$APP_BUNDLE/Contents/Info.plist")"
EXT_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$EXT_BUNDLE/Contents/Info.plist")"
EXT_LOCALIZED="$(/usr/libexec/PlistBuddy -c 'Print :LSHasLocalizedDisplayName' "$EXT_BUNDLE/Contents/Info.plist")"

if [ "$BUILT_VER" != "$VERSION" ] || [ "$BUILT_BUILD" != "$BUILD_NUM" ]; then
  echo "Info.plist version mismatch: got $BUILT_VER ($BUILT_BUILD), expected $VERSION ($BUILD_NUM)" >&2
  exit 1
fi
if [ "$BUILT_ID" != "$HOST_BUNDLE_ID" ] || [ "$BUILT_NAME" != "$APP_NAME" ] || [ "$BUILT_LOCALIZED" != "true" ]; then
  echo "Host Info.plist check failed: id=$BUILT_ID name=$BUILT_NAME localized=$BUILT_LOCALIZED" >&2
  exit 1
fi
if [ "$EXT_ID" != "$EXT_BUNDLE_ID" ] || [ "$EXT_LOCALIZED" != "true" ]; then
  echo "Extension Info.plist check failed: id=$EXT_ID localized=$EXT_LOCALIZED" >&2
  exit 1
fi

for strings_file in \
  "$APP_BUNDLE/Contents/Resources/zh-Hans.lproj/InfoPlist.strings" \
  "$APP_BUNDLE/Contents/Resources/en.lproj/InfoPlist.strings" \
  "$EXT_BUNDLE/Contents/Resources/zh-Hans.lproj/InfoPlist.strings" \
  "$EXT_BUNDLE/Contents/Resources/en.lproj/InfoPlist.strings"; do
  if [ ! -f "$strings_file" ]; then
    echo "Missing localization file: $strings_file" >&2
    exit 1
  fi
  plutil -lint "$strings_file" >/dev/null
done

echo "==> Verifying code signature & universal Mach-O binaries..."
codesign --verify --deep --strict "$APP_BUNDLE"

MACH_O_COUNT=0
while IFS= read -r -d '' candidate; do
  if file -b "$candidate" | grep -q "Mach-O"; then
    MACH_O_COUNT=$((MACH_O_COUNT + 1))
    archs="$(lipo -archs "$candidate")"
    echo "  [Mach-O] ${candidate#"$APP_BUNDLE/"} -> $archs"
    if [[ "$archs" != *"arm64"* ]] || [[ "$archs" != *"x86_64"* ]]; then
      echo "ERROR: Non-universal Mach-O detected: $candidate ($archs)" >&2
      exit 1
    fi
  fi
done < <(find "$APP_BUNDLE" -type f -print0)

if [ "$MACH_O_COUNT" -lt 2 ]; then
  echo "ERROR: Expected at least 2 Mach-O binaries (host + appex), found $MACH_O_COUNT" >&2
  exit 1
fi

# Sync runnable app copy under dist/QuickExtensions.app
rm -rf "$REPO_ROOT/dist/${APP_NAME}.app" "$REPO_ROOT/dist/Quick-Extensions.app" "$REPO_ROOT/dist/FrostClick.app"
ditto "$APP_BUNDLE" "$REPO_ROOT/dist/${APP_NAME}.app"

TAG="v${VERSION}"
ZIP_NAME="${APP_NAME}-${VERSION}-${ARCH_KEY}.zip"
DMG_NAME="${APP_NAME}-${VERSION}-${ARCH_KEY}.dmg"
ZIP_PATH="$OUT_DIR/$ZIP_NAME"
DMG_PATH="$OUT_DIR/$DMG_NAME"
MANIFEST_PATH="$OUT_DIR/update-manifest.json"
SHA_FILE="$OUT_DIR/SHA256SUMS.txt"

rm -f "$ZIP_PATH" "$DMG_PATH" "$MANIFEST_PATH" "$SHA_FILE"

echo "==> Creating ZIP for in-app auto-update ($ZIP_NAME)..."
ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$ZIP_PATH"

run_hdiutil_with_retry() {
  local label="$1"
  shift
  local attempt=1
  local max_attempts=5
  while true; do
    if "$@"; then
      return 0
    fi
    if [ "$attempt" -ge "$max_attempts" ]; then
      echo "ERROR: ${label} failed after ${max_attempts} attempts." >&2
      return 1
    fi
    local delay=$((attempt * 2))
    echo "WARN: ${label} failed (attempt ${attempt}/${max_attempts}), retrying in ${delay}s..." >&2
    sleep "$delay"
    attempt=$((attempt + 1))
  done
}

echo "==> Creating DMG installer ($DMG_NAME)..."
ditto "$APP_BUNDLE" "$STAGE_DMG_DIR/${APP_NAME}.app"
ln -s /Applications "$STAGE_DMG_DIR/Applications"
run_hdiutil_with_retry "hdiutil create" \
  hdiutil create \
  -volname "${APP_NAME} ${VERSION}" \
  -srcfolder "$STAGE_DMG_DIR" \
  -ov \
  -format UDZO \
  "$DMG_PATH"
sync
sleep 2
run_hdiutil_with_retry "hdiutil verify" hdiutil verify "$DMG_PATH"

ZIP_SHA256="$(shasum -a 256 "$ZIP_PATH" | awk '{print $1}')"
DMG_SHA256="$(shasum -a 256 "$DMG_PATH" | awk '{print $1}')"
ZIP_BYTES="$(stat -f%z "$ZIP_PATH")"
PUBLISHED_AT="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
MIN_MACOS="$(read_xcconfig_val MACOSX_DEPLOYMENT_TARGET)"

cat > "$SHA_FILE" <<EOF
${DMG_SHA256}  ${DMG_NAME}
${ZIP_SHA256}  ${ZIP_NAME}
EOF

python3 - <<PY
import json

manifest = {
    "schemaVersion": 1,
    "appName": "${APP_NAME}",
    "bundleIdentifier": "${HOST_BUNDLE_ID}",
    "version": "${VERSION}",
    "build": int("${BUILD_NUM}"),
    "tag": "${TAG}",
    "publishedAt": "${PUBLISHED_AT}",
    "minimumMacOS": "${MIN_MACOS}",
    "releaseNotes": """${RELEASE_NOTES}""",
    "releaseUrl": "https://github.com/${REPO_SLUG}/releases/tag/${TAG}",
    "assets": {
        "universal": {
            "zipUrl": "https://github.com/${REPO_SLUG}/releases/download/${TAG}/${ZIP_NAME}",
            "dmgUrl": "https://github.com/${REPO_SLUG}/releases/download/${TAG}/${DMG_NAME}",
            "sha256": "${ZIP_SHA256}",
            "sizeBytes": int("${ZIP_BYTES}")
        }
    }
}

with open("${MANIFEST_PATH}", "w", encoding="utf-8") as f:
    json.dump(manifest, f, ensure_ascii=False, indent=2)
    f.write("\n")
PY

rm -rf "$STAGE_DMG_DIR" "$DERIVED_DATA"

echo "==> Packaging complete:"
ls -lh "$OUT_DIR"
cat "$SHA_FILE"
