import Foundation

public enum ScopeMode: String, Codable, CaseIterable, Sendable {
    case systemAndExternal
    case systemOnly
    case customOnly

    public var displayTitle: String {
        switch self {
        case .systemAndExternal: return "系统磁盘 + 外接磁盘"
        case .systemOnly: return "仅系统磁盘"
        case .customOnly: return "仅自定义目录"
        }
    }
}

public enum LanguageMode: String, Codable, CaseIterable, Sendable {
    case system
    case zhHans
    case en

    public var displayTitle: String {
        switch self {
        case .system: return "跟随系统"
        case .zhHans: return "简体中文"
        case .en: return "English"
        }
    }
}

public enum ContextMenuDisplayStyle: String, CaseIterable, Identifiable, Sendable {
    case nestedInBrand
    case expanded

    public var id: String { rawValue }

    public var displayTitle: String {
        switch self {
        case .nestedInBrand: return "收纳进快捷扩展"
        case .expanded: return "直接展开"
        }
    }

    public var systemImage: String {
        switch self {
        case .nestedInBrand: return "list.bullet.indent"
        case .expanded: return "list.bullet"
        }
    }

    public var summaryText: String {
        switch self {
        case .nestedInBrand:
            return "右键仅显示「快捷扩展 ›」，悬停展开分类及下级子菜单（1 › 1.1、1.2）"
        case .expanded:
            return "各功能分类直接平铺展开在 Finder 右键一级菜单中"
        }
    }
}

public struct GeneralSettings: Codable, Equatable, Sendable {
    public var showInDock: Bool
    public var showMenuBarIcon: Bool
    public var launchAtLogin: Bool
    public var language: LanguageMode
    public var scopeMode: ScopeMode
    public var customScopePaths: [String]
    public var compactAllIntoSubmenu: Bool

    public var menuDisplayStyle: ContextMenuDisplayStyle {
        get { compactAllIntoSubmenu ? .nestedInBrand : .expanded }
        set { compactAllIntoSubmenu = (newValue == .nestedInBrand) }
    }

    enum CodingKeys: String, CodingKey {
        case showInDock
        case showMenuBarIcon
        case launchAtLogin
        case language
        case scopeMode
        case customScopePaths
        case compactAllIntoSubmenu
    }

    public init(
        showInDock: Bool = true,
        showMenuBarIcon: Bool = true,
        launchAtLogin: Bool = false,
        language: LanguageMode = .system,
        scopeMode: ScopeMode = .systemAndExternal,
        customScopePaths: [String] = [],
        compactAllIntoSubmenu: Bool = false
    ) {
        self.showInDock = showInDock
        self.showMenuBarIcon = showMenuBarIcon
        self.launchAtLogin = launchAtLogin
        self.language = language
        self.scopeMode = scopeMode
        self.customScopePaths = customScopePaths
        self.compactAllIntoSubmenu = compactAllIntoSubmenu
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.showInDock = try container.decodeIfPresent(Bool.self, forKey: .showInDock) ?? true
        self.showMenuBarIcon = try container.decodeIfPresent(Bool.self, forKey: .showMenuBarIcon) ?? true
        self.launchAtLogin = try container.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? false
        self.language = try container.decodeIfPresent(LanguageMode.self, forKey: .language) ?? .system
        self.scopeMode = try container.decodeIfPresent(ScopeMode.self, forKey: .scopeMode) ?? .systemAndExternal
        self.customScopePaths = try container.decodeIfPresent([String].self, forKey: .customScopePaths) ?? []
        self.compactAllIntoSubmenu = try container.decodeIfPresent(Bool.self, forKey: .compactAllIntoSubmenu) ?? false
    }
}

public enum NewFileTemplateKind: String, Codable, Equatable, Sendable {
    case customPrompt
    case text
    case officeDocx
    case officeXlsx
    case officePptx
    case binaryStub
    case importedFile
}

public struct NewFileTemplateItem: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var enabled: Bool
    public var name: String
    public var defaultStem: String
    public var suffix: String
    public var pinToMainMenu: Bool
    public var kind: NewFileTemplateKind
    public var body: String
    public var importedRelativePath: String?

    public init(
        id: String = UUID().uuidString,
        enabled: Bool = true,
        name: String,
        defaultStem: String = "未命名",
        suffix: String,
        pinToMainMenu: Bool = false,
        kind: NewFileTemplateKind = .text,
        body: String = "",
        importedRelativePath: String? = nil
    ) {
        self.id = id
        self.enabled = enabled
        self.name = name
        self.defaultStem = defaultStem
        self.suffix = suffix
        self.pinToMainMenu = pinToMainMenu
        self.kind = kind
        self.body = body
        self.importedRelativePath = importedRelativePath
    }
}

