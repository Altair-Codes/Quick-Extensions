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
ARCH_MODE="arm64"
REPO_SLUG="Altair-Codes/Quick-Extensions"
RELEASE_NOTES="Quick-Extensions（快捷扩展）macOS 发行版更新"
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
    --arch)
      ARCH_MODE="$2"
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
  --version <semver>      Override MARKETING_VERSION (default from Base.xcconfig)
  --build <int>           Override CURRENT_PROJECT_VERSION (default from Base.xcconfig)
  --arch <arm64|x86_64|universal>  Target architecture (default: arm64)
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

case "$ARCH_MODE" in
  arm64)
    XCODE_ARCHS="arm64"
    ARCH_KEY="arm64"
    ;;
  x86_64)
    XCODE_ARCHS="x86_64"
    ARCH_KEY="x86_64"
    ;;
  universal)
    XCODE_ARCHS="arm64 x86_64"
    ARCH_KEY="universal"
    ;;
  *)
    echo "Unsupported --arch '$ARCH_MODE'. Use arm64, x86_64, or universal." >&2
    exit 1
    ;;
esac

DERIVED_DATA="$REPO_ROOT/build/ReleaseDerivedData"
STAGE_DMG_DIR="$REPO_ROOT/build/DmgStage"
rm -rf "$DERIVED_DATA" "$STAGE_DMG_DIR"
mkdir -p "$OUT_DIR" "$STAGE_DMG_DIR"

echo "==> Building Quick-Extensions v${VERSION} (${BUILD_NUM}) for ${ARCH_KEY}..."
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

APP_BUNDLE="$DERIVED_DATA/Build/Products/Release/Quick-Extensions.app"
EXT_BUNDLE="$APP_BUNDLE/Contents/PlugIns/QuickExtensionsFinder.appex"

if [ ! -d "$APP_BUNDLE" ] || [ ! -d "$EXT_BUNDLE" ]; then
  echo "Expected Quick-Extensions.app and embedded QuickExtensionsFinder.appex not found." >&2
  exit 1
fi

BUILT_VER="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP_BUNDLE/Contents/Info.plist")"
BUILT_BUILD="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP_BUNDLE/Contents/Info.plist")"
if [ "$BUILT_VER" != "$VERSION" ] || [ "$BUILT_BUILD" != "$BUILD_NUM" ]; then
  echo "Info.plist version mismatch: got $BUILT_VER ($BUILT_BUILD), expected $VERSION ($BUILD_NUM)" >&2
  exit 1
fi

echo "==> Verifying code signature & architectures..."
codesign --verify --deep --strict "$APP_BUNDLE"
lipo -info "$APP_BUNDLE/Contents/MacOS/Quick-Extensions"
lipo -info "$EXT_BUNDLE/Contents/MacOS/QuickExtensionsFinder"

# Sync runnable app copy under dist/Quick-Extensions.app
rm -rf "$REPO_ROOT/dist/Quick-Extensions.app" "$REPO_ROOT/dist/FrostClick.app"
ditto "$APP_BUNDLE" "$REPO_ROOT/dist/Quick-Extensions.app"

TAG="v${VERSION}"
ZIP_NAME="Quick-Extensions-${VERSION}-macos-${ARCH_KEY}.zip"
DMG_NAME="Quick-Extensions-${VERSION}-macos-${ARCH_KEY}.dmg"
ZIP_PATH="$OUT_DIR/$ZIP_NAME"
DMG_PATH="$OUT_DIR/$DMG_NAME"
MANIFEST_PATH="$OUT_DIR/update-manifest.json"
SHA_FILE="$OUT_DIR/SHA256SUMS.txt"

rm -f "$ZIP_PATH" "$DMG_PATH" "$MANIFEST_PATH" "$SHA_FILE"

echo "==> Creating ZIP for in-app auto-update ($ZIP_NAME)..."
ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$ZIP_PATH"

echo "==> Creating DMG installer ($DMG_NAME)..."
ditto "$APP_BUNDLE" "$STAGE_DMG_DIR/Quick-Extensions.app"
ln -s /Applications "$STAGE_DMG_DIR/Applications"
hdiutil create \
  -volname "Quick-Extensions ${VERSION}" \
  -srcfolder "$STAGE_DMG_DIR" \
  -ov \
  -format UDZO \
  "$DMG_PATH"
hdiutil verify "$DMG_PATH"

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
    "appName": "Quick-Extensions",
    "bundleIdentifier": "com.altair.quickextensions",
    "version": "${VERSION}",
    "build": int("${BUILD_NUM}"),
    "tag": "${TAG}",
    "publishedAt": "${PUBLISHED_AT}",
    "minimumMacOS": "${MIN_MACOS}",
    "releaseNotes": """${RELEASE_NOTES}""",
    "releaseUrl": "https://github.com/${REPO_SLUG}/releases/tag/${TAG}",
    "assets": {
        "${ARCH_KEY}": {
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

rm -rf "$STAGE_DMG_DIR"

echo "==> Packaging complete:"
ls -lh "$OUT_DIR"
cat "$SHA_FILE"
