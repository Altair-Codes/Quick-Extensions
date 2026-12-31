import Cocoa
import FinderSync

private final class CapturedCommandPayload: NSObject {
    let commandKind: ExtensionCommandKind
    let payloadId: String?
    let extraParam: String?
    let targetPaths: [String]
    let containerPath: String?

    init(
        commandKind: ExtensionCommandKind,
        payloadId: String? = nil,
        extraParam: String? = nil,
        targetPaths: [String] = [],
        containerPath: String? = nil
    ) {
        self.commandKind = commandKind
        self.payloadId = payloadId
        self.extraParam = extraParam
        self.targetPaths = targetPaths
        self.containerPath = containerPath
    }
}

private enum FinderSelectionScene {
    case containerEmpty(container: URL)
    case singleFolder(folder: URL, parent: URL)
    case singleFile(file: URL, parent: URL)
    case multiSelect(items: [URL], allFolders: Bool, allImages: Bool)
    case noTarget
}

final class FinderSyncController: FIFinderSync {
    private static let imageExtensions: Set<String> = [
        "png", "jpg", "jpeg", "heic", "heif", "webp", "gif", "tiff", "tif", "bmp", "icns",
    ]
    private static let terminalAppSuffixes: [String] = [
        "/Terminal.app", "/iTerm.app", "/Warp.app", "/Ghostty.app", "/WezTerm.app",
    ]
    private static let infoDateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateStyle = .medium
        df.timeStyle = .medium
        return df
    }()

    private let store = SharedContainerStore()
    private lazy var queue = RequestHandoffQueue(store: store)
    private let iconLoader = ExtensionMenuIconLoader()
    private let payloadRegistry = MenuActionPayloadRegistry()
    private var cachedMenuIconsDir: URL?
    private var settings: FrostClickSettings = .defaultSettings()
    private var lastSettingsMtime: Date?
    private var observerTokens: [NSObjectProtocol] = []

    override init() {
        super.init()
        cachedMenuIconsDir = try? store.menuIconsDirectoryURL()
        reloadSettingsAndScopes(force: true)

        let dnc = DistributedNotificationCenter.default()
        observerTokens.append(dnc.addObserver(
            forName: FrostClickConstants.configUpdatedNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.iconLoader.clearCache()
            self?.reloadSettingsAndScopes(force: true)
        })

        let wsnc = NSWorkspace.shared.notificationCenter
        observerTokens.append(wsnc.addObserver(
            forName: NSWorkspace.didMountNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.applyObservedDirectories()
        })
        observerTokens.append(wsnc.addObserver(
            forName: NSWorkspace.didUnmountNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.applyObservedDirectories()
        })
    }

    deinit {
        let dnc = DistributedNotificationCenter.default()
        let wsnc = NSWorkspace.shared.notificationCenter
        for token in observerTokens {
            dnc.removeObserver(token)
            wsnc.removeObserver(token)
        }
    }

    private func reloadSettingsAndScopes(force: Bool) {
        if cachedMenuIconsDir == nil {
            cachedMenuIconsDir = try? store.menuIconsDirectoryURL()
        }
        let mtime = store.settingsModificationDate()
        if !force, let mtime, let lastSettingsMtime, mtime <= lastSettingsMtime {
            return
        }
        if let loaded = store.readSettings() {
            settings = loaded.migratedToCurrentSchema()
            lastSettingsMtime = mtime
        } else if force {
            settings = .defaultSettings()
        }
        applyObservedDirectories()
    }

    private func applyObservedDirectories() {
        let urls: Set<URL>
        switch settings.general.scopeMode {
        case .systemAndExternal:
            var set: Set<URL> = [URL(fileURLWithPath: "/", isDirectory: true)]
            let volumesDir = URL(fileURLWithPath: "/Volumes", isDirectory: true)
            if let mounted = try? FileManager.default.contentsOfDirectory(
                at: volumesDir,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            ) {
                for vol in mounted {
                    set.insert(vol)
                }
            }
            urls = set
        case .systemOnly:
            urls = [URL(fileURLWithPath: "/", isDirectory: true)]
        case .customOnly:
            let home = SharedContainerStore.realUserHomeURL()
            let parsed = settings.general.customScopePaths.compactMap { raw -> URL? in
                let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { return nil }
                if trimmed == "~" { return home }
                if trimmed.hasPrefix("~/") {
                    return home.appendingPathComponent(String(trimmed.dropFirst(2)), isDirectory: true)
                }
                return URL(fileURLWithPath: trimmed, isDirectory: true)
            }
            urls = Set(parsed)
        }
        FIFinderSyncController.default().directoryURLs = urls
    }

    override var toolbarItemName: String {
        FrostClickLocalization.brandName(for: resolvedLocalePreference())
    }

    override var toolbarItemToolTip: String {
        resolvedLocalePreference() == .en ? "QuickExtensions quick actions" : "快捷扩展快捷操作"
    }

    override var toolbarItemImage: NSImage {
        NSImage(systemSymbolName: "cursorarrow.click.2", accessibilityDescription: toolbarItemName)
            ?? NSImage(named: NSImage.actionTemplateName)
            ?? NSImage()
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        reloadSettingsAndScopes(force: false)
        payloadRegistry.beginMenuGeneration()

        let controller = FIFinderSyncController.default()
        let targetedURL = controller.targetedURL()
        let selectedURLs = controller.selectedItemURLs() ?? []
        let scene = resolveScene(menuKind: menuKind, targetedURL: targetedURL, selectedURLs: selectedURLs)

        let rootMenu = NSMenu(title: toolbarItemName)
        let strings = FrostClickLocalization.menuStrings(for: resolvedLocalePreference())
        var topItems: [NSMenuItem] = []

        switch scene {
        case let .containerEmpty(container):
            appendOpenApps(to: &topItems, targetPaths: [container.path], containerPath: container.path, forFile: false, strings: strings)
            appendQuickNoteItem(to: &topItems, targetPaths: [container.path], containerPath: container.path, strings: strings)
            appendNewFileItems(to: &topItems, containerPath: container.path, strings: strings)
            appendPasteCutIfAvailable(
                to: &topItems,
                location: .here,
                containerPath: container.path,
                strings: strings
            )
            appendFavorites(to: &topItems, strings: strings)
            appendToolboxItems(
                to: &topItems,
                kinds: [.copyPath, .addFavorite, .fileInfo],
                targetPaths: [container.path],
                containerPath: container.path,
                isDirectory: true,
                isImage: false,
                isMulti: false,
                strings: strings
            )

        case let .singleFolder(folder, parent):
            appendOpenApps(to: &topItems, targetPaths: [folder.path], containerPath: folder.path, forFile: false, strings: strings)
            appendQuickNoteItem(to: &topItems, targetPaths: [folder.path], containerPath: parent.path, strings: strings)
            appendNewFileItems(to: &topItems, containerPath: folder.path, strings: strings)
            appendPasteCutIfAvailable(
                to: &topItems,
                location: .intoFolder,
                containerPath: folder.path,
                strings: strings
            )
            appendSendToItems(to: &topItems, targetPaths: [folder.path], strings: strings)
            appendQuickZipItems(to: &topItems, targetPaths: [folder.path], containerPath: parent.path, strings: strings)
            appendFavorites(to: &topItems, strings: strings)
            appendFolderIconSubmenu(to: &topItems, targetPaths: [folder.path], strings: strings)
            appendToolboxItems(
                to: &topItems,
                kinds: [
                    .copyPath, .copyFilename, .fileInfo, .addFavorite,
                    .cutFiles, .dissolveFolder, .airDrop, .sendAliasToDesktop,
                    .grantWritePermission, .toggleHidden, .permanentDelete,
                ],
                targetPaths: [folder.path],
                containerPath: parent.path,
                isDirectory: true,
                isImage: false,
                isMulti: false,
                strings: strings
            )

        case let .singleFile(file, parent):
            let isImage = isImageFile(file)
            appendOpenApps(to: &topItems, targetPaths: [file.path], containerPath: parent.path, forFile: true, strings: strings)
            appendQuickNoteItem(to: &topItems, targetPaths: [file.path], containerPath: parent.path, strings: strings)
            appendNewFileItems(to: &topItems, containerPath: parent.path, strings: strings)
            appendPasteCutIfAvailable(
                to: &topItems,
                location: .intoCurrentDir,
                containerPath: parent.path,
                strings: strings
            )
            appendSendToItems(to: &topItems, targetPaths: [file.path], strings: strings)
            appendQuickZipItems(to: &topItems, targetPaths: [file.path], containerPath: parent.path, strings: strings)
            appendFavorites(to: &topItems, strings: strings)
            appendFolderIconSubmenu(to: &topItems, targetPaths: [file.path], strings: strings)
            if isImage {
                appendImageConvertItems(to: &topItems, targetPaths: [file.path], strings: strings)
            }
            var allowed: [ToolboxActionKind] = [
                .copyPath, .copyFilename, .fileInfo,
                .newFolderWithSelection, .cutFiles, .airDrop,
                .printFile, .sendAliasToDesktop,
                .grantWritePermission, .toggleHidden, .permanentDelete,
            ]
            if isImage {
                allowed.insert(.setWallpaper, at: 6)
            }
            appendToolboxItems(
                to: &topItems,
                kinds: allowed,
                targetPaths: [file.path],
                containerPath: parent.path,
                isDirectory: false,
                isImage: isImage,
                isMulti: false,
                strings: strings
            )

        case let .multiSelect(items, allFolders, allImages):
            let paths = items.map(\.path)
            let parent = items.first?.deletingLastPathComponent().path
            appendQuickNoteItem(to: &topItems, targetPaths: paths, containerPath: parent, strings: strings)
            appendSendToItems(to: &topItems, targetPaths: paths, strings: strings)
            appendQuickZipItems(to: &topItems, targetPaths: paths, containerPath: parent, strings: strings)
            appendFavorites(to: &topItems, strings: strings)
            appendFolderIconSubmenu(to: &topItems, targetPaths: paths, strings: strings)
            if allImages {
                appendImageConvertItems(to: &topItems, targetPaths: paths, strings: strings)
            }
            appendToolboxItems(
                to: &topItems,
                kinds: [
                    .copyPath, .copyFilename, .fileInfo, .newFolderWithSelection,
                    .cutFiles, .airDrop, .sendAliasToDesktop,
                    .grantWritePermission, .toggleHidden, .permanentDelete,
                ],
                targetPaths: paths,
                containerPath: parent,
                isDirectory: allFolders,
                isImage: allImages,
                isMulti: true,
                strings: strings
            )

        case .noTarget:
            appendFavorites(to: &topItems, strings: strings)
            topItems.append(makeItem(
                title: strings.openSettings,
                icon: iconLoader.symbolIcon(.openSettings, from: cachedMenuIconsDir),
                payload: CapturedCommandPayload(commandKind: .openSettings)
            ))
        }

        if settings.general.compactAllIntoSubmenu, !topItems.isEmpty {
            let parentItem = NSMenuItem(title: toolbarItemName, action: nil, keyEquivalent: "")
            parentItem.image = iconLoader.symbolIcon(.brand, from: cachedMenuIconsDir)
            let sub = NSMenu(title: toolbarItemName)
            for item in topItems {
                sub.addItem(item)
            }
            parentItem.submenu = sub
            rootMenu.addItem(parentItem)
        } else {
            for item in topItems {
                rootMenu.addItem(item)
            }
        }

        return rootMenu
    }

    // MARK: - Section Builders

    private func appendOpenApps(
        to items: inout [NSMenuItem],
        targetPaths: [String],
        containerPath: String,
        forFile: Bool,
        strings: MenuStrings
    ) {
        let appActions = settings.toolbox.items.filter { $0.enabled && $0.kind == .openApp }
        guard !appActions.isEmpty else { return }

        var terminalItems: [NSMenuItem] = []
        var otherItems: [NSMenuItem] = []

        for action in appActions {
            guard let appPath = action.appPath, FileManager.default.fileExists(atPath: appPath) else {
                continue
            }
            let isTerminal = Self.isTerminalApp(appPath)
            let effectiveTargets = (forFile && isTerminal) ? [containerPath] : targetPaths
            let icon = settings.toolbox.showIcons
                ? iconLoader.icon(forToolbox: action, from: cachedMenuIconsDir)
                : nil
            let menuItem = makeItem(
                title: action.displayName,
                icon: icon,
                payload: CapturedCommandPayload(
                    commandKind: .openApp,
                    payloadId: action.id,
                    extraParam: appPath,
                    targetPaths: effectiveTargets,
                    containerPath: containerPath
                )
            )
            if isTerminal {
                terminalItems.append(menuItem)
            } else {
                otherItems.append(menuItem)
            }
        }

        let allItems = terminalItems + otherItems
        guard !allItems.isEmpty else { return }

        if settings.toolbox.mergeOpenAppSubmenu {
            if let primaryTerminal = terminalItems.first {
                items.append(primaryTerminal)
            }
            let remaining = Array(terminalItems.dropFirst()) + otherItems
            if remaining.count >= 2 {
                let group = NSMenuItem(title: strings.openWithAppGroup, action: nil, keyEquivalent: "")
                if settings.toolbox.showIcons {
                    group.image = iconLoader.symbolIcon(.openAppGroup, from: cachedMenuIconsDir)
                }
                let sub = NSMenu(title: strings.openWithAppGroup)
                remaining.forEach { sub.addItem($0) }
                group.submenu = sub
                items.append(group)
            } else {
                items.append(contentsOf: remaining)
            }
        } else {
            items.append(contentsOf: allItems)
        }
    }

    private func appendNewFileItems(to items: inout [NSMenuItem], containerPath: String, strings: MenuStrings) {
        let enabledTemplates = settings.newFile.templates.filter(\.enabled)
        guard !enabledTemplates.isEmpty else { return }

        let pinned = enabledTemplates.filter(\.pinToMainMenu)
        for tpl in pinned {
            let icon = settings.newFile.showIcons
                ? iconLoader.icon(forTemplate: tpl, from: cachedMenuIconsDir)
                : nil
            let title = tpl.kind == .customPrompt ? tpl.name : "\(strings.newFilePrefix)\(tpl.name)"
            items.append(makeItem(
                title: title,
                icon: icon,
                payload: CapturedCommandPayload(
                    commandKind: .createNewFile,
                    payloadId: tpl.id,
                    extraParam: tpl.kind == .customPrompt ? "customPrompt" : nil,
                    containerPath: containerPath
                )
            ))
        }

        let group = NSMenuItem(title: strings.newFileGroup, action: nil, keyEquivalent: "")
        if settings.newFile.showIcons {
            group.image = iconLoader.symbolIcon(.newFileGroup, from: cachedMenuIconsDir)
        }
        let sub = NSMenu(title: strings.newFileGroup)
        for tpl in enabledTemplates {
            let icon = settings.newFile.showIcons
                ? iconLoader.icon(forTemplate: tpl, from: cachedMenuIconsDir)
                : nil
            sub.addItem(makeItem(
                title: tpl.name,
                icon: icon,
                payload: CapturedCommandPayload(
                    commandKind: .createNewFile,
                    payloadId: tpl.id,
                    extraParam: tpl.kind == .customPrompt ? "customPrompt" : nil,
                    containerPath: containerPath
                )
            ))
        }
        group.submenu = sub
        items.append(group)
    }

    private func appendPasteCutIfAvailable(
        to items: inout [NSMenuItem],
        location: MenuStrings.PasteLocation,
        containerPath: String,
        strings: MenuStrings
    ) {
        guard let cut = store.readCutClipboard(), !cut.filePaths.isEmpty else { return }
        items.append(makeItem(
            title: strings.pasteMoveTitle(count: cut.filePaths.count, location: location),
            icon: iconLoader.symbolIcon(.pasteCut, from: cachedMenuIconsDir),
            payload: CapturedCommandPayload(commandKind: .pasteCutFiles, containerPath: containerPath)
        ))
    }

    private func appendSendToItems(to items: inout [NSMenuItem], targetPaths: [String], strings: MenuStrings) {
        let home = SharedContainerStore.realUserHomeURL()
        let destinations = settings.sendTo.destinations
        guard !destinations.isEmpty else { return }

        if settings.sendTo.enableMoveTo {
            let moveMenu = NSMenuItem(title: strings.moveToGroup, action: nil, keyEquivalent: "")
            if settings.sendTo.showIcons {
                moveMenu.image = iconLoader.symbolIcon(.moveToGroup, from: cachedMenuIconsDir)
            }
            let sub = NSMenu(title: strings.moveToGroup)
            for dest in destinations {
                let resolvedPath = dest.resolvedURL(homeDirectory: home).path
                let icon = settings.sendTo.showIcons
                    ? iconLoader.icon(forFolderPath: resolvedPath, from: cachedMenuIconsDir)
                    : nil
                sub.addItem(makeItem(
                    title: dest.displayName,
                    icon: icon,
                    payload: CapturedCommandPayload(
                        commandKind: .moveToFolder,
                        payloadId: dest.id,
                        extraParam: resolvedPath,
                        targetPaths: targetPaths
                    )
                ))
            }
            moveMenu.submenu = sub
            items.append(moveMenu)
        }

        if settings.sendTo.enableCopyTo {
            let copyMenu = NSMenuItem(title: strings.copyToGroup, action: nil, keyEquivalent: "")
            if settings.sendTo.showIcons {
                copyMenu.image = iconLoader.symbolIcon(.copyToGroup, from: cachedMenuIconsDir)
            }
            let sub = NSMenu(title: strings.copyToGroup)
            for dest in destinations {
                let resolvedPath = dest.resolvedURL(homeDirectory: home).path
                let icon = settings.sendTo.showIcons
                    ? iconLoader.icon(forFolderPath: resolvedPath, from: cachedMenuIconsDir)
                    : nil
                sub.addItem(makeItem(
                    title: dest.displayName,
                    icon: icon,
                    payload: CapturedCommandPayload(
                        commandKind: .copyToFolder,
                        payloadId: dest.id,
                        extraParam: resolvedPath,
                        targetPaths: targetPaths
                    )
                ))
            }
            copyMenu.submenu = sub
            items.append(copyMenu)
        }
    }

    private func appendFavorites(to items: inout [NSMenuItem], strings: MenuStrings) {
        guard settings.favorites.enabled, !settings.favorites.items.isEmpty else { return }
        let home = SharedContainerStore.realUserHomeURL()

        let favMenu = NSMenuItem(title: strings.favoritesGroup, action: nil, keyEquivalent: "")
        if settings.favorites.showIcons {
            favMenu.image = iconLoader.symbolIcon(.favoritesGroup, from: cachedMenuIconsDir)
        }
        let sub = NSMenu(title: strings.favoritesGroup)
        for fav in settings.favorites.items {
            let resolvedPath = fav.resolvedURL(homeDirectory: home).path
            let icon = settings.favorites.showIcons
                ? iconLoader.icon(forFolderPath: resolvedPath, from: cachedMenuIconsDir)
                : nil
            sub.addItem(makeItem(
                title: fav.displayName,
                icon: icon,
                payload: CapturedCommandPayload(
                    commandKind: .openFavorite,
                    payloadId: fav.id,
                    extraParam: resolvedPath
                )
            ))
        }
        favMenu.submenu = sub
        items.append(favMenu)
    }

    private func appendFolderIconSubmenu(to items: inout [NSMenuItem], targetPaths: [String], strings: MenuStrings) {
        guard settings.folderIcons.enabledInContextMenu else { return }
        let menuItem = NSMenuItem(title: strings.folderIconGroup, action: nil, keyEquivalent: "")
        menuItem.image = iconLoader.symbolIcon(.folderIconGroup, from: cachedMenuIconsDir)
        let sub = NSMenu(title: strings.folderIconGroup)

        for preset in FolderIconPreset.builtInPresets.prefix(10) {
            let preview = iconLoader.icon(forPreset: preset, from: cachedMenuIconsDir)
            sub.addItem(makeItem(
                title: preset.name,
                icon: preview,
                payload: CapturedCommandPayload(
                    commandKind: .applyFolderIconPreset,
                    payloadId: preset.id,
                    targetPaths: targetPaths
                )
            ))
        }

        if !settings.folderIcons.customIcons.isEmpty {
            sub.addItem(.separator())
            for custom in settings.folderIcons.customIcons.prefix(6) {
                let icon = iconLoader.icon(forCustomIconId: custom.id, from: cachedMenuIconsDir)
                sub.addItem(makeItem(
                    title: custom.name,
                    icon: icon,
                    payload: CapturedCommandPayload(
                        commandKind: .applyCustomFolderIcon,
                        payloadId: custom.id,
                        extraParam: custom.relativePath,
                        targetPaths: targetPaths
                    )
                ))
            }
        }

        sub.addItem(.separator())
        sub.addItem(makeItem(
            title: strings.resetFolderIcon,
            icon: iconLoader.symbolIcon(.resetFolderIcon, from: cachedMenuIconsDir),
            payload: CapturedCommandPayload(commandKind: .resetFolderIcon, targetPaths: targetPaths)
        ))

        menuItem.submenu = sub
        items.append(menuItem)
    }

    private func appendImageConvertItems(to items: inout [NSMenuItem], targetPaths: [String], strings: MenuStrings) {
        guard settings.toolbox.items.contains(where: { $0.enabled && $0.kind == .convertImage }) else {
            return
        }
        let formats = [("PNG", "png"), ("JPEG", "jpg"), ("HEIC", "heic"), ("TIFF", "tiff"), ("BMP", "bmp")]
        let icon = settings.toolbox.showIcons
            ? iconLoader.symbolIcon(.convertImageGroup, from: cachedMenuIconsDir)
            : nil

        if settings.toolbox.mergeImageConvertSubmenu {
            let group = NSMenuItem(title: strings.convertImageGroup, action: nil, keyEquivalent: "")
            group.image = icon
            let sub = NSMenu(title: strings.convertImageGroup)
            for (label, ext) in formats {
                sub.addItem(makeItem(
                    title: "\(strings.convertToPrefix)\(label)",
                    icon: icon,
                    payload: CapturedCommandPayload(
                        commandKind: .convertImage,
                        extraParam: ext,
                        targetPaths: targetPaths
                    )
                ))
            }
            group.submenu = sub
            items.append(group)
        } else {
            for (label, ext) in formats {
                items.append(makeItem(
                    title: "\(strings.convertImagePrefix)\(label)",
                    icon: icon,
                    payload: CapturedCommandPayload(
                        commandKind: .convertImage,
                        extraParam: ext,
                        targetPaths: targetPaths
                    )
                ))
            }
        }
    }

    private func appendQuickNoteItem(
        to items: inout [NSMenuItem],
        targetPaths: [String],
        containerPath: String?,
        strings: MenuStrings
    ) {
        guard !targetPaths.isEmpty,
              let action = settings.toolbox.items.first(where: { $0.enabled && $0.kind == .quickNoteEditor }) else {
            return
        }

        // 仅当检测到本机已安装 QuickNote.app 时才在 Finder 右键菜单展示，避免未安装时出现无效入口
        guard QuickNoteLinkageHelper.locateQuickNoteAppURL(customPath: action.appPath) != nil else {
            return
        }

        let trimmed = action.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = (trimmed.isEmpty || trimmed == "用快捷笔记打开") ? strings.quickNoteOpen : trimmed
        let icon = settings.toolbox.showIcons ? iconLoader.symbolIcon(.quickNoteOpen, from: cachedMenuIconsDir) : nil
        items.append(makeItem(
            title: title,
            icon: icon,
            payload: CapturedCommandPayload(
                commandKind: .quickNoteOpen,
                payloadId: action.id,
                targetPaths: targetPaths,
                containerPath: containerPath
            )
        ))
    }

    private func appendQuickZipItems(
        to items: inout [NSMenuItem],
        targetPaths: [String],
        containerPath: String?,
        strings: MenuStrings
    ) {
        guard !targetPaths.isEmpty,
              let action = settings.toolbox.items.first(where: { $0.enabled && $0.kind == .quickZipArchive }) else {
            return
        }

        let showIcons = settings.toolbox.showIcons
        let isInstalled = QuickZipLinkageHelper.locateQuickZipAppURL(customPath: action.appPath) != nil
        guard isInstalled else {
            let icon = showIcons ? iconLoader.symbolIcon(.quickZipDownload, from: cachedMenuIconsDir) : nil
            items.append(makeItem(
                title: strings.quickZipNotInstalled,
                icon: icon,
                payload: CapturedCommandPayload(
                    commandKind: .quickZipInstallPrompt,
                    payloadId: action.id,
                    targetPaths: targetPaths,
                    containerPath: containerPath
                )
            ))
            return
        }

        let isSingleArchive = targetPaths.count == 1
            && QuickZipLinkageHelper.isArchiveURL(URL(fileURLWithPath: targetPaths[0]))
        let compressIcon = showIcons ? iconLoader.symbolIcon(.quickZipCompress, from: cachedMenuIconsDir) : nil
        let extractIcon = showIcons ? iconLoader.symbolIcon(.quickZipExtract, from: cachedMenuIconsDir) : nil
        let browseIcon = showIcons ? iconLoader.symbolIcon(.quickZipBrowse, from: cachedMenuIconsDir) : nil

        var built: [NSMenuItem] = []
        if isSingleArchive {
            built.append(makeItem(
                title: strings.quickZipExtractHere,
                icon: extractIcon,
                payload: CapturedCommandPayload(
                    commandKind: .quickZipExtractHere,
                    payloadId: action.id,
                    targetPaths: targetPaths,
                    containerPath: containerPath
                )
            ))
            built.append(makeItem(
                title: strings.quickZipExtractToSubfolder,
                icon: extractIcon,
                payload: CapturedCommandPayload(
                    commandKind: .quickZipExtractToSubfolder,
                    payloadId: action.id,
                    targetPaths: targetPaths,
                    containerPath: containerPath
                )
            ))
            built.append(makeItem(
                title: strings.quickZipExtractToFolder,
                icon: extractIcon,
                payload: CapturedCommandPayload(
                    commandKind: .quickZipExtractToFolder,
                    payloadId: action.id,
                    targetPaths: targetPaths,
                    containerPath: containerPath
                )
            ))
            built.append(makeItem(
                title: strings.quickZipBrowse,
                icon: browseIcon,
                payload: CapturedCommandPayload(
                    commandKind: .quickZipBrowse,
                    payloadId: action.id,
                    targetPaths: targetPaths,
                    containerPath: containerPath
                )
            ))
            built.append(.separator())
        }

        built.append(makeItem(
            title: strings.quickZipCompressHere,
            icon: compressIcon,
            payload: CapturedCommandPayload(
                commandKind: .quickZipCompressHere,
                payloadId: action.id,
                targetPaths: targetPaths,
                containerPath: containerPath
            )
        ))
        built.append(makeItem(
            title: strings.quickZipCompressToFolder,
            icon: compressIcon,
            payload: CapturedCommandPayload(
                commandKind: .quickZipCompressToFolder,
                payloadId: action.id,
                targetPaths: targetPaths,
                containerPath: containerPath
            )
        ))
        built.append(makeItem(
            title: strings.quickZipCompressCustom,
            icon: compressIcon,
            payload: CapturedCommandPayload(
                commandKind: .quickZipCompressCustom,
                payloadId: action.id,
                targetPaths: targetPaths,
                containerPath: containerPath
            )
        ))

        if settings.toolbox.mergeQuickZipSubmenu {
            let trimmed = action.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
            let groupTitle = (trimmed.isEmpty || trimmed == "快捷压缩 / 解压") ? strings.quickZipGroup : trimmed
            let group = NSMenuItem(title: groupTitle, action: nil, keyEquivalent: "")
            if showIcons {
                group.image = iconLoader.symbolIcon(.quickZipGroup, from: cachedMenuIconsDir)
            }
            let sub = NSMenu(title: groupTitle)
            built.forEach { sub.addItem($0) }
            group.submenu = sub
            items.append(group)
        } else {
            items.append(contentsOf: built.filter { !$0.isSeparatorItem })
        }
    }

    private func appendToolboxItems(
        to items: inout [NSMenuItem],
        kinds: [ToolboxActionKind],
        targetPaths: [String],
        containerPath: String?,
        isDirectory: Bool,
        isImage: Bool,
        isMulti: Bool,
        strings: MenuStrings
    ) {
        let allowedSet = Set(kinds)
        let activeItems = settings.toolbox.items.filter { item in
            guard item.enabled,
                  item.kind != .openApp,
                  item.kind != .convertImage,
                  item.kind != .quickZipArchive,
                  item.kind != .quickNoteEditor else { return false }
            guard allowedSet.contains(item.kind) else { return false }
            if item.kind == .setWallpaper && (!isImage || isMulti) { return false }
            if item.kind == .dissolveFolder && (!isDirectory || isMulti) { return false }
            return true
        }
        guard !activeItems.isEmpty else { return }

        var built: [NSMenuItem] = []
        for action in activeItems {
            if action.kind == .fileInfo, !isMulti, let singlePath = targetPaths.first {
                built.append(makeQuickFileInfoSubmenuItem(
                    title: action.displayName,
                    action: action,
                    targetPath: singlePath,
                    containerPath: containerPath,
                    isDirectory: isDirectory,
                    strings: strings
                ))
                continue
            }

            guard let commandKind = mapToolboxKind(action.kind) else { continue }
            let icon = settings.toolbox.showIcons
                ? iconLoader.icon(forToolbox: action, from: cachedMenuIconsDir)
                : nil
            built.append(makeItem(
                title: action.displayName,
                icon: icon,
                payload: CapturedCommandPayload(
                    commandKind: commandKind,
                    payloadId: action.id,
                    extraParam: action.optionValue,
                    targetPaths: targetPaths,
                    containerPath: containerPath
                )
            ))
        }

        if settings.toolbox.mergeFileActionsSubmenu, built.count > 1 {
            let group = NSMenuItem(title: strings.toolboxGroup, action: nil, keyEquivalent: "")
            if settings.toolbox.showIcons {
                group.image = iconLoader.symbolIcon(.toolboxGroup, from: cachedMenuIconsDir)
            }
            let sub = NSMenu(title: strings.toolboxGroup)
            built.forEach { sub.addItem($0) }
            group.submenu = sub
            items.append(group)
        } else {
            items.append(contentsOf: built)
        }
    }

    private func makeQuickFileInfoSubmenuItem(
        title: String,
        action: ToolboxActionItem,
        targetPath: String,
        containerPath: String?,
        isDirectory: Bool,
        strings: MenuStrings
    ) -> NSMenuItem {
        let parentItem = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        if settings.toolbox.showIcons {
            parentItem.image = iconLoader.icon(forToolbox: action, from: cachedMenuIconsDir)
        }

        let sub = NSMenu(title: title)
        let url = URL(fileURLWithPath: targetPath)
        let name = url.lastPathComponent.isEmpty ? targetPath : url.lastPathComponent
        let attrs = try? FileManager.default.attributesOfItem(atPath: targetPath)
        let copyIcon = settings.toolbox.showIcons
            ? iconLoader.symbolIcon(.infoCopyField, from: cachedMenuIconsDir)
            : nil

        sub.addItem(makeItem(
            title: "\(strings.infoNamePrefix)\(name)\(strings.infoClickToCopySuffix)",
            icon: copyIcon,
            payload: CapturedCommandPayload(commandKind: .copyText, extraParam: name)
        ))

        if isDirectory {
            sub.addItem(makeItem(
                title: strings.infoSizeFolder,
                icon: copyIcon,
                payload: CapturedCommandPayload(
                    commandKind: .fileInfo,
                    payloadId: action.id,
                    targetPaths: [targetPath],
                    containerPath: containerPath
                )
            ))
        } else if let sizeNum = attrs?[.size] as? NSNumber {
            let formatted = ByteCountFormatter.string(fromByteCount: sizeNum.int64Value, countStyle: .file)
            sub.addItem(makeItem(
                title: "\(strings.infoSizePrefix)\(formatted)（\(sizeNum.int64Value) B）",
                icon: copyIcon,
                payload: CapturedCommandPayload(commandKind: .copyText, extraParam: "\(formatted) (\(sizeNum.int64Value) bytes)")
            ))
        }

        if let modified = attrs?[.modificationDate] as? Date {
            let dateStr = Self.infoDateFormatter.string(from: modified)
            sub.addItem(makeItem(
                title: "\(strings.infoModifiedPrefix)\(dateStr)",
                icon: copyIcon,
                payload: CapturedCommandPayload(commandKind: .copyText, extraParam: dateStr)
            ))
        }

        if let perms = (attrs?[.posixPermissions] as? NSNumber)?.intValue {
            let permStr = String(format: "%04o", perms)
            sub.addItem(makeItem(
                title: "\(strings.infoPermsPrefix)\(permStr)",
                icon: copyIcon,
                payload: CapturedCommandPayload(commandKind: .copyText, extraParam: permStr)
            ))
        }

        sub.addItem(makeItem(
            title: "\(strings.infoPathPrefix)\(targetPath)",
            icon: copyIcon,
            payload: CapturedCommandPayload(commandKind: .copyPath, targetPaths: [targetPath], containerPath: containerPath)
        ))

        sub.addItem(.separator())
        sub.addItem(makeItem(
            title: strings.infoFullDetails,
            icon: settings.toolbox.showIcons ? iconLoader.symbolIcon(.infoDetail, from: cachedMenuIconsDir) : nil,
            payload: CapturedCommandPayload(
                commandKind: .fileInfo,
                payloadId: action.id,
                targetPaths: [targetPath],
                containerPath: containerPath
            )
        ))

        parentItem.submenu = sub
        return parentItem
    }

    private func mapToolboxKind(_ kind: ToolboxActionKind) -> ExtensionCommandKind? {
        switch kind {
        case .openApp: return .openApp
        case .quickNoteEditor: return nil
        case .quickZipArchive: return nil
        case .copyPath: return .copyPath
        case .copyFilename: return .copyFilename
        case .addFavorite: return .addFavorite
        case .fileInfo: return .fileInfo
        case .newFolderWithSelection: return .newFolderWithSelection
        case .cutFiles: return .cutFiles
        case .dissolveFolder: return .dissolveFolder
        case .airDrop: return .airDrop
        case .sendAliasToDesktop: return .sendAliasToDesktop
        case .setWallpaper: return .setWallpaper
        case .printFile: return .printFile
        case .convertImage: return nil
        case .grantWritePermission: return .grantWritePermission
        case .toggleHidden: return .toggleHidden
        case .permanentDelete: return .permanentDelete
        }
    }

    private func makeItem(title: String, icon: NSImage?, payload: CapturedCommandPayload) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: #selector(handleMenuAction(_:)), keyEquivalent: "")
        item.target = self
        item.image = icon
        let template = MenuPayloadTemplate(
            commandKind: payload.commandKind,
            payloadId: payload.payloadId,
            extraParam: payload.extraParam,
            targetPaths: payload.targetPaths,
            containerPath: payload.containerPath
        )
        item.tag = payloadRegistry.register(title: title, template: template)
        item.representedObject = payload
        return item
    }

    @objc private func handleMenuAction(_ sender: NSMenuItem) {
        let resolvedTemplate: MenuPayloadTemplate?
        if let hit = payloadRegistry.resolve(tag: sender.tag, title: sender.title) {
            resolvedTemplate = hit
        } else if let payload = sender.representedObject as? CapturedCommandPayload {
            resolvedTemplate = MenuPayloadTemplate(
                commandKind: payload.commandKind,
                payloadId: payload.payloadId,
                extraParam: payload.extraParam,
                targetPaths: payload.targetPaths,
                containerPath: payload.containerPath
            )
        } else {
            resolvedTemplate = nil
        }

        guard let baseTemplate = resolvedTemplate else {
            store.appendTelemetryEvent(ProbeTelemetryEvent(
                source: "finderSync",
                menuKind: "click",
                targetKind: "unknown",
                selectionCount: 0,
                targetEmpty: true,
                actionId: nil,
                outcome: "missingPayload",
                detail: "tag=\(sender.tag)"
            ))
            return
        }

        var targetPaths = baseTemplate.targetPaths
        var containerPath = baseTemplate.containerPath
        if targetPaths.isEmpty,
           containerPath == nil,
           baseTemplate.commandKind != .openSettings,
           baseTemplate.commandKind != .openFavorite {
            let controller = FIFinderSyncController.default()
            let selected = controller.selectedItemURLs() ?? []
            let targeted = controller.targetedURL()
            if !selected.isEmpty {
                targetPaths = selected.map(\.path)
                containerPath = selected.first?.deletingLastPathComponent().path
            } else if let targeted {
                containerPath = targeted.path
            }
        }

        let finalTemplate = MenuPayloadTemplate(
            commandKind: baseTemplate.commandKind,
            payloadId: baseTemplate.payloadId,
            extraParam: baseTemplate.extraParam,
            targetPaths: targetPaths,
            containerPath: containerPath
        )
        let command = finalTemplate.makeCommand()

        do {
            try queue.enqueueCommand(command)
        } catch {
            store.appendTelemetryEvent(ProbeTelemetryEvent(
                source: "finderSync",
                menuKind: "click",
                targetKind: finalTemplate.commandKind.rawValue,
                selectionCount: finalTemplate.targetPaths.count,
                targetEmpty: finalTemplate.targetPaths.isEmpty,
                actionId: finalTemplate.payloadId,
                outcome: "enqueueFailed",
                detail: error.localizedDescription
            ))
            return
        }

        DistributedNotificationCenter.default().postNotificationName(
            FrostClickConstants.handoffRequestedNotification,
            object: command.requestId,
            userInfo: nil,
            deliverImmediately: true
        )

        var components = URLComponents()
        components.scheme = FrostClickConstants.urlScheme
        components.host = FrostClickConstants.handoffHost
        components.queryItems = [URLQueryItem(name: "id", value: command.requestId)]
        guard let handoffURL = components.url else { return }

        let openHostSilently = {
            let config = NSWorkspace.OpenConfiguration()
            config.activates = false
            config.hides = true
            NSWorkspace.shared.open(handoffURL, configuration: config, completionHandler: nil)
        }

        let hostRunning = !NSRunningApplication.runningApplications(
            withBundleIdentifier: FrostClickConstants.hostBundleIdentifier
        ).isEmpty

        if hostRunning {
            // Host consumes commands via kqueue / DistributedNotificationCenter in < 10 ms.
            // Only fall back to silent URL open if still unclaimed after a short grace period.
            let requestId = command.requestId
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.35) { [weak self] in
                guard self?.queue.isRequestPending(requestId: requestId) == true else { return }
                openHostSilently()
            }
        } else {
            openHostSilently()
        }
    }

    // MARK: - Context Resolution

    private func resolveScene(
        menuKind: FIMenuKind,
        targetedURL: URL?,
        selectedURLs: [URL]
    ) -> FinderSelectionScene {
        if menuKind == .contextualMenuForContainer {
            if let targetedURL {
                return .containerEmpty(container: targetedURL)
            }
            return .noTarget
        }

        let effective: [URL]
        if !selectedURLs.isEmpty {
            effective = selectedURLs
        } else if let targetedURL, menuKind == .contextualMenuForItems {
            effective = [targetedURL]
        } else {
            effective = []
        }

        if effective.isEmpty {
            if let targetedURL {
                return .containerEmpty(container: targetedURL)
            }
            return .noTarget
        }

        if effective.count == 1 {
            let single = effective[0]
            let parent = single.deletingLastPathComponent()
            if isRealFolder(single) {
                return .singleFolder(folder: single, parent: parent)
            }
            return .singleFile(file: single, parent: parent)
        }

        let allFolders = effective.allSatisfy { isRealFolder($0) }
        let allImages = effective.allSatisfy { isImageFile($0) }
        return .multiSelect(items: effective, allFolders: allFolders, allImages: allImages)
    }

    private func isRealFolder(_ url: URL) -> Bool {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue else {
            return false
        }
        return url.pathExtension.lowercased() != "app"
    }

    private func isImageFile(_ url: URL) -> Bool {
        guard !isRealFolder(url) else { return false }
        let ext = url.pathExtension.lowercased()
        return !ext.isEmpty && Self.imageExtensions.contains(ext)
    }

    private static func isTerminalApp(_ appPath: String) -> Bool {
        terminalAppSuffixes.contains { appPath.hasSuffix($0) }
    }

    private func resolvedLocalePreference() -> LocalePreference {
        switch settings.general.language {
        case .en: return .en
        case .zhHans: return .zhHans
        case .system: return FrostClickLocalization.currentSystemPreference()
        }
    }
}