public struct NewFileSettings: Codable, Equatable, Sendable {
    public var showIcons: Bool
    public var playSound: Bool
    public var autoOpenAfterCreate: Bool
    public var revealInFinder: Bool
    public var templates: [NewFileTemplateItem]

    public init(
        showIcons: Bool = true,
        playSound: Bool = true,
        autoOpenAfterCreate: Bool = false,
        revealInFinder: Bool = true,
        templates: [NewFileTemplateItem]
    ) {
        self.showIcons = showIcons
        self.playSound = playSound
        self.autoOpenAfterCreate = autoOpenAfterCreate
        self.revealInFinder = revealInFinder
        self.templates = templates
    }
}

public struct FolderShortcutItem: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var path: String
    public var displayName: String

    public init(id: String = UUID().uuidString, path: String, displayName: String) {
        self.id = id
        self.path = path
        self.displayName = displayName
    }

    public func resolvedURL(homeDirectory: URL) -> URL {
        if path == "~" {
            return homeDirectory
        }
        if path.hasPrefix("~/") {
            let rel = String(path.dropFirst(2))
            return homeDirectory.appendingPathComponent(rel, isDirectory: true)
        }
        return URL(fileURLWithPath: path, isDirectory: true)
    }

    public static func abbreviateHomePath(_ rawPath: String, homePath: String) -> String {
        if rawPath == homePath {
            return "~"
        }
        if rawPath.hasPrefix(homePath + "/") {
            return "~" + String(rawPath.dropFirst(homePath.count))
        }
        return rawPath
    }
}

public struct SendToSettings: Codable, Equatable, Sendable {
    public var showIcons: Bool
    public var enableMoveTo: Bool
    public var enableCopyTo: Bool
    public var destinations: [FolderShortcutItem]

    public init(
        showIcons: Bool = true,
        enableMoveTo: Bool = true,
        enableCopyTo: Bool = true,
        destinations: [FolderShortcutItem]
    ) {
        self.showIcons = showIcons
        self.enableMoveTo = enableMoveTo
        self.enableCopyTo = enableCopyTo
        self.destinations = destinations
    }
}

public struct FavoritesSettings: Codable, Equatable, Sendable {
    public var showIcons: Bool
    public var enabled: Bool
    public var items: [FolderShortcutItem]

    public init(
        showIcons: Bool = true,
        enabled: Bool = true,
        items: [FolderShortcutItem]
    ) {
        self.showIcons = showIcons
        self.enabled = enabled
        self.items = items
    }
}

public enum FolderIconCategory: String, Codable, CaseIterable, Sendable {
    case common = "常用"
    case development = "开发"
    case mediaDocs = "媒体与文档"
}

