import AppKit
import Foundation
import UniformTypeIdentifiers

/// App-Extension safe icon renderer for Finder menus, settings lists, and folder icon presets.
/// Never references NSApplication.shared.
public enum FolderIconRenderer {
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
        let baseFolder = NSWorkspace.shared.icon(for: .folder)
        let targetSize = NSSize(width: size, height: size)
        let accent = colorFromHex(preset.tintHex)

        let image = NSImage(size: targetSize)
        image.lockFocus()

        baseFolder.draw(in: NSRect(origin: .zero, size: targetSize))

        // Draw tinted circular/rounded emblem over the folder face
        let badgeDiameter = size * 0.44
        let badgeRect = NSRect(
            x: (size - badgeDiameter) * 0.5,
            y: size * 0.19,
            width: badgeDiameter,
            height: badgeDiameter
        )

        let badgeBg = NSBezierPath(roundedRect: badgeRect, xRadius: badgeDiameter * 0.28, yRadius: badgeDiameter * 0.28)
        accent.withAlphaComponent(0.92).setFill()
        badgeBg.fill()

        NSColor.white.withAlphaComponent(0.45).setStroke()
        badgeBg.lineWidth = max(1.0, size * 0.015)
        badgeBg.stroke()

        if let sym = NSImage(systemSymbolName: preset.symbolName, accessibilityDescription: preset.name) {
            let symConfig = NSImage.SymbolConfiguration(pointSize: badgeDiameter * 0.55, weight: .semibold)
            let configured = sym.withSymbolConfiguration(symConfig) ?? sym
            let tinted = tintImage(configured, color: .white)
            let symSize = badgeDiameter * 0.62
            let symRect = NSRect(
                x: badgeRect.midX - symSize * 0.5,
                y: badgeRect.midY - symSize * 0.5,
                width: symSize,
                height: symSize
            )
            tinted.draw(in: symRect, from: .zero, operation: .sourceOver, fraction: 1.0)
        }

        image.unlockFocus()
        return image
    }

    public static func menuIcon(forFolderPath path: String, size: CGFloat = 16) -> NSImage {
        let icon = FileManager.default.fileExists(atPath: path)
            ? NSWorkspace.shared.icon(forFile: path)
            : NSWorkspace.shared.icon(for: .folder)
        return resized(icon, to: size)
    }

    public static func menuIcon(forTemplate item: NewFileTemplateItem, size: CGFloat = 16) -> NSImage {
        if item.kind == .customPrompt {
            return menuSymbolIcon("doc.badge.plus", tint: .systemBlue, size: size)
        }
        let suffix = item.suffix.trimmingCharacters(in: .whitespacesAndNewlines)
        if !suffix.isEmpty, let utType = UTType(filenameExtension: suffix) {
            return resized(NSWorkspace.shared.icon(for: utType), to: size)
        }
        return resized(NSWorkspace.shared.icon(for: .plainText), to: size)
    }

    public static func menuIcon(forToolbox item: ToolboxActionItem, size: CGFloat = 16) -> NSImage {
        if item.kind == .openApp, let appPath = item.appPath {
            if FileManager.default.fileExists(atPath: appPath) {
                return resized(NSWorkspace.shared.icon(forFile: appPath), to: size)
            }
            return menuSymbolIcon("terminal.fill", tint: .labelColor, size: size)
        }

        switch item.kind {
        case .openApp:
            return menuSymbolIcon("app.dashed", tint: .systemBlue, size: size)
        case .copyPath:
            return menuSymbolIcon("link", tint: .systemTeal, size: size)
        case .copyFilename:
            return menuSymbolIcon("doc.on.clipboard", tint: .systemBlue, size: size)
        case .addFavorite:
            return menuSymbolIcon("heart.fill", tint: .systemPink, size: size)
        case .fileInfo:
            return menuSymbolIcon("info.circle.fill", tint: .systemBlue, size: size)
        case .newFolderWithSelection:
            return menuSymbolIcon("folder.badge.plus", tint: .systemBlue, size: size)
        case .cutFiles:
            return menuSymbolIcon("scissors", tint: .systemOrange, size: size)
        case .dissolveFolder:
            return menuSymbolIcon("folder.badge.minus", tint: .systemIndigo, size: size)
        case .airDrop:
            return menuSymbolIcon("dot.radiowaves.left.and.right", tint: .systemBlue, size: size)
        case .sendAliasToDesktop:
            return menuSymbolIcon("arrowshape.turn.up.right.fill", tint: .systemCyan, size: size)
        case .setWallpaper:
            return menuSymbolIcon("photo.fill", tint: .systemPurple, size: size)
        case .printFile:
            return menuSymbolIcon("printer.fill", tint: .systemGray, size: size)
        case .convertImage:
            return menuSymbolIcon("photo.badge.arrow.down", tint: .systemTeal, size: size)
        case .grantWritePermission:
            return menuSymbolIcon("lock.open.fill", tint: .systemYellow, size: size)
        case .toggleHidden:
            return menuSymbolIcon("eye.slash.fill", tint: .systemGray, size: size)
        case .permanentDelete:
            return menuSymbolIcon("trash.fill", tint: .systemRed, size: size)
        }
    }

    public static func menuSymbolIcon(_ symbolName: String, tint: NSColor, size: CGFloat = 16) -> NSImage {
        let base = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)
            ?? NSImage(named: NSImage.actionTemplateName)
            ?? NSImage(size: NSSize(width: size, height: size))
        let config = NSImage.SymbolConfiguration(pointSize: size * 0.85, weight: .medium)
        let configured = base.withSymbolConfiguration(config) ?? base
        return resized(tintImage(configured, color: tint), to: size)
    }

    public static func resized(_ image: NSImage, to size: CGFloat) -> NSImage {
        let copy = (image.copy() as? NSImage) ?? image
        copy.size = NSSize(width: size, height: size)
        return copy
    }

    private static func tintImage(_ image: NSImage, color: NSColor) -> NSImage {
        let size = image.size.width > 0 ? image.size : NSSize(width: 16, height: 16)
        let result = NSImage(size: size)
        result.lockFocus()
        color.set()
        let rect = NSRect(origin: .zero, size: size)
        image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1.0)
        rect.fill(using: .sourceAtop)
        result.unlockFocus()
        return result
    }
}
