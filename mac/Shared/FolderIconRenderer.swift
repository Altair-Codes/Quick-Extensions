import AppKit
import Foundation
import UniformTypeIdentifiers

/// App-Extension safe, NSCache-backed icon renderer using modern drawingHandler (zero lockFocus overhead).
/// Never references NSApplication.shared.
public enum FolderIconRenderer {
    private static let cache: NSCache<NSString, NSImage> = {
        let c = NSCache<NSString, NSImage>()
        c.countLimit = 256
        return c
    }()

    public static func colorFromHex(_ hex: String) -> NSColor {
        var cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") {
            cleaned.removeFirst()
        }
        guard cleaned.count == 6, let val = UInt64(cleaned, radix: 16) else {
            return .systemCyan
        }
        let r = CGFloat((val >> 16) & 0xff) / 255.0
        let g = CGFloat((val >> 8) & 0xff) / 255.0
        let b = CGFloat(val & 0xff) / 255.0
        return NSColor(srgbRed: r, green: g, blue: b, alpha: 1.0)
    }

    public static func renderFolderPresetIcon(_ preset: FolderIconPreset, size: CGFloat = 256) -> NSImage {
        let key = "preset:\(preset.id):\(Int(size))" as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }

        let baseFolder = NSWorkspace.shared.icon(for: .folder)
        let targetSize = NSSize(width: size, height: size)
        let accent = colorFromHex(preset.tintHex)

        let image = NSImage(size: targetSize, flipped: false) { _ in
            baseFolder.draw(in: NSRect(origin: .zero, size: targetSize))

            let badgeDiameter = size * 0.44
            let badgeRect = NSRect(
                x: (size - badgeDiameter) * 0.5,
                y: size * 0.19,
                width: badgeDiameter,
                height: badgeDiameter
            )

            let badgeBg = NSBezierPath(
                roundedRect: badgeRect,
                xRadius: badgeDiameter * 0.28,
                yRadius: badgeDiameter * 0.28
            )
            accent.withAlphaComponent(0.92).setFill()
            badgeBg.fill()

            NSColor.white.withAlphaComponent(0.45).setStroke()
            badgeBg.lineWidth = max(1.0, size * 0.015)
            badgeBg.stroke()

            if let sym = NSImage(systemSymbolName: preset.symbolName, accessibilityDescription: preset.name) {
                let symConfig = NSImage.SymbolConfiguration(pointSize: badgeDiameter * 0.55, weight: .semibold)
                let configured = sym.withSymbolConfiguration(symConfig) ?? sym
                let tinted = drawTintedSymbol(configured, color: .white)
                let symSize = badgeDiameter * 0.62
                let symRect = NSRect(
                    x: badgeRect.midX - symSize * 0.5,
                    y: badgeRect.midY - symSize * 0.5,
                    width: symSize,
                    height: symSize
                )
                tinted.draw(in: symRect, from: .zero, operation: .sourceOver, fraction: 1.0)
            }
            return true
        }

        cache.setObject(image, forKey: key)
        return image
    }

    public static func menuIcon(forFolderPath path: String, size: CGFloat = 16) -> NSImage {
        let key = "folder:\(path):\(Int(size))" as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        let icon = FileManager.default.fileExists(atPath: path)
            ? NSWorkspace.shared.icon(forFile: path)
            : NSWorkspace.shared.icon(for: .folder)
        let out = resized(icon, to: size)
        cache.setObject(out, forKey: key)
        return out
    }

    public static func menuIcon(forTemplate item: NewFileTemplateItem, size: CGFloat = 16) -> NSImage {
        if item.kind == .customPrompt {
            return menuSymbolIcon("doc.badge.plus", tint: .systemBlue, size: size)
        }
        let suffix = item.suffix.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = "tpl:\(suffix):\(Int(size))" as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        let base: NSImage
        if !suffix.isEmpty, let utType = UTType(filenameExtension: suffix) {
            base = NSWorkspace.shared.icon(for: utType)
        } else {
            base = NSWorkspace.shared.icon(for: .plainText)
        }
        let out = resized(base, to: size)
        cache.setObject(out, forKey: key)
        return out
    }

    public static func menuIcon(forToolbox item: ToolboxActionItem, size: CGFloat = 16) -> NSImage {
        if item.kind == .openApp, let appPath = item.appPath {
            let key = "app:\(appPath):\(Int(size))" as NSString
            if let cached = cache.object(forKey: key) {
                return cached
            }
            let out: NSImage
            if FileManager.default.fileExists(atPath: appPath) {
                out = resized(NSWorkspace.shared.icon(forFile: appPath), to: size)
            } else {
                out = menuSymbolIcon(MenuSymbolSpec.terminalFallback.name, tint: colorFromHex(MenuSymbolSpec.terminalFallback.tintHex), size: size)
            }
            cache.setObject(out, forKey: key)
            return out
        }

        let spec = MenuSymbolSpec.forToolboxKind(item.kind)
        return menuSymbolIcon(spec.name, tint: colorFromHex(spec.tintHex), size: size)
    }

    public static func menuSymbolIcon(_ symbolName: String, tint: NSColor, size: CGFloat = 16) -> NSImage {
        let key = "sym:\(symbolName):\(tint.description):\(Int(size))" as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        let base = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)
            ?? NSImage(named: NSImage.actionTemplateName)
            ?? NSImage(size: NSSize(width: size, height: size))
        let config = NSImage.SymbolConfiguration(pointSize: size * 0.85, weight: .medium)
        let configured = base.withSymbolConfiguration(config) ?? base
        let out = resized(drawTintedSymbol(configured, color: tint), to: size)
        cache.setObject(out, forKey: key)
        return out
    }

    public static func resized(_ image: NSImage, to size: CGFloat) -> NSImage {
        autoreleasepool {
            let pixelDim = Int(max(16, (size * 2.0).rounded()))
            guard let rep = rasterizeBitmapRep(from: image, pixelSize: pixelDim, pointSize: size) else {
                let fallback = NSImage(size: NSSize(width: size, height: size))
                return fallback
            }
            let out = NSImage(size: NSSize(width: size, height: size))
            out.addRepresentation(rep)
            return out
        }
    }

    public static func pngData32x32(from image: NSImage) -> Data? {
        autoreleasepool {
            guard let rep = rasterizeBitmapRep(from: image, pixelSize: 32, pointSize: 16) else {
                return nil
            }
            return rep.representation(using: .png, properties: [:])
        }
    }

    private static func rasterizeBitmapRep(from image: NSImage, pixelSize: Int, pointSize: CGFloat) -> NSBitmapImageRep? {
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pixelSize,
            pixelsHigh: pixelSize,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            return nil
        }
        rep.size = NSSize(width: pointSize, height: pointSize)

        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else {
            return nil
        }
        NSGraphicsContext.current = ctx
        ctx.imageInterpolation = .high
        NSColor.clear.set()
        NSRect(x: 0, y: 0, width: pointSize, height: pointSize).fill()
        image.draw(
            in: NSRect(x: 0, y: 0, width: pointSize, height: pointSize),
            from: .zero,
            operation: .sourceOver,
            fraction: 1.0
        )
        ctx.flushGraphics()
        return rep
    }

    private static func drawTintedSymbol(_ image: NSImage, color: NSColor) -> NSImage {
        let size = image.size.width > 0 ? image.size : NSSize(width: 16, height: 16)
        return NSImage(size: size, flipped: false) { rect in
            color.set()
            image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1.0)
            rect.fill(using: .sourceAtop)
            return true
        }
    }
}