public struct FolderIconPreset: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var category: FolderIconCategory
    public var symbolName: String
    public var tintHex: String

    public init(
        id: String,
        name: String,
        category: FolderIconCategory,
        symbolName: String,
        tintHex: String
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.symbolName = symbolName
        self.tintHex = tintHex
    }

    public static let builtInPresets: [FolderIconPreset] = [
        // 常用
        FolderIconPreset(id: "preset.star", name: "星标项目", category: .common, symbolName: "star.fill", tintHex: "#0284C7"),
        FolderIconPreset(id: "preset.heart", name: "收藏夹", category: .common, symbolName: "heart.fill", tintHex: "#E11D48"),
        FolderIconPreset(id: "preset.bolt", name: "高频工作", category: .common, symbolName: "bolt.fill", tintHex: "#F59E0B"),
        FolderIconPreset(id: "preset.lock", name: "私密归档", category: .common, symbolName: "lock.fill", tintHex: "#475569"),
        FolderIconPreset(id: "preset.tray", name: "收件箱", category: .common, symbolName: "tray.full.fill", tintHex: "#0EA5E9"),
        FolderIconPreset(id: "preset.bookmark", name: "参考资料", category: .common, symbolName: "bookmark.fill", tintHex: "#6366F1"),
        // 开发
        FolderIconPreset(id: "preset.code", name: "代码仓库", category: .development, symbolName: "chevron.left.forwardslash.chevron.right", tintHex: "#0284C7"),
        FolderIconPreset(id: "preset.terminal", name: "脚本工具", category: .development, symbolName: "terminal.fill", tintHex: "#0F172A"),
        FolderIconPreset(id: "preset.cpu", name: "AI / 模型", category: .development, symbolName: "cpu.fill", tintHex: "#7C3AED"),
        FolderIconPreset(id: "preset.shippingbox", name: "构建产物", category: .development, symbolName: "shippingbox.fill", tintHex: "#D97706"),
        FolderIconPreset(id: "preset.server", name: "服务端工程", category: .development, symbolName: "server.rack", tintHex: "#0D9488"),
        FolderIconPreset(id: "preset.swift", name: "Apple 应用", category: .development, symbolName: "hammer.fill", tintHex: "#2563EB"),
        // 媒体与文档
        FolderIconPreset(id: "preset.doc", name: "文档合同", category: .mediaDocs, symbolName: "doc.text.fill", tintHex: "#0369A1"),
        FolderIconPreset(id: "preset.photo", name: "设计素材", category: .mediaDocs, symbolName: "photo.on.rectangle.angled", tintHex: "#EC4899"),
        FolderIconPreset(id: "preset.video", name: "视频剪辑", category: .mediaDocs, symbolName: "film.fill", tintHex: "#8B5CF6"),
        FolderIconPreset(id: "preset.music", name: "音频采样", category: .mediaDocs, symbolName: "music.note", tintHex: "#10B981"),
        FolderIconPreset(id: "preset.book", name: "知识库", category: .mediaDocs, symbolName: "books.vertical.fill", tintHex: "#B45309"),
        FolderIconPreset(id: "preset.cloud", name: "云同步盘", category: .mediaDocs, symbolName: "icloud.fill", tintHex: "#38BDF8"),
    ]
}

public struct CustomFolderIconItem: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var relativePath: String

    public init(id: String = UUID().uuidString, name: String, relativePath: String) {
        self.id = id
        self.name = name
        self.relativePath = relativePath
    }
}

public struct FolderIconSettings: Codable, Equatable, Sendable {
    public var enabledInContextMenu: Bool
    public var customIcons: [CustomFolderIconItem]

    public init(enabledInContextMenu: Bool = true, customIcons: [CustomFolderIconItem] = []) {
        self.enabledInContextMenu = enabledInContextMenu
        self.customIcons = customIcons
    }
}

public enum ToolboxActionKind: String, Codable, Equatable, Sendable {
    case openApp
    case quickNoteEditor
    case quickZipArchive
    case copyPath
    case copyFilename
    case addFavorite
    case fileInfo
    case newFolderWithSelection
    case cutFiles
    case dissolveFolder
    case airDrop
    case sendAliasToDesktop
    case setWallpaper
    case printFile
    case convertImage
    case grantWritePermission
    case toggleHidden
    case permanentDelete
}

public struct ToolboxActionItem: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var kind: ToolboxActionKind
    public var enabled: Bool
    public var displayName: String
    public var optionValue: String?
    public var appPath: String?

    public init(
        id: String = UUID().uuidString,
        kind: ToolboxActionKind,
        enabled: Bool = true,
        displayName: String,
        optionValue: String? = nil,
        appPath: String? = nil
    ) {
        self.id = id
        self.kind = kind
        self.enabled = enabled
        self.displayName = displayName
        self.optionValue = optionValue
        self.appPath = appPath
    }
}

public struct ToolboxSettings: Codable, Equatable, Sendable {
    public var showIcons: Bool
    public var mergeFileActionsSubmenu: Bool
    public var mergeOpenAppSubmenu: Bool
    public var mergeImageConvertSubmenu: Bool
    public var mergeQuickZipSubmenu: Bool
    public var items: [ToolboxActionItem]

    enum CodingKeys: String, CodingKey {
        case showIcons
        case mergeFileActionsSubmenu
        case mergeOpenAppSubmenu
        case mergeImageConvertSubmenu
        case mergeQuickZipSubmenu
        case items
    }

