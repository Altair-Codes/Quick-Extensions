import Foundation

public struct MenuStrings: Sendable {
    public let openWithAppGroup: String
    public let newFileGroup: String
    public let newFilePrefix: String
    public let moveToGroup: String
    public let copyToGroup: String
    public let favoritesGroup: String
    public let folderIconGroup: String
    public let resetFolderIcon: String
    public let convertImageGroup: String
    public let convertToPrefix: String
    public let convertImagePrefix: String
    public let quickZipGroup: String
    public let quickZipCompressHere: String
    public let quickZipCompressToFolder: String
    public let quickZipCompressCustom: String
    public let quickZipExtractHere: String
    public let quickZipExtractToSubfolder: String
    public let quickZipExtractToFolder: String
    public let quickZipBrowse: String
    public let quickZipNotInstalled: String
    public let quickNoteOpen: String
    public let toolboxGroup: String
    public let openSettings: String
    public let infoNamePrefix: String
    public let infoSizeFolder: String
    public let infoSizePrefix: String
    public let infoModifiedPrefix: String
    public let infoPermsPrefix: String
    public let infoPathPrefix: String
    public let infoClickToCopySuffix: String
    public let infoFullDetails: String
    public let pasteMoveVerb: String
    public let pasteCountUnit: String
    public let pasteHereSuffix: String
    public let pasteIntoFolderSuffix: String
    public let pasteIntoCurrentDirSuffix: String

    public func pasteMoveTitle(count: Int, location: PasteLocation) -> String {
        let suffix: String
        switch location {
        case .here: suffix = pasteHereSuffix
        case .intoFolder: suffix = pasteIntoFolderSuffix
        case .intoCurrentDir: suffix = pasteIntoCurrentDirSuffix
        }
        return "\(pasteMoveVerb) \(count)\(pasteCountUnit)\(suffix)"
    }

    public enum PasteLocation {
        case here
        case intoFolder
        case intoCurrentDir
    }
}

public enum FrostClickLocalization {
    public static func brandName(for preference: LocalePreference = .zhHans) -> String {
        switch preference {
        case .en:
            return "QuickExtensions"
        case .zhHans, .unknown:
            return "快捷扩展"
        }
    }

    public static func currentSystemPreference() -> LocalePreference {
        let preferred = Locale.preferredLanguages.first?.lowercased() ?? "zh-hans"
        return preferred.hasPrefix("en") ? .en : .zhHans
    }

    public static func menuStrings(for preference: LocalePreference) -> MenuStrings {
        switch preference {
        case .en:
            return MenuStrings(
                openWithAppGroup: "Open With App",
                newFileGroup: "New File",
                newFilePrefix: "New ",
                moveToGroup: "Move to…",
                copyToGroup: "Copy to…",
                favoritesGroup: "Favorites",
                folderIconGroup: "Folder Icon",
                resetFolderIcon: "Reset Default Icon",
                convertImageGroup: "Convert Image",
                convertToPrefix: "Convert to ",
                convertImagePrefix: "Convert Image to ",
                quickZipGroup: "QuickZip",
                quickZipCompressHere: "Compress Here",
                quickZipCompressToFolder: "Compress to Folder…",
                quickZipCompressCustom: "Custom Compress (Password / Split)…",
                quickZipExtractHere: "Extract Here",
                quickZipExtractToSubfolder: "Extract to Folder",
                quickZipExtractToFolder: "Extract to Other Folder…",
                quickZipBrowse: "Browse in QuickZip",
                quickZipNotInstalled: "QuickZip (Not Installed · Download…)",
                quickNoteOpen: "Open in QuickNote",
                toolboxGroup: "File Toolbox",
                openSettings: "Open QuickExtensions Settings…",
                infoNamePrefix: "Name: ",
                infoSizeFolder: "Size: Folder (Click below for stats)",
                infoSizePrefix: "Size: ",
                infoModifiedPrefix: "Modified: ",
                infoPermsPrefix: "Permissions: ",
                infoPathPrefix: "Path: ",
                infoClickToCopySuffix: " (Copy)",
                infoFullDetails: "Full Info & MD5 / SHA-256…",
                pasteMoveVerb: "Paste & Move",
                pasteCountUnit: " Cut Item(s)",
                pasteHereSuffix: " Here",
                pasteIntoFolderSuffix: " into Folder",
                pasteIntoCurrentDirSuffix: " into Current Directory"
            )
        case .zhHans, .unknown:
            return MenuStrings(
                openWithAppGroup: "进入 App",
                newFileGroup: "新建文件",
                newFilePrefix: "新建 ",
                moveToGroup: "移动文件到…",
                copyToGroup: "复制文件到…",
                favoritesGroup: "常用目录",
                folderIconGroup: "文件（夹）图标",
                resetFolderIcon: "恢复默认图标",
                convertImageGroup: "图片格式转换",
                convertToPrefix: "转换为 ",
                convertImagePrefix: "图片转换为 ",
                quickZipGroup: "快捷压缩",
                quickZipCompressHere: "压缩到此文件夹",
                quickZipCompressToFolder: "压缩到其他文件夹…",
                quickZipCompressCustom: "自定义压缩（密码 / 分卷）…",
                quickZipExtractHere: "解压到当前文件夹",
                quickZipExtractToSubfolder: "解压到同名文件夹",
                quickZipExtractToFolder: "解压到其他文件夹…",
                quickZipBrowse: "在快捷压缩中浏览",
                quickZipNotInstalled: "快捷压缩（未安装 · 点击获取）",
                quickNoteOpen: "用快捷笔记打开",
                toolboxGroup: "文件（夹）工具箱",
                openSettings: "打开快捷扩展设置…",
                infoNamePrefix: "名称：",
                infoSizeFolder: "大小：文件夹（点击下方统计详情）",
                infoSizePrefix: "大小：",
                infoModifiedPrefix: "修改：",
                infoPermsPrefix: "权限：",
                infoPathPrefix: "路径：",
                infoClickToCopySuffix: "（点击拷贝）",
                infoFullDetails: "查看完整详情与 MD5 / SHA-256…",
                pasteMoveVerb: "粘贴移动",
                pasteCountUnit: " 个剪切项目",
                pasteHereSuffix: "到此处",
                pasteIntoFolderSuffix: "到此文件夹",
                pasteIntoCurrentDirSuffix: "到当前目录"
            )
        }
    }

    public static func localizedMessage(for error: FrostClickErrorDTO, preference: LocalePreference = currentSystemPreference()) -> String {
        let base = preference == .en ? error.messageEn : error.messageZh
        let recovery = preference == .en ? error.recoveryEn : error.recoveryZh
        if recovery.isEmpty {
            return base
        }
        return "\(base) \(recovery)"
    }
}
