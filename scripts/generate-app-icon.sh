#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -lt 1 ]; then
  echo "Usage: $0 <source-artwork> [appiconset-dir]" >&2
  exit 1
fi

SRC_IMG="$1"
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ICONSET_DIR="${2:-$REPO_ROOT/mac/FrostClick/Assets.xcassets/AppIcon.appiconset}"

if [ ! -f "$SRC_IMG" ]; then
  echo "Source icon not found: $SRC_IMG" >&2
  exit 1
fi

mkdir -p "$ICONSET_DIR"
SQUIRCLE_1024="$ICONSET_DIR/icon_512x512@2x.png"

/usr/bin/swift - "$SRC_IMG" "$SQUIRCLE_1024" <<'SWIFT'
import AppKit
import CoreGraphics
import Foundation

let args = CommandLine.arguments
guard args.count >= 3 else { exit(1) }
let srcPath = args[1]
let dstPath = args[2]

guard let srcImage = NSImage(contentsOfFile: srcPath),
      let cgSource = srcImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    fputs("Failed to load source image\n", stderr)
    exit(1)
}

let canvasSize: CGFloat = 1024
let tileInset: CGFloat = 100
let tileRect = CGRect(
    x: tileInset,
    y: tileInset,
    width: canvasSize - tileInset * 2,
    height: canvasSize - tileInset * 2
)
let cornerRadius: CGFloat = 186

guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
      let ctx = CGContext(
        data: nil,
        width: Int(canvasSize),
        height: Int(canvasSize),
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
      ) else {
    fputs("Failed to create CGContext\n", stderr)
    exit(1)
}

ctx.clear(CGRect(x: 0, y: 0, width: canvasSize, height: canvasSize))

let squirclePath = CGPath(
    roundedRect: tileRect,
    cornerWidth: cornerRadius,
    cornerHeight: cornerRadius,
    transform: nil
)

// Soft ambient drop shadow on transparent canvas
ctx.saveGState()
ctx.setShadow(
    offset: CGSize(width: 0, height: -18),
    blur: 36,
    color: CGColor(srgbRed: 0.01, green: 0.42, blue: 0.72, alpha: 0.28)
)
ctx.setFillColor(CGColor(srgbRed: 0.85, green: 0.96, blue: 1.0, alpha: 1.0))
ctx.addPath(squirclePath)
ctx.fillPath()
ctx.restoreGState()

// Clip to continuous squircle and draw full-bleed source artwork
ctx.saveGState()
ctx.addPath(squirclePath)
ctx.clip()

let srcW = CGFloat(cgSource.width)
let srcH = CGFloat(cgSource.height)
let side = min(srcW, srcH)
let cropRect = CGRect(
    x: (srcW - side) * 0.5,
    y: (srcH - side) * 0.5,
    width: side,
    height: side
)
if let cropped = cgSource.cropping(to: cropRect) {
    ctx.draw(cropped, in: tileRect)
}

// Top specular glass highlight
let highlightColors = [
    CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.36),
    CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.0)
] as CFArray
if let grad = CGGradient(colorsSpace: colorSpace, colors: highlightColors, locations: [0.0, 0.55]) {
    ctx.drawLinearGradient(
        grad,
        start: CGPoint(x: tileRect.midX, y: tileRect.maxY),
        end: CGPoint(x: tileRect.midX, y: tileRect.midY),
        options: []
    )
}
ctx.restoreGState()

// Crisp liquid-glass inner rim highlight
ctx.saveGState()
ctx.addPath(squirclePath)
ctx.setStrokeColor(CGColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.62))
ctx.setLineWidth(4.0)
ctx.strokePath()
ctx.restoreGState()

guard let outImage = ctx.makeImage() else { exit(1) }
let rep = NSBitmapImageRep(cgImage: outImage)
guard let pngData = rep.representation(using: .png, properties: [:]) else { exit(1) }
try pngData.write(to: URL(fileURLWithPath: dstPath))
SWIFT

generate_icon() {
  local px="$1"
  local filename="$2"
  sips -z "$px" "$px" "$SQUIRCLE_1024" --out "$ICONSET_DIR/$filename" >/dev/null
}

generate_icon 16   "icon_16x16.png"
generate_icon 32   "icon_16x16@2x.png"
generate_icon 32   "icon_32x32.png"
generate_icon 64   "icon_32x32@2x.png"
generate_icon 128  "icon_128x128.png"
generate_icon 256  "icon_128x128@2x.png"
generate_icon 256  "icon_256x256.png"
generate_icon 512  "icon_256x256@2x.png"
generate_icon 512  "icon_512x512.png"

cat > "$ICONSET_DIR/Contents.json" <<'JSON'
{
  "images" : [
    { "filename" : "icon_16x16.png", "idiom" : "mac", "scale" : "1x", "size" : "16x16" },
    { "filename" : "icon_16x16@2x.png", "idiom" : "mac", "scale" : "2x", "size" : "16x16" },
    { "filename" : "icon_32x32.png", "idiom" : "mac", "scale" : "1x", "size" : "32x32" },
    { "filename" : "icon_32x32@2x.png", "idiom" : "mac", "scale" : "2x", "size" : "32x32" },
    { "filename" : "icon_128x128.png", "idiom" : "mac", "scale" : "1x", "size" : "128x128" },
    { "filename" : "icon_128x128@2x.png", "idiom" : "mac", "scale" : "2x", "size" : "128x128" },
    { "filename" : "icon_256x256.png", "idiom" : "mac", "scale" : "1x", "size" : "256x256" },
    { "filename" : "icon_256x256@2x.png", "idiom" : "mac", "scale" : "2x", "size" : "256x256" },
    { "filename" : "icon_512x512.png", "idiom" : "mac", "scale" : "1x", "size" : "512x512" },
    { "filename" : "icon_512x512@2x.png", "idiom" : "mac", "scale" : "2x", "size" : "512x512" }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
JSON

echo "Generated transparent squircle AppIcon set at $ICONSET_DIR"