    public init(
        showIcons: Bool = true,
        mergeFileActionsSubmenu: Bool = false,
        mergeOpenAppSubmenu: Bool = true,
        mergeImageConvertSubmenu: Bool = true,
        mergeQuickZipSubmenu: Bool = true,
        items: [ToolboxActionItem]
    ) {
        self.showIcons = showIcons
        self.mergeFileActionsSubmenu = mergeFileActionsSubmenu
        self.mergeOpenAppSubmenu = mergeOpenAppSubmenu
        self.mergeImageConvertSubmenu = mergeImageConvertSubmenu
        self.mergeQuickZipSubmenu = mergeQuickZipSubmenu
        self.items = items
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.showIcons = try container.decodeIfPresent(Bool.self, forKey: .showIcons) ?? true
        self.mergeFileActionsSubmenu = try container.decodeIfPresent(Bool.self, forKey: .mergeFileActionsSubmenu) ?? false
        self.mergeOpenAppSubmenu = try container.decodeIfPresent(Bool.self, forKey: .mergeOpenAppSubmenu) ?? true
        self.mergeImageConvertSubmenu = try container.decodeIfPresent(Bool.self, forKey: .mergeImageConvertSubmenu) ?? true
        self.mergeQuickZipSubmenu = try container.decodeIfPresent(Bool.self, forKey: .mergeQuickZipSubmenu) ?? true
        self.items = try container.decodeIfPresent([ToolboxActionItem].self, forKey: .items) ?? []
    }
}

public struct FrostClickSettings: Codable, Equatable, Sendable {
    public static let currentSchemaVersion: UInt32 = 6

    public var schemaVersion: UInt32
    public var revision: UInt64
    public var general: GeneralSettings
    public var newFile: NewFileSettings
    public var sendTo: SendToSettings
    public var favorites: FavoritesSettings
    public var folderIcons: FolderIconSettings
    public var toolbox: ToolboxSettings

    public init(
        schemaVersion: UInt32 = FrostClickSettings.currentSchemaVersion,
        revision: UInt64 = 1,
        general: GeneralSettings = GeneralSettings(),
        newFile: NewFileSettings = FrostClickSettings.defaultNewFileSettings(),
        sendTo: SendToSettings = FrostClickSettings.defaultSendToSettings(),
        favorites: FavoritesSettings = FrostClickSettings.defaultFavoritesSettings(),
        folderIcons: FolderIconSettings = FolderIconSettings(),
        toolbox: ToolboxSettings = FrostClickSettings.defaultToolboxSettings()
    ) {
        self.schemaVersion = schemaVersion
        self.revision = revision
        self.general = general
        self.newFile = newFile
        self.sendTo = sendTo
        self.favorites = favorites
        self.folderIcons = folderIcons
        self.toolbox = toolbox
    }

    public static func defaultSettings() -> FrostClickSettings {
        FrostClickSettings()
    }

