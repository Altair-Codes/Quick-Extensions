import Cocoa
import FinderSync
import UniformTypeIdentifiers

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
    private let store = SharedContainerStore()
    private lazy var queue = RequestHandoffQueue(store: store)
    private var settings: FrostClickSettings = .defaultSettings()
    private var lastSettingsMtime: Date?
    private var observerTokens: [NSObjectProtocol] = []

    override init() {
        super.init()
        reloadSettingsAndScopes(force: true)

        let dnc = DistributedNotificationCenter.default()
        observerTokens.append(dnc.addObserver(
            forName: FrostClickConstants.configUpdatedNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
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
        let mtime = store.settingsModificationDate()
        if !force, let mtime, let lastSettingsMtime, mtime <= lastSettingsMtime {
            return
        }
        if let loaded = store.readSettings() {
            settings = loaded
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
        resolvedLocalePreference() == .en ? "FrostClick quick actions" : "霜键快捷操作"
    }

    override var toolbarItemImage: NSImage {
        NSImage(systemSymbolName: "cursorarrow.click.2", accessibilityDescription: toolbarItemName)
            ?? NSImage(named: NSImage.actionTemplateName)
            ?? NSImage()
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        reloadSettingsAndScopes(force: false)

        let controller = FIFinderSyncController.default()
        let targetedURL = controller.targetedURL()
        let selectedURLs = controller.selectedItemURLs() ?? []
        let scene = resolveScene(menuKind: menuKind, targetedURL: targetedURL, selectedURLs: selectedURLs)

        let rootMenu = NSMenu(title: toolbarItemName)
        var topItems: [NSMenuItem] = []

        switch scene {
        case let .containerEmpty(container):
            appendOpenApps(to: &topItems, targetPaths: [container.path], containerPath: container.path, forFile: false)
            appendNewFileItems(to: &topItems, containerPath: container.path)
            if let cut = store.readCutClipboard(), !cut.filePaths.isEmpty {
                topItems.append(makeItem(
                    title: "粘贴移动 \(cut.filePaths.count) 个剪切项目到此处",
                    icon: FolderIconRenderer.menuSymbolIcon("doc.on.clipboard.fill", tint: .systemOrange),
                    payload: CapturedCommandPayload(commandKind: .pasteCutFiles, containerPath: container.path)
                ))
            }
            appendFavorites(to: &topItems)
            appendToolboxItems(
                to: &topItems,
                kinds: [.copyPath, .addFavorite, .fileInfo],
                targetPaths: [container.path],
                containerPath: container.path,
                isDirectory: true,
                isImage: false,
                isMulti: false
            )

        case let .singleFolder(folder, parent):
            appendOpenApps(to: &topItems, targetPaths: [folder.path], containerPath: folder.path, forFile: false)
            appendNewFileItems(to: &topItems, containerPath: folder.path)
            appendSendToItems(to: &topItems, targetPaths: [folder.path])
            appendFavorites(to: &topItems)
            appendFolderIconSubmenu(to: &topItems, targetPaths: [folder.path])
            appendToolboxItems(
                to: &topItems,
                kinds: [
                    .copyPath, .copyFilename, .addFavorite, .fileInfo,
                    .cutFiles, .dissolveFolder, .airDrop, .sendAliasToDesktop,
                    .grantWritePermission, .toggleHidden, .permanentDelete,
                ],
                targetPaths: [folder.path],
                containerPath: parent.path,
                isDirectory: true,
                isImage: false,
                isMulti: false
            )

        case let .singleFile(file, parent):
            let isImage = isImageFile(file)
            appendOpenApps(to: &topItems, targetPaths: [file.path], containerPath: parent.path, forFile: true)
            appendSendToItems(to: &topItems, targetPaths: [file.path])
            if isImage {
                appendImageConvertItems(to: &topItems, targetPaths: [file.path])
            }
            var allowed: [ToolboxActionKind] = [
                .fileInfo, .printFile, .airDrop, .copyFilename,
                .newFolderWithSelection, .cutFiles, .copyPath, .sendAliasToDesktop,
                .grantWritePermission, .toggleHidden, .permanentDelete,
            ]
            if isImage {
                allowed.insert(.setWallpaper, at: 3)
            }
            appendToolboxItems(
                to: &topItems,
                kinds: allowed,
                targetPaths: [file.path],
                containerPath: parent.path,
                isDirectory: false,
                isImage: isImage,
                isMulti: false
            )

        case let .multiSelect(items, allFolders, allImages):
            let paths = items.map(\.path)
            let parent = items.first?.deletingLastPathComponent().path
            appendSendToItems(to: &topItems, targetPaths: paths)
            if allImages {
                appendImageConvertItems(to: &topItems, targetPaths: paths)
            }
            if allFolders {
                appendFolderIconSubmenu(to: &topItems, targetPaths: paths)
            }
            appendToolboxItems(
                to: &topItems,
                kinds: [
                    .newFolderWithSelection, .cutFiles, .copyPath, .copyFilename,
                    .airDrop, .grantWritePermission, .toggleHidden, .permanentDelete,
                ],
                targetPaths: paths,
                containerPath: parent,
                isDirectory: allFolders,
                isImage: allImages,
                isMulti: true
            )

        case .noTarget:
            appendFavorites(to: &topItems)
            topItems.append(makeItem(
                title: "打开霜键设置…",
                icon: FolderIconRenderer.menuSymbolIcon("gearshape.fill", tint: .systemBlue),
                payload: CapturedCommandPayload(commandKind: .openSettings)
            ))
        }

        if settings.general.compactAllIntoSubmenu, !topItems.isEmpty {
            let parentItem = NSMenuItem(title: toolbarItemName, action: nil, keyEquivalent: "")
            parentItem.image = FolderIconRenderer.menuSymbolIcon("cursorarrow.click.2", tint: .systemCyan)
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
        forFile: Bool
    ) {
        let appActions = settings.toolbox.items.filter { $0.enabled && $0.kind == .openApp }
        guard !appActions.isEmpty else { return }

        var appMenuItems: [NSMenuItem] = []
        for action in appActions {
            guard let appPath = action.appPath, FileManager.default.fileExists(atPath: appPath) else {
                continue
            }
            // For Terminal/iTerm on a file, open its enclosing container directory.
            let isTerminal = appPath.hasSuffix("/Terminal.app") || appPath.hasSuffix("/iTerm.app")
            let effectiveTargets = (forFile && isTerminal) ? [containerPath] : targetPaths
            let icon = settings.toolbox.showIcons ? FolderIconRenderer.menuIcon(forToolbox: action) : nil
            appMenuItems.append(makeItem(
                title: action.displayName,
                icon: icon,
                payload: CapturedCommandPayload(
                    commandKind: .openApp,
                    payloadId: action.id,
                    extraParam: appPath,
                    targetPaths: effectiveTargets,
                    containerPath: containerPath
                )
            ))
        }

        guard !appMenuItems.isEmpty else { return }
        if settings.toolbox.mergeOpenAppSubmenu, appMenuItems.count > 1 {
            let group = NSMenuItem(title: "进入 App", action: nil, keyEquivalent: "")
            if settings.toolbox.showIcons {
                group.image = FolderIconRenderer.menuSymbolIcon("app.badge.fill", tint: .systemBlue)
            }
            let sub = NSMenu(title: "进入 App")
            appMenuItems.forEach { sub.addItem($0) }
            group.submenu = sub
            items.append(group)
        } else {
            items.append(contentsOf: appMenuItems)
        }
    }

    private func appendNewFileItems(to items: inout [NSMenuItem], containerPath: String) {
        let enabledTemplates = settings.newFile.templates.filter(\.enabled)
        guard !enabledTemplates.isEmpty else { return }

        let pinned = enabledTemplates.filter(\.pinToMainMenu)
        for tpl in pinned {
            let icon = settings.newFile.showIcons ? FolderIconRenderer.menuIcon(forTemplate: tpl) : nil
            let title = tpl.kind == .customPrompt ? tpl.name : "新建 \(tpl.name)"
            items.append(makeItem(
                title: title,
                icon: icon,
                payload: CapturedCommandPayload(
                    commandKind: .createNewFile,
                    payloadId: tpl.id,
                    containerPath: containerPath
                )
            ))
        }

        let group = NSMenuItem(title: "新建文件", action: nil, keyEquivalent: "")
        if settings.newFile.showIcons {
            group.image = FolderIconRenderer.menuSymbolIcon("doc.badge.plus", tint: .systemGreen)
        }
        let sub = NSMenu(title: "新建文件")
        for tpl in enabledTemplates {
            let icon = settings.newFile.showIcons ? FolderIconRenderer.menuIcon(forTemplate: tpl) : nil
            sub.addItem(makeItem(
                title: tpl.name,
                icon: icon,
                payload: CapturedCommandPayload(
                    commandKind: .createNewFile,
                    payloadId: tpl.id,
                    containerPath: containerPath
                )
            ))
        }
        group.submenu = sub
        items.append(group)
    }

    private func appendSendToItems(to items: inout [NSMenuItem], targetPaths: [String]) {
        let home = SharedContainerStore.realUserHomeURL()
        let destinations = settings.sendTo.destinations
        guard !destinations.isEmpty else { return }

        if settings.sendTo.enableMoveTo {
            let moveMenu = NSMenuItem(title: "移动文件到…", action: nil, keyEquivalent: "")
            if settings.sendTo.showIcons {
                moveMenu.image = FolderIconRenderer.menuSymbolIcon("arrow.right.doc.on.clipboard", tint: .systemBlue)
            }
            let sub = NSMenu(title: "移动文件到…")
            for dest in destinations {
                let resolvedPath = dest.resolvedURL(homeDirectory: home).path
                let icon = settings.sendTo.showIcons ? FolderIconRenderer.menuIcon(forFolderPath: resolvedPath) : nil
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
            let copyMenu = NSMenuItem(title: "复制文件到…", action: nil, keyEquivalent: "")
            if settings.sendTo.showIcons {
                copyMenu.image = FolderIconRenderer.menuSymbolIcon("doc.on.doc.fill", tint: .systemCyan)
            }
            let sub = NSMenu(title: "复制文件到…")
            for dest in destinations {
                let resolvedPath = dest.resolvedURL(homeDirectory: home).path
                let icon = settings.sendTo.showIcons ? FolderIconRenderer.menuIcon(forFolderPath: resolvedPath) : nil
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

    private func appendFavorites(to items: inout [NSMenuItem]) {
        guard settings.favorites.enabled, !settings.favorites.items.isEmpty else { return }
        let home = SharedContainerStore.realUserHomeURL()

        let favMenu = NSMenuItem(title: "常用目录", action: nil, keyEquivalent: "")
        if settings.favorites.showIcons {
            favMenu.image = FolderIconRenderer.menuSymbolIcon("heart.circle.fill", tint: .systemPink)
        }
        let sub = NSMenu(title: "常用目录")
        for fav in settings.favorites.items {
            let resolvedPath = fav.resolvedURL(homeDirectory: home).path
            let icon = settings.favorites.showIcons ? FolderIconRenderer.menuIcon(forFolderPath: resolvedPath) : nil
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

    private func appendFolderIconSubmenu(to items: inout [NSMenuItem], targetPaths: [String]) {
        guard settings.folderIcons.enabledInContextMenu else { return }
        let menuItem = NSMenuItem(title: "文件（夹）图标", action: nil, keyEquivalent: "")
        menuItem.image = FolderIconRenderer.menuSymbolIcon("folder.badge.gearshape", tint: .systemOrange)
        let sub = NSMenu(title: "文件（夹）图标")

        for preset in FolderIconPreset.builtInPresets.prefix(10) {
            let preview = FolderIconRenderer.renderFolderPresetIcon(preset, size: 16)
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
                var icon: NSImage?
                if let iconsDir = try? store.iconsDirectoryURL() {
                    let imgURL = iconsDir.appendingPathComponent(custom.relativePath)
                    if let loaded = NSImage(contentsOf: imgURL) {
                        icon = FolderIconRenderer.resized(loaded, to: 16)
                    }
                }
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
            title: "恢复默认图标",
            icon: FolderIconRenderer.menuSymbolIcon("arrow.uturn.backward.circle", tint: .secondaryLabelColor),
            payload: CapturedCommandPayload(commandKind: .resetFolderIcon, targetPaths: targetPaths)
        ))

        menuItem.submenu = sub
        items.append(menuItem)
    }

    private func appendImageConvertItems(to items: inout [NSMenuItem], targetPaths: [String]) {
        guard settings.toolbox.items.contains(where: { $0.enabled && $0.kind == .convertImage }) else {
            return
        }
        let formats = [("PNG", "png"), ("JPEG", "jpg"), ("HEIC", "heic"), ("TIFF", "tiff"), ("BMP", "bmp")]
        let icon = settings.toolbox.showIcons
            ? FolderIconRenderer.menuSymbolIcon("photo.badge.arrow.down", tint: .systemTeal)
            : nil

        if settings.toolbox.mergeImageConvertSubmenu {
            let group = NSMenuItem(title: "图片格式转换", action: nil, keyEquivalent: "")
            group.image = icon
            let sub = NSMenu(title: "图片格式转换")
            for (label, ext) in formats {
                sub.addItem(makeItem(
                    title: "转换为 \(label)",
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
                    title: "图片转换为 \(label)",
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

    private func appendToolboxItems(
        to items: inout [NSMenuItem],
        kinds: [ToolboxActionKind],
        targetPaths: [String],
        containerPath: String?,
        isDirectory: Bool,
        isImage: Bool,
        isMulti: Bool
    ) {
        let allowedSet = Set(kinds)
        let activeItems = settings.toolbox.items.filter { item in
            guard item.enabled, item.kind != .openApp, item.kind != .convertImage else { return false }
            guard allowedSet.contains(item.kind) else { return false }
            if item.kind == .setWallpaper && (!isImage || isMulti) { return false }
            if item.kind == .dissolveFolder && (!isDirectory || isMulti) { return false }
            return true
        }
        guard !activeItems.isEmpty else { return }

        var built: [NSMenuItem] = []
        for action in activeItems {
            guard let commandKind = mapToolboxKind(action.kind) else { continue }
            let icon = settings.toolbox.showIcons ? FolderIconRenderer.menuIcon(forToolbox: action) : nil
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
            let group = NSMenuItem(title: "文件（夹）工具箱", action: nil, keyEquivalent: "")
            if settings.toolbox.showIcons {
                group.image = FolderIconRenderer.menuSymbolIcon("square.grid.2x2.fill", tint: .systemPurple)
            }
            let sub = NSMenu(title: "文件（夹）工具箱")
            built.forEach { sub.addItem($0) }
            group.submenu = sub
            items.append(group)
        } else {
            items.append(contentsOf: built)
        }
    }

    private func mapToolboxKind(_ kind: ToolboxActionKind) -> ExtensionCommandKind? {
        switch kind {
        case .openApp: return .openApp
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
        item.representedObject = payload
        return item
    }

    @objc private func handleMenuAction(_ sender: NSMenuItem) {
        guard let payload = sender.representedObject as? CapturedCommandPayload else { return }

        let command = ExtensionHandoffCommand(
            commandKind: payload.commandKind,
            payloadId: payload.payloadId,
            extraParam: payload.extraParam,
            targetPaths: payload.targetPaths,
            containerPath: payload.containerPath
        )

        do {
            try queue.enqueueCommand(command)
        } catch {
            store.appendTelemetryEvent(ProbeTelemetryEvent(
                source: "finderSync",
                menuKind: "click",
                targetKind: payload.commandKind.rawValue,
                selectionCount: payload.targetPaths.count,
                targetEmpty: payload.targetPaths.isEmpty,
                actionId: payload.payloadId,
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

        let config = NSWorkspace.OpenConfiguration()
        config.activates = (payload.commandKind == .openSettings
            || payload.commandKind == .fileInfo
            || payload.commandKind == .permanentDelete
            || payload.commandKind == .dissolveFolder
            || payload.extraParam == "customPrompt")
        NSWorkspace.shared.open(handoffURL, configuration: config, completionHandler: nil)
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
        guard !ext.isEmpty, let utType = UTType(filenameExtension: ext) else { return false }
        return utType.conforms(to: .image)
    }

    private func resolvedLocalePreference() -> LocalePreference {
        switch settings.general.language {
        case .en: return .en
        case .zhHans: return .zhHans
        case .system: return FrostClickLocalization.currentSystemPreference()
        }
    }
}
