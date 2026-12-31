import Foundation

/// Pure Foundation icon cache key builder shared between the host baker and the Finder Sync extension.
/// Kept free of AppKit / IconServices so the extension never links icon rendering frameworks needlessly.
public enum MenuIconCacheKey {
    public static let brandKey = "brand_frostclick.png"
    public static let defaultFolderKey = "folder_default.png"

    public static func appKey(forPath path: String) -> String {
        "app_\(fnv1a64Hex(path)).png"
    }

    public static func templateKey(for item: NewFileTemplateItem) -> String {
        if item.kind == .customPrompt {
            return "tpl_custom.png"
        }
        let clean = sanitizeASCII(item.suffix.lowercased())
        return clean.isEmpty ? "tpl_plain.png" : "tpl_\(clean).png"
    }

    public static func folderKey(forPath path: String) -> String {
        "folder_\(fnv1a64Hex(path)).png"
    }

    public static func presetKey(forId id: String) -> String {
        "preset_\(sanitizeASCII(id)).png"
    }

    public static func customIconKey(forId id: String) -> String {
        "custom_\(sanitizeASCII(id)).png"
    }

    public static func symbolKey(name: String, tintHex: String) -> String {
        "sym_\(fnv1a64Hex("\(name)|\(tintHex.uppercased())")).png"
    }

    public static func sanitizeASCII(_ raw: String) -> String {
        var result = ""
        result.reserveCapacity(raw.count)
        for scalar in raw.unicodeScalars {
            let v = scalar.value
            let isAlnum = (v >= 48 && v <= 57) || (v >= 65 && v <= 90) || (v >= 97 && v <= 122)
            if isAlnum || scalar == "_" || scalar == "-" {
                result.unicodeScalars.append(scalar)
            } else {
                result.append("_")
            }
        }
        return result
    }

    public static func fnv1a64Hex(_ input: String) -> String {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in input.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01b3
        }
        return String(format: "%016llx", hash)
    }
}

public struct MenuSymbolSpec: Hashable, Sendable {
    public let name: String
    public let tintHex: String

    public init(_ name: String, tintHex: String) {
        self.name = name
        self.tintHex = tintHex
    }

    public var cacheFilename: String {
        MenuIconCacheKey.symbolKey(name: name, tintHex: tintHex)
    }

    public static let brand = MenuSymbolSpec("cursorarrow.click.2", tintHex: "#0EA5E9")
    public static let terminalFallback = MenuSymbolSpec("terminal.fill", tintHex: "#1E293B")
    public static let customPrompt = MenuSymbolSpec("doc.badge.plus", tintHex: "#007AFF")
    public static let openAppGroup = MenuSymbolSpec("app.badge.fill", tintHex: "#007AFF")
    public static let newFileGroup = MenuSymbolSpec("doc.badge.plus", tintHex: "#34C759")
    public static let moveToGroup = MenuSymbolSpec("arrow.right.doc.on.clipboard", tintHex: "#007AFF")
    public static let copyToGroup = MenuSymbolSpec("doc.on.doc.fill", tintHex: "#32ADE6")
    public static let favoritesGroup = MenuSymbolSpec("heart.circle.fill", tintHex: "#FF2D55")
    public static let folderIconGroup = MenuSymbolSpec("folder.badge.gearshape", tintHex: "#FF9500")
    public static let resetFolderIcon = MenuSymbolSpec("arrow.uturn.backward.circle", tintHex: "#8E8E93")
    public static let convertImageGroup = MenuSymbolSpec("photo.badge.arrow.down", tintHex: "#30B0C7")
    public static let quickZipGroup = MenuSymbolSpec("archivebox.fill", tintHex: "#007AFF")
    public static let quickZipCompress = MenuSymbolSpec("doc.zipper", tintHex: "#007AFF")
    public static let quickZipExtract = MenuSymbolSpec("arrow.up.bin.fill", tintHex: "#34C759")
    public static let quickZipBrowse = MenuSymbolSpec("eye.fill", tintHex: "#0EA5E9")
    public static let quickZipDownload = MenuSymbolSpec("arrow.down.circle.fill", tintHex: "#FF9500")
    public static let quickNoteOpen = MenuSymbolSpec("square.and.pencil", tintHex: "#007AFF")
    public static let toolboxGroup = MenuSymbolSpec("square.grid.2x2.fill", tintHex: "#AF52DE")
    public static let pasteCut = MenuSymbolSpec("doc.on.clipboard.fill", tintHex: "#FF9500")
    public static let openSettings = MenuSymbolSpec("gearshape.fill", tintHex: "#007AFF")
    public static let infoDetail = MenuSymbolSpec("info.circle.fill", tintHex: "#007AFF")
    public static let infoCopyField = MenuSymbolSpec("doc.on.doc", tintHex: "#64748B")