    public static func defaultNewFileSettings() -> NewFileSettings {
        NewFileSettings(
            showIcons: true,
            playSound: true,
            autoOpenAfterCreate: false,
            revealInFinder: true,
            templates: [
                NewFileTemplateItem(id: "tpl.custom", enabled: true, name: "自定义创建新文件", defaultStem: "未命名", suffix: "", pinToMainMenu: false, kind: .customPrompt),
                NewFileTemplateItem(id: "tpl.md", enabled: true, name: "Markdown", defaultStem: "未命名", suffix: "md", pinToMainMenu: false, kind: .text, body: ""),
                NewFileTemplateItem(id: "tpl.txt", enabled: true, name: "TXT", defaultStem: "未命名", suffix: "txt", pinToMainMenu: false, kind: .text, body: ""),
                NewFileTemplateItem(id: "tpl.json", enabled: true, name: "JSON", defaultStem: "未命名", suffix: "json", pinToMainMenu: false, kind: .text, body: "{}\n"),
                NewFileTemplateItem(id: "tpl.sql", enabled: true, name: "SQL", defaultStem: "未命名", suffix: "sql", pinToMainMenu: false, kind: .text, body: "-- QuickExtensions SQL\n"),
                NewFileTemplateItem(id: "tpl.rtf", enabled: true, name: "RTF", defaultStem: "未命名", suffix: "rtf", pinToMainMenu: false, kind: .text, body: "{\\rtf1\\ansi\n}\n"),
                NewFileTemplateItem(id: "tpl.xml", enabled: true, name: "XML", defaultStem: "未命名", suffix: "xml", pinToMainMenu: false, kind: .text, body: "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<root />\n"),
                NewFileTemplateItem(id: "tpl.docx", enabled: true, name: "Word / 文字文档", defaultStem: "未命名", suffix: "docx", pinToMainMenu: false, kind: .officeDocx),
                NewFileTemplateItem(id: "tpl.xlsx", enabled: true, name: "Excel / 表格", defaultStem: "未命名", suffix: "xlsx", pinToMainMenu: false, kind: .officeXlsx),
                NewFileTemplateItem(id: "tpl.pptx", enabled: true, name: "PPT / 演示文稿", defaultStem: "未命名", suffix: "pptx", pinToMainMenu: false, kind: .officePptx),
                NewFileTemplateItem(id: "tpl.wps", enabled: false, name: "WPS 旧版文字", defaultStem: "未命名", suffix: "wps", pinToMainMenu: false, kind: .officeDocx),
                NewFileTemplateItem(id: "tpl.et", enabled: false, name: "WPS 旧版表格", defaultStem: "未命名", suffix: "et", pinToMainMenu: false, kind: .officeXlsx),
                NewFileTemplateItem(id: "tpl.dps", enabled: false, name: "WPS 旧版演示", defaultStem: "未命名", suffix: "dps", pinToMainMenu: false, kind: .officePptx),
                NewFileTemplateItem(id: "tpl.pages", enabled: false, name: "Pages", defaultStem: "未命名", suffix: "pages", pinToMainMenu: false, kind: .binaryStub),
                NewFileTemplateItem(id: "tpl.numbers", enabled: false, name: "Numbers", defaultStem: "未命名", suffix: "numbers", pinToMainMenu: false, kind: .binaryStub),
                NewFileTemplateItem(id: "tpl.key", enabled: false, name: "Keynote", defaultStem: "未命名", suffix: "key", pinToMainMenu: false, kind: .binaryStub),
                NewFileTemplateItem(id: "tpl.sh", enabled: true, name: "Shell 脚本", defaultStem: "script", suffix: "sh", pinToMainMenu: false, kind: .text, body: "#!/usr/bin/env bash\nset -euo pipefail\n"),
                NewFileTemplateItem(id: "tpl.py", enabled: false, name: "Python", defaultStem: "main", suffix: "py", pinToMainMenu: false, kind: .text, body: "#!/usr/bin/env python3\n"),
                NewFileTemplateItem(id: "tpl.yaml", enabled: false, name: "YAML", defaultStem: "config", suffix: "yaml", pinToMainMenu: false, kind: .text, body: ""),
            ] + developerPresets
        )
    }

    public static let developerPresets: [NewFileTemplateItem] = [
        NewFileTemplateItem(
            id: "tpl.java",
            enabled: false,
            name: "Java",
            defaultStem: "Main",
            suffix: "java",
            pinToMainMenu: false,
            kind: .text,
            body: "public class Main {\n    public static void main(String[] args) {\n        System.out.println(\"Hello, QuickExtensions!\");\n    }\n}\n"
        ),
        NewFileTemplateItem(
            id: "tpl.vue",
            enabled: false,
            name: "Vue 组件",
            defaultStem: "Component",
            suffix: "vue",
            pinToMainMenu: false,
            kind: .text,
            body: "<script setup lang=\"ts\">\n</script>\n\n<template>\n  <div></div>\n</template>\n\n<style scoped>\n</style>\n"
        ),
        NewFileTemplateItem(
            id: "tpl.ts",
            enabled: false,
            name: "TypeScript",
            defaultStem: "index",
            suffix: "ts",
            pinToMainMenu: false,
            kind: .text,
            body: "export function main(): void {\n}\n"
        ),
        NewFileTemplateItem(
            id: "tpl.readme",
            enabled: false,
            name: "README",
            defaultStem: "README",
            suffix: "md",
            pinToMainMenu: false,
            kind: .text,
            body: "# Project\n\n"
        ),
        NewFileTemplateItem(
            id: "tpl.gitignore",
            enabled: false,
            name: ".gitignore",
            defaultStem: ".gitignore",
            suffix: "",
            pinToMainMenu: false,
            kind: .text,
            body: ".DS_Store\nbuild/\ntarget/\n"
        ),
        NewFileTemplateItem(
            id: "tpl.dockerfile",
            enabled: false,
            name: "Dockerfile",
            defaultStem: "Dockerfile",
            suffix: "",
            pinToMainMenu: false,
            kind: .text,
            body: "FROM alpine:3.20\n"
        ),
    ]

