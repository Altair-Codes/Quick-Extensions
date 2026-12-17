import AppKit
import Foundation

/// Ultra-lightweight menu icon loader for the Finder Sync extension.
/// Reads pre-baked 32x32 (`16x16 pt @2x`) PNGs from `menu-icons/` and strictly avoids
/// `NSWorkspace.shared.icon` / `IconServices` / `drawingHandler` so extension footprint stays < 20 MB.
final class ExtensionMenuIconLoader {
    private let cache: NSCache<NSString, NSImage> = {
        let c = NSCache<NSString, NSImage>()
        c.countLimit = 64
        c.totalCostLimit = 512 * 1024
        return c
    }()

    func clearCache() {
        cache.removeAllObjects()
    }

    func loadBakedPNG(named filename: String, from menuIconsDir: URL?) -> NSImage? {
        let cacheKey = "png:\(filename)" as NSString
        if let cached = cache.object(forKey: cacheKey) {
            return cached
        }
        guard let dir = menuIconsDir else { return nil }
        let fileURL = dir.appendingPathComponent(filename, isDirectory: false)
        guard let data = try? Data(contentsOf: fileURL, options: .mappedIfSafe),
              let rep = NSBitmapImageRep(data: data) else {
            return nil
        }
        let targetSize = NSSize(width: 16, height: 16)
        rep.size = targetSize
        let image = NSImage(size: targetSize)
        image.addRepresentation(rep)
        let cost = max(1024, rep.pixelsWide * rep.pixelsHigh * 4)
        cache.setObject(image, forKey: cacheKey, cost: cost)
        return image
    }

    func symbolIcon(_ spec: MenuSymbolSpec, from menuIconsDir: URL?) -> NSImage {
        let filename = (spec == .brand) ? MenuIconCacheKey.brandKey : spec.cacheFilename
        if let baked = loadBakedPNG(named: filename, from: menuIconsDir) {
            return baked
        }
        return lightweightFallbackSymbol(spec.name, tintHex: spec.tintHex)
    }

    func icon(forToolbox item: ToolboxActionItem, from menuIconsDir: URL?) -> NSImage {
        if item.kind == .openApp, let appPath = item.appPath {
            let filename = MenuIconCacheKey.appKey(forPath: appPath)
            if let baked = loadBakedPNG(named: filename, from: menuIconsDir) {
                return baked
            }
            return symbolIcon(.forToolboxKind(.openApp), from: menuIconsDir)
        }
        return symbolIcon(.forToolboxKind(item.kind), from: menuIconsDir)
    }

    func icon(forTemplate item: NewFileTemplateItem, from menuIconsDir: URL?) -> NSImage {
        if item.kind == .customPrompt {
            return symbolIcon(.customPrompt, from: menuIconsDir)
        }
        let filename = MenuIconCacheKey.templateKey(for: item)
        if let baked = loadBakedPNG(named: filename, from: menuIconsDir) {
            return baked
        }
        return lightweightFallbackSymbol("doc.text", tintHex: "#0284C7")
    }

    func icon(forFolderPath path: String, from menuIconsDir: URL?) -> NSImage {
        let filename = MenuIconCacheKey.folderKey(forPath: path)
        if let baked = loadBakedPNG(named: filename, from: menuIconsDir) {
            return baked
        }
        if let defaultBaked = loadBakedPNG(named: MenuIconCacheKey.defaultFolderKey, from: menuIconsDir) {
            return defaultBaked
        }
        return lightweightFallbackSymbol("folder.fill", tintHex: "#0EA5E9")
    }

    func icon(forPreset preset: FolderIconPreset, from menuIconsDir: URL?) -> NSImage {
        let filename = MenuIconCacheKey.presetKey(forId: preset.id)
        if let baked = loadBakedPNG(named: filename, from: menuIconsDir) {
            return baked
        }
        return lightweightFallbackSymbol(preset.symbolName, tintHex: preset.tintHex)
    }

    func icon(forCustomIconId id: String, from menuIconsDir: URL?) -> NSImage? {
        let filename = MenuIconCacheKey.customIconKey(forId: id)
        if let baked = loadBakedPNG(named: filename, from: menuIconsDir) {
            return baked
        }
        return lightweightFallbackSymbol("photo.fill", tintHex: "#0284C7")
    }

    private func lightweightFallbackSymbol(_ symbolName: String, tintHex: String) -> NSImage {
        let cacheKey = "symfb:\(symbolName):\(tintHex)" as NSString
        if let cached = cache.object(forKey: cacheKey) {
            return cached
        }
        let color = nsColorFromHex(tintHex)
        let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium)
            .applying(NSImage.SymbolConfiguration(hierarchicalColor: color))
        let base = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)
            ?? NSImage(named: NSImage.actionTemplateName)
            ?? NSImage(size: NSSize(width: 16, height: 16))
        let configured = base.withSymbolConfiguration(config) ?? base
        configured.size = NSSize(width: 16, height: 16)
        cache.setObject(configured, forKey: cacheKey, cost: 2048)
        return configured
    }

    private func nsColorFromHex(_ hex: String) -> NSColor {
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
}
