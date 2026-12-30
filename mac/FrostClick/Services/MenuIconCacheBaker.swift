import AppKit
import Foundation
import UniformTypeIdentifiers

/// Host-only service that pre-renders lightweight 32x32 PNG (`16x16 pt @2x`) menu icons into
/// `menu-icons/` so the Finder Sync extension never invokes `NSWorkspace.shared.icon` or `IconServices`.
enum MenuIconCacheBaker {
    private static let bakeQueue = DispatchQueue(
        label: "com.altair.quickextensions.menu-icon-baker",
        qos: .utility
    )

    static func bakeAllAsync(
        for settings: FrostClickSettings,
        store: SharedContainerStore,
        force: Bool = false
    ) {
        bakeQueue.async {
            bakeAllSync(for: settings, store: store, force: force)
        }
    }

    static func bakeAllSync(
        for settings: FrostClickSettings,
        store: SharedContainerStore,
        force: Bool = false
    ) {
        guard let dir = try? store.menuIconsDirectoryURL() else { return }
        let fm = FileManager.default
        let home = SharedContainerStore.realUserHomeURL()

        // 1. Brand & standard menu SF Symbols
        for spec in MenuSymbolSpec.allStandardSymbols {
            let filename = (spec == .brand) ? MenuIconCacheKey.brandKey : spec.cacheFilename
            writeIfNeeded(filename: filename, in: dir, force: force) {
                let sym = FolderIconRenderer.menuSymbolIcon(
                    spec.name,
                    tint: FolderIconRenderer.colorFromHex(spec.tintHex),
                    size: 16
                )
                return FolderIconRenderer.pngData32x32(from: sym)
            }
        }

        // 2. Enabled OpenApp entries
        for action in settings.toolbox.items where action.kind == .openApp {
            guard let appPath = action.appPath, fm.fileExists(atPath: appPath) else { continue }
            let key = MenuIconCacheKey.appKey(forPath: appPath)
            writeIfNeeded(filename: key, in: dir, force: force) {
                let img = NSWorkspace.shared.icon(forFile: appPath)
                return FolderIconRenderer.pngData32x32(from: img)
            }
        }

        // 3. New file templates
        for tpl in settings.newFile.templates where tpl.kind != .customPrompt {
            let key = MenuIconCacheKey.templateKey(for: tpl)
            writeIfNeeded(filename: key, in: dir, force: force) {
                let suffix = tpl.suffix.trimmingCharacters(in: .whitespacesAndNewlines)
                let icon: NSImage
                if !suffix.isEmpty, let utType = UTType(filenameExtension: suffix) {
                    icon = NSWorkspace.shared.icon(for: utType)
                } else {
                    icon = NSWorkspace.shared.icon(for: .plainText)
                }
                return FolderIconRenderer.pngData32x32(from: icon)
            }
        }

        // 4. Default folder + Send To & Favorite folder icons
        writeIfNeeded(filename: MenuIconCacheKey.defaultFolderKey, in: dir, force: force) {
            FolderIconRenderer.pngData32x32(from: NSWorkspace.shared.icon(for: .folder))
        }

        let folderShortcuts = settings.sendTo.destinations + settings.favorites.items
        for shortcut in folderShortcuts {
            let path = shortcut.resolvedURL(homeDirectory: home).path
            let key = MenuIconCacheKey.folderKey(forPath: path)
            writeIfNeeded(filename: key, in: dir, force: force) {
                let icon = fm.fileExists(atPath: path)
                    ? NSWorkspace.shared.icon(forFile: path)
                    : NSWorkspace.shared.icon(for: .folder)
                return FolderIconRenderer.pngData32x32(from: icon)
            }
        }

        // 5. Built-in 18 folder icon presets
        for preset in FolderIconPreset.builtInPresets {
            let key = MenuIconCacheKey.presetKey(forId: preset.id)
            writeIfNeeded(filename: key, in: dir, force: force) {
                let icon = FolderIconRenderer.renderFolderPresetIcon(preset, size: 32)
                return FolderIconRenderer.pngData32x32(from: icon)
            }
        }

        // 6. Custom folder icons (512px source -> 32px menu thumbnail)
        if let iconsDir = try? store.iconsDirectoryURL() {
            for custom in settings.folderIcons.customIcons {
                let key = MenuIconCacheKey.customIconKey(forId: custom.id)
                let srcURL = iconsDir.appendingPathComponent(custom.relativePath)
                writeIfNeeded(filename: key, in: dir, force: force) {
                    guard let loaded = NSImage(contentsOf: srcURL) else { return nil }
                    return FolderIconRenderer.pngData32x32(from: loaded)
                }
            }
        }
    }

    private static func writeIfNeeded(
        filename: String,
        in directory: URL,
        force: Bool,
        produce: () -> Data?
    ) {
        let dest = directory.appendingPathComponent(filename, isDirectory: false)
        if !force, FileManager.default.fileExists(atPath: dest.path) {
            return
        }
        autoreleasepool {
            guard let data = produce() else { return }
            let tmp = directory.appendingPathComponent(".\(filename).tmp-\(UUID().uuidString)")
            do {
                try data.write(to: tmp, options: [.atomic])
                if FileManager.default.fileExists(atPath: dest.path) {
                    _ = try? FileManager.default.replaceItemAt(dest, withItemAt: tmp, backupItemName: nil, options: [])
                } else {
                    try FileManager.default.moveItem(at: tmp, to: dest)
                }
            } catch {
                try? FileManager.default.removeItem(at: tmp)
            }
        }
    }
}