    public static func defaultSendToSettings() -> SendToSettings {
        SendToSettings(
            showIcons: true,
            enableMoveTo: true,
            enableCopyTo: true,
            destinations: [
                FolderShortcutItem(id: "sendto.downloads", path: "~/Downloads", displayName: "下载"),
                FolderShortcutItem(id: "sendto.pictures", path: "~/Pictures", displayName: "图片"),
                FolderShortcutItem(id: "sendto.music", path: "~/Music", displayName: "音乐"),
                FolderShortcutItem(id: "sendto.movies", path: "~/Movies", displayName: "影片"),
                FolderShortcutItem(id: "sendto.documents", path: "~/Documents", displayName: "文稿"),
            ]
        )
    }

    public static func defaultFavoritesSettings() -> FavoritesSettings {
        FavoritesSettings(
            showIcons: true,
            enabled: true,
            items: [
                FolderShortcutItem(id: "fav.desktop", path: "~/Desktop", displayName: "桌面"),
                FolderShortcutItem(id: "fav.downloads", path: "~/Downloads", displayName: "下载"),
                FolderShortcutItem(id: "fav.documents", path: "~/Documents", displayName: "文稿"),
                FolderShortcutItem(id: "fav.pictures", path: "~/Pictures", displayName: "图片"),
                FolderShortcutItem(id: "fav.music", path: "~/Music", displayName: "音乐"),
                FolderShortcutItem(id: "fav.movies", path: "~/Movies", displayName: "影片"),
            ]
        )
    }

    public static func defaultToolboxSettings() -> ToolboxSettings {
        var items: [ToolboxActionItem] = [
            ToolboxActionItem(
                id: "tool.terminal",
                kind: .openApp,
                enabled: true,
                displayName: "进入 终端",
                appPath: "/System/Applications/Utilities/Terminal.app"
            ),
        ]

        let candidateApps: [(id: String, name: String, path: String)] = [
            ("tool.app.iterm", "进入 iTerm", "/Applications/iTerm.app"),
            ("tool.app.idea", "用 IDEA 打开", "/Applications/IntelliJ IDEA.app"),
            ("tool.app.vscode", "用 VS Code 打开", "/Applications/Visual Studio Code.app"),
            ("tool.app.cursor", "用 Cursor 打开", "/Applications/Cursor.app"),
            ("tool.app.sublime", "用 Sublime Text 打开", "/Applications/Sublime Text.app"),
            ("tool.app.antigravity", "用 Antigravity 打开", "/Applications/Antigravity.app"),
            ("tool.app.zed", "用 Zed 打开", "/Applications/Zed.app"),
            ("tool.app.xcode", "用 Xcode 打开", "/Applications/Xcode.app"),
        ]
        for app in candidateApps where FileManager.default.fileExists(atPath: app.path) {
            items.append(ToolboxActionItem(
                id: app.id,
                kind: .openApp,
                enabled: true,
                displayName: app.name,
                appPath: app.path
            ))
        }

        items.append(contentsOf: [
            ToolboxActionItem(id: "tool.quicknote", kind: .quickNoteEditor, enabled: true, displayName: "用快捷笔记打开"),
            ToolboxActionItem(id: "tool.quickzip", kind: .quickZipArchive, enabled: true, displayName: "快捷压缩 / 解压"),
            ToolboxActionItem(id: "tool.copyPath", kind: .copyPath, enabled: true, displayName: "拷贝路径"),
            ToolboxActionItem(id: "tool.copyName", kind: .copyFilename, enabled: true, displayName: "拷贝文件（夹）名称"),
            ToolboxActionItem(id: "tool.addFav", kind: .addFavorite, enabled: true, displayName: "添加到常用目录"),
            ToolboxActionItem(id: "tool.fileInfo", kind: .fileInfo, enabled: true, displayName: "文件信息"),
            ToolboxActionItem(id: "tool.newFolderWithSel", kind: .newFolderWithSelection, enabled: true, displayName: "使用文件名新建文件夹"),
            ToolboxActionItem(id: "tool.cut", kind: .cutFiles, enabled: true, displayName: "剪切", optionValue: "hide"),
            ToolboxActionItem(id: "tool.dissolve", kind: .dissolveFolder, enabled: true, displayName: "解散文件夹"),
            ToolboxActionItem(id: "tool.airdrop", kind: .airDrop, enabled: true, displayName: "隔空投送"),
            ToolboxActionItem(id: "tool.aliasDesktop", kind: .sendAliasToDesktop, enabled: false, displayName: "发送快捷方式到桌面"),
            ToolboxActionItem(id: "tool.wallpaper", kind: .setWallpaper, enabled: true, displayName: "设置为墙纸"),
            ToolboxActionItem(id: "tool.print", kind: .printFile, enabled: true, displayName: "打印"),
            ToolboxActionItem(id: "tool.convertImage", kind: .convertImage, enabled: true, displayName: "图片格式转换"),
            ToolboxActionItem(id: "tool.grantWrite", kind: .grantWritePermission, enabled: true, displayName: "赋予写入权限"),
            ToolboxActionItem(id: "tool.toggleHidden", kind: .toggleHidden, enabled: false, displayName: "显示 / 隐藏文件"),
            ToolboxActionItem(id: "tool.deletePerm", kind: .permanentDelete, enabled: true, displayName: "彻底删除", optionValue: "confirm"),
        ])

        return ToolboxSettings(
            showIcons: true,
            mergeFileActionsSubmenu: false,
            mergeOpenAppSubmenu: true,
            mergeImageConvertSubmenu: true,
            mergeQuickZipSubmenu: true,
            items: items
        )
    }

