#!/usr/bin/env bash
set -euo pipefail

export PATH="$HOME/.cargo/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CONFIG_NAME="${CONFIGURATION:-Debug}"
ARCH_LIST="${ARCHS:-arm64}"

CARGO_PROFILE_FLAG=""
CARGO_SUBDIR="debug"
if [ "$CONFIG_NAME" = "Release" ]; then
  CARGO_PROFILE_FLAG="--release"
  CARGO_SUBDIR="release"
fi

OUT_DIR="$REPO_ROOT/target/xcode/$CONFIG_NAME"
mkdir -p "$OUT_DIR"

LIB_INPUTS=()
for arch in $ARCH_LIST; do
  case "$arch" in
    arm64|arm64e)
      RUST_TARGET="aarch64-apple-darwin"
      ;;
    x86_64)
      RUST_TARGET="x86_64-apple-darwin"
      ;;
    *)
      echo "Unsupported macOS arch: $arch" >&2
      exit 1
      ;;
  esac

  echo "Building frostclick-ffi ($CONFIG_NAME) for $RUST_TARGET..."
  cargo build --manifest-path "$REPO_ROOT/Cargo.toml" -p frostclick-ffi --target "$RUST_TARGET" $CARGO_PROFILE_FLAG --locked
  LIB_INPUTS+=("$REPO_ROOT/target/$RUST_TARGET/$CARGO_SUBDIR/libfrostclick_ffi.a")
done

DEST_LIB="$OUT_DIR/libfrostclick_ffi.a"
if [ "${#LIB_INPUTS[@]}" -eq 1 ]; then
  cp -f "${LIB_INPUTS[0]}" "$DEST_LIB"
else
  lipo -create "${LIB_INPUTS[@]}" -output "$DEST_LIB"
fi

echo "Prepared static library at $DEST_LIB"