    public static func forToolboxKind(_ kind: ToolboxActionKind) -> MenuSymbolSpec {
        switch kind {
        case .openApp: return MenuSymbolSpec("app.dashed", tintHex: "#007AFF")
        case .quickNoteEditor: return .quickNoteOpen
        case .quickZipArchive: return .quickZipGroup
        case .copyPath: return MenuSymbolSpec("link", tintHex: "#30B0C7")
        case .copyFilename: return MenuSymbolSpec("doc.on.clipboard", tintHex: "#007AFF")
        case .addFavorite: return MenuSymbolSpec("heart.fill", tintHex: "#FF2D55")
        case .fileInfo: return MenuSymbolSpec("info.circle.fill", tintHex: "#007AFF")
        case .newFolderWithSelection: return MenuSymbolSpec("folder.badge.plus", tintHex: "#007AFF")
        case .cutFiles: return MenuSymbolSpec("scissors", tintHex: "#FF9500")
        case .dissolveFolder: return MenuSymbolSpec("folder.badge.minus", tintHex: "#5856D6")
        case .airDrop: return MenuSymbolSpec("dot.radiowaves.left.and.right", tintHex: "#007AFF")
        case .sendAliasToDesktop: return MenuSymbolSpec("arrowshape.turn.up.right.fill", tintHex: "#32ADE6")
        case .setWallpaper: return MenuSymbolSpec("photo.fill", tintHex: "#AF52DE")
        case .printFile: return MenuSymbolSpec("printer.fill", tintHex: "#8E8E93")
        case .convertImage: return MenuSymbolSpec("photo.badge.arrow.down", tintHex: "#30B0C7")
        case .grantWritePermission: return MenuSymbolSpec("lock.open.fill", tintHex: "#FFCC00")
        case .toggleHidden: return MenuSymbolSpec("eye.slash.fill", tintHex: "#8E8E93")
        case .permanentDelete: return MenuSymbolSpec("trash.fill", tintHex: "#FF3B30")
        }
    }

    public static let allStandardSymbols: [MenuSymbolSpec] = {
        var specs: [MenuSymbolSpec] = [
            .brand, .terminalFallback, .customPrompt, .openAppGroup,
            .newFileGroup, .moveToGroup, .copyToGroup, .favoritesGroup,
            .folderIconGroup, .resetFolderIcon, .convertImageGroup,
            .quickZipGroup, .quickZipCompress, .quickZipExtract, .quickZipBrowse, .quickZipDownload,
            .quickNoteOpen,
            .toolboxGroup, .pasteCut, .openSettings, .infoDetail, .infoCopyField,
        ]
        let allKinds: [ToolboxActionKind] = [
            .openApp, .quickNoteEditor, .quickZipArchive, .copyPath, .copyFilename, .addFavorite, .fileInfo,
            .newFolderWithSelection, .cutFiles, .dissolveFolder, .airDrop,
            .sendAliasToDesktop, .setWallpaper, .printFile, .convertImage,
            .grantWritePermission, .toggleHidden, .permanentDelete,
        ]
        specs.append(contentsOf: allKinds.map { forToolboxKind($0) })
        return Array(Set(specs))
    }()
}