    /// Gently migrates persisted settings from earlier schemas without overwriting user customizations.
    public func migratedToCurrentSchema() -> FrostClickSettings {
        guard schemaVersion < Self.currentSchemaVersion else {
            return self
        }
        var copy = self
        if schemaVersion < 3 {
            copy.toolbox.mergeOpenAppSubmenu = true
        }
        if schemaVersion < 4 {
            let renamedDefaults: [String: (oldName: String, newName: String)] = [
                "tpl.docx": ("Word", "Word / 文字文档"),
                "tpl.xlsx": ("Excel", "Excel / 表格"),
                "tpl.pptx": ("PPT", "PPT / 演示文稿"),
                "tpl.wps": ("WPS 文字", "WPS 旧版文字"),
                "tpl.et": ("WPS 表格", "WPS 旧版表格"),
                "tpl.dps": ("WPS 演示", "WPS 旧版演示"),
            ]
            for idx in copy.newFile.templates.indices {
                let id = copy.newFile.templates[idx].id
                if let rule = renamedDefaults[id], copy.newFile.templates[idx].name == rule.oldName {
                    copy.newFile.templates[idx].name = rule.newName
                }
            }
            let upgradePairs: [(legacyId: String, modernId: String)] = [
                ("tpl.wps", "tpl.docx"),
                ("tpl.et", "tpl.xlsx"),
                ("tpl.dps", "tpl.pptx"),
            ]
            for pair in upgradePairs {
                if let legIdx = copy.newFile.templates.firstIndex(where: { $0.id == pair.legacyId }),
                   let modIdx = copy.newFile.templates.firstIndex(where: { $0.id == pair.modernId }),
                   copy.newFile.templates[legIdx].enabled,
                   !copy.newFile.templates[modIdx].enabled {
                    copy.newFile.templates[legIdx].enabled = false
                    copy.newFile.templates[modIdx].enabled = true
                }
            }
            for preset in Self.developerPresets {
                if !copy.newFile.templates.contains(where: { $0.id == preset.id }) {
                    copy.newFile.templates.append(preset)
                }
            }
        }
        if schemaVersion < 5 {
            if !copy.toolbox.items.contains(where: { $0.kind == .quickZipArchive }) {
                let quickZipItem = ToolboxActionItem(
                    id: "tool.quickzip",
                    kind: .quickZipArchive,
                    enabled: true,
                    displayName: "快捷压缩 / 解压"
                )
                let insertIdx = copy.toolbox.items.lastIndex(where: { $0.kind == .openApp }).map { $0 + 1 } ?? 0
                copy.toolbox.items.insert(quickZipItem, at: min(insertIdx, copy.toolbox.items.count))
            }
        }
        if schemaVersion < 6 {
            if !copy.toolbox.items.contains(where: { $0.kind == .quickNoteEditor }) {
                let quickNoteItem = ToolboxActionItem(
                    id: "tool.quicknote",
                    kind: .quickNoteEditor,
                    enabled: true,
                    displayName: "用快捷笔记打开"
                )
                let insertIdx = copy.toolbox.items.lastIndex(where: { $0.kind == .openApp }).map { $0 + 1 } ?? 0
                copy.toolbox.items.insert(quickNoteItem, at: min(insertIdx, copy.toolbox.items.count))
            }
        }
        copy.schemaVersion = Self.currentSchemaVersion
        return copy
    }

    /// Produces a portable JSON snapshot with private local paths and machine-specific bookmarks stripped.
    public func sanitizedForExport(homePath: String) -> FrostClickSettings {
        var copy = self
        copy.schemaVersion = Self.currentSchemaVersion
        copy.general.customScopePaths = []
        copy.favorites.items = copy.favorites.items.map { item in
            FolderShortcutItem(
                id: item.id,
                path: FolderShortcutItem.abbreviateHomePath(item.path, homePath: homePath),
                displayName: item.displayName
            )
        }
        copy.sendTo.destinations = copy.sendTo.destinations.map { item in
            FolderShortcutItem(
                id: item.id,
                path: FolderShortcutItem.abbreviateHomePath(item.path, homePath: homePath),
                displayName: item.displayName
            )
        }
        copy.newFile.templates = copy.newFile.templates.filter { $0.kind != .importedFile }
        copy.folderIcons.customIcons = []
        return copy
    }

    /// Applies an imported portable settings snapshot while preserving host-specific imported files and custom icons.
    public func applyingImportedPortable(_ imported: FrostClickSettings) -> FrostClickSettings {
        var merged = imported.migratedToCurrentSchema()
        let localImportedTemplates = newFile.templates.filter { $0.kind == .importedFile }
        var baseTemplates = merged.newFile.templates.filter { $0.kind != .importedFile }
        baseTemplates.append(contentsOf: localImportedTemplates)
        merged.newFile.templates = baseTemplates
        merged.folderIcons.customIcons = folderIcons.customIcons
        merged.revision = max(revision, merged.revision) + 1
        return merged
    }
}

public struct CutClipboardState: Codable, Equatable, Sendable {
    public var filePaths: [String]
    public var copiedAtEpochMs: UInt64

    public init(filePaths: [String], copiedAtEpochMs: UInt64 = UInt64(Date().timeIntervalSince1970 * 1000)) {
        self.filePaths = filePaths
        self.copiedAtEpochMs = copiedAtEpochMs
    }

    public func isExpired(now: Date = Date(), maxAgeMs: UInt64 = 30 * 60 * 1000) -> Bool {
        let nowMs = UInt64(now.timeIntervalSince1970 * 1000)
        return nowMs < copiedAtEpochMs || (nowMs - copiedAtEpochMs) > maxAgeMs
    }
}

public enum ExtensionCommandKind: String, Codable, Equatable, Sendable {
    case createNewFile
    case moveToFolder
    case copyToFolder
    case openFavorite
    case openApp
    case copyPath
    case copyFilename
    case copyText
    case addFavorite
    case fileInfo
    case newFolderWithSelection
    case cutFiles
    case pasteCutFiles
    case dissolveFolder
    case airDrop
    case sendAliasToDesktop
    case setWallpaper
    case printFile
    case convertImage
    case grantWritePermission
    case toggleHidden
    case permanentDelete
    case applyFolderIconPreset
    case applyCustomFolderIcon
    case resetFolderIcon
    case quickZipCompressHere
    case quickZipCompressToFolder
    case quickZipCompressCustom
    case quickZipExtractHere
    case quickZipExtractToSubfolder
    case quickZipExtractToFolder
    case quickZipBrowse
    case quickZipInstallPrompt
    case quickNoteOpen
    case quickNoteInstallPrompt
    case openSettings
}

public struct ExtensionHandoffCommand: Codable, Equatable, Sendable {
    public let requestId: String
    public let issuedAtEpochMs: UInt64
    public let maxAgeMs: UInt64
    public let commandKind: ExtensionCommandKind
    public let payloadId: String?
    public let extraParam: String?
    public let targetPaths: [String]
    public let containerPath: String?

    public init(
        requestId: String = UUID().uuidString,
        issuedAtEpochMs: UInt64 = UInt64(Date().timeIntervalSince1970 * 1000),
        maxAgeMs: UInt64 = FrostClickConstants.requestMaxAgeMs,
        commandKind: ExtensionCommandKind,
        payloadId: String? = nil,
        extraParam: String? = nil,
        targetPaths: [String] = [],
        containerPath: String? = nil
    ) {
        self.requestId = requestId
        self.issuedAtEpochMs = issuedAtEpochMs
        self.maxAgeMs = maxAgeMs
        self.commandKind = commandKind
        self.payloadId = payloadId
        self.extraParam = extraParam
        self.targetPaths = targetPaths
        self.containerPath = containerPath
    }
}
