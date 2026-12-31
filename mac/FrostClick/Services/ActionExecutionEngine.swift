import AppKit
import CryptoKit
import Darwin
import Foundation
import UniformTypeIdentifiers

struct FileInfoItemDetails: Identifiable, Equatable {
    let id = UUID()
    let name: String
    let path: String
    let isDirectory: Bool
    let byteSize: UInt64
    let itemCount: Int?
    let typeDescription: String
    let createdAt: Date?
    let modifiedAt: Date?
    let posixPermissions: String
    let md5: String?
    let sha256: String?
}

@MainActor
final class ActionExecutionEngine {
    private let store: SharedContainerStore

    var onOpenSettings: (() -> Void)?
    var onShowFileInfo: (([FileInfoItemDetails]) -> Void)?
    var onAddFavoritePath: ((String) -> Void)?
    var onStatusUpdate: ((String, Bool) -> Void)?
    var onQuickZipAppPathUpdated: ((String) -> Void)?
    var onDisableQuickZipLinkage: (() -> Void)?
    var onQuickNoteAppPathUpdated: ((String) -> Void)?
    var onDisableQuickNoteLinkage: (() -> Void)?

    init(store: SharedContainerStore) {
        self.store = store
    }

    func execute(command: ExtensionHandoffCommand, settings: FrostClickSettings) {
        let targetURLs = command.targetPaths.map { URL(fileURLWithPath: $0) }
        let containerURL = command.containerPath.map { URL(fileURLWithPath: $0) }

        switch command.commandKind {
        case .createNewFile:
            handleCreateNewFile(payloadId: command.payloadId, containerURL: containerURL, targetURLs: targetURLs, settings: settings)
        case .moveToFolder:
            handleTransfer(to: command.extraParam, urls: targetURLs, move: true)
        case .copyToFolder:
            handleTransfer(to: command.extraParam, urls: targetURLs, move: false)
        case .openFavorite:
            if let path = command.extraParam {
                let url = URL(fileURLWithPath: path, isDirectory: true)
                NSWorkspace.shared.open(url)
                notify("已打开常用目录「\(url.lastPathComponent)」。", isError: false)
            }
        case .openApp:
            handleOpenApp(appPath: command.extraParam, urls: targetURLs, containerURL: containerURL)
        case .copyPath:
            handleCopyPath(urls: targetURLs, containerURL: containerURL)
        case .copyFilename:
            handleCopyFilename(urls: targetURLs)
        case .copyText:
            if let text = command.extraParam, !text.isEmpty {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
                notify("已拷贝到剪贴板。", isError: false)
            }
        case .addFavorite:
            if let path = targetURLs.first?.path ?? containerURL?.path {
                onAddFavoritePath?(path)
                notify("已添加到常用目录。", isError: false)
            }
        case .fileInfo:
            handleFileInfo(urls: targetURLs, containerURL: containerURL)
        case .newFolderWithSelection:
            handleNewFolderWithSelection(urls: targetURLs)
        case .cutFiles:
            handleCutFiles(urls: targetURLs)
        case .pasteCutFiles:
            handlePasteCutFiles(into: containerURL)
        case .dissolveFolder:
            handleDissolveFolder(urls: targetURLs)
        case .airDrop:
            if !targetURLs.isEmpty {
                NSSharingService(named: .sendViaAirDrop)?.perform(withItems: targetURLs)
                notify("已唤起隔空投送。", isError: false)
            }
        case .sendAliasToDesktop:
            handleSendAliasToDesktop(urls: targetURLs)
        case .setWallpaper:
            if let imageURL = targetURLs.first {
                handleSetWallpaper(imageURL)
            }
        case .printFile:
            if let fileURL = targetURLs.first {
                handlePrintFile(fileURL)
            }
        case .convertImage:
            if let ext = command.extraParam {
                handleConvertImages(targetURLs, toExtension: ext)
            }
        case .grantWritePermission:
            handleGrantWritePermission(urls: targetURLs)
        case .toggleHidden:
            handleToggleHidden(urls: targetURLs)
        case .permanentDelete:
            handlePermanentDelete(urls: targetURLs, requireConfirm: command.extraParam != "direct")
        case .applyFolderIconPreset:
            if let presetId = command.payloadId,
               let preset = FolderIconPreset.builtInPresets.first(where: { $0.id == presetId }) {
                let updated = FolderIconService.applyPreset(preset, to: targetURLs)
                notify("已为 \(updated) 个项目应用「\(preset.name)」图标。", isError: false)
            }
        case .applyCustomFolderIcon:
            if let rel = command.extraParam {
                let updated = FolderIconService.applyCustomIcon(relativePath: rel, to: targetURLs, store: store)
                notify("已为 \(updated) 个项目应用自定义图标。", isError: false)
            }
        case .resetFolderIcon:
            let updated = FolderIconService.resetIcon(on: targetURLs)
            notify("已恢复 \(updated) 个项目默认图标。", isError: false)
        case .quickZipCompressHere:
            handleQuickZipAction("compressHere", targetPaths: command.targetPaths, containerPath: command.containerPath, settings: settings)
        case .quickZipCompressToFolder:
            handleQuickZipAction("compressToFolder", targetPaths: command.targetPaths, containerPath: command.containerPath, settings: settings)
        case .quickZipCompressCustom:
            handleQuickZipAction("compressCustom", targetPaths: command.targetPaths, containerPath: command.containerPath, settings: settings)
        case .quickZipExtractHere:
            handleQuickZipAction("extractHere", targetPaths: command.targetPaths, containerPath: command.containerPath, settings: settings)
        case .quickZipExtractToSubfolder:
            handleQuickZipAction("extractToSubfolder", targetPaths: command.targetPaths, containerPath: command.containerPath, settings: settings)
        case .quickZipExtractToFolder:
            handleQuickZipAction("extractToFolder", targetPaths: command.targetPaths, containerPath: command.containerPath, settings: settings)
        case .quickZipBrowse:
            handleQuickZipAction("browseArchive", targetPaths: command.targetPaths, containerPath: command.containerPath, settings: settings)
        case .quickZipInstallPrompt:
            presentQuickZipInstallGuide()
        case .quickNoteOpen:
            handleQuickNoteOpen(targetPaths: command.targetPaths, containerPath: command.containerPath, settings: settings)
        case .quickNoteInstallPrompt:
            presentQuickNoteInstallGuide()
        case .openSettings:
            onOpenSettings?()
        }
    }

    // MARK: - Handlers

    private func handleCreateNewFile(
        payloadId: String?,
        containerURL: URL?,
        targetURLs: [URL],
        settings: FrostClickSettings
    ) {
        let dirURL: URL? = containerURL ?? targetURLs.first(where: { isDirectory($0) })
        guard let destDir = dirURL else {
            notify("未找到可新建文件的目标目录。", isError: true)
            return
        }

        guard let template = settings.newFile.templates.first(where: { $0.id == payloadId }) else {
            notify("未找到对应的文件模板。", isError: true)
            return
        }

        if template.kind == .customPrompt {
            NSApp.activate(ignoringOtherApps: true)
            let alert = NSAlert()
            alert.messageText = "自定义创建新文件"
            alert.informativeText = "目标目录：\(destDir.path)"
            alert.addButton(withTitle: "创建")
            alert.addButton(withTitle: "取消")
            let input = NSTextField(frame: NSRect(x: 0, y: 0, width: 300, height: 24))
            input.placeholderString = "例如 README.md 或 notes.txt"
            input.stringValue = "未命名.md"
            alert.accessoryView = input
            guard alert.runModal() == .alertFirstButtonReturn else { return }
            let rawName = input.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !rawName.isEmpty else { return }
            do {
                let createdURL = try OfficeTemplateFactory.createFile(
                    in: destDir,
                    template: template,
                    overrideFullName: rawName,
                    store: store
                )
                postCreateEffects(createdURL: createdURL, settings: settings)
            } catch {
                notify("创建文件失败：\(error.localizedDescription)", isError: true)
            }
            return
        }

        if template.kind == .text {
            let fd = Darwin.open(destDir.path, O_RDONLY | O_DIRECTORY | O_CLOEXEC)
            guard fd >= 0 else {
                notify("没有权限在该目录创建文件。", isError: true)
                return
            }
            defer { Darwin.close(fd) }

            let dto = TemplateDefDTO(
                id: template.id,
                label: template.name,
                stem: template.defaultStem,
                suffix: template.suffix,
                body: template.body,
                revealInFinder: settings.newFile.revealInFinder
            )
            switch FrostClickFFIBridge.createTextAtFD(dirFD: fd, template: dto) {
            case let .success(created):
                let createdURL = destDir.appendingPathComponent(created.filename, isDirectory: false)
                postCreateEffects(createdURL: createdURL, settings: settings)
            case let .failure(err):
                notify(FrostClickLocalization.localizedMessage(for: err), isError: true)
            }
        } else {
            do {
                let createdURL = try OfficeTemplateFactory.createFile(in: destDir, template: template, store: store)
                postCreateEffects(createdURL: createdURL, settings: settings)
            } catch {
                notify("创建文件失败：\(error.localizedDescription)", isError: true)
            }
        }
    }

    private func postCreateEffects(createdURL: URL, settings: FrostClickSettings) {
        if settings.newFile.playSound {
            NSSound(named: "Tink")?.play()
        }
        if settings.newFile.revealInFinder {
            NSWorkspace.shared.activateFileViewerSelecting([createdURL])
        }
        if settings.newFile.autoOpenAfterCreate {
            NSWorkspace.shared.open(createdURL)
        }
        notify("已创建「\(createdURL.lastPathComponent)」。", isError: false)
    }

    private func handleTransfer(to destPath: String?, urls: [URL], move: Bool) {
        guard let destPath, !urls.isEmpty else { return }
        let destDir = URL(fileURLWithPath: destPath, isDirectory: true)
        guard FileManager.default.fileExists(atPath: destDir.path) else {
            notify("目标目录不存在：\(destPath)", isError: true)
            return
        }

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var succeeded = 0
            var lastErr: String?

            for src in urls {
                let srcStd = src.standardizedFileURL.resolvingSymlinksInPath().path
                let dstStd = destDir.standardizedFileURL.resolvingSymlinksInPath().path
                if dstStd == srcStd || dstStd.hasPrefix(srcStd + "/") {
                    lastErr = "不能将文件夹复制到自身内部。"
                    continue
                }
                let uniqueDest = Self.uniqueDestinationURL(in: destDir, originalName: src.lastPathComponent)
                do {
                    if move {
                        try Self.safeMoveItem(from: src, to: uniqueDest)
                    } else {
                        try FileManager.default.copyItem(at: src, to: uniqueDest)
                    }
                    succeeded += 1
                } catch {
                    lastErr = error.localizedDescription
                }
            }

            DispatchQueue.main.async {
                if let lastErr, succeeded == 0 {
                    self?.notify(lastErr, isError: true)
                } else {
                    let verb = move ? "移动" : "复制"
                    self?.notify("已\(verb) \(succeeded) 项到「\(destDir.lastPathComponent)」。", isError: false)
                }
            }
        }
    }

    private func handleOpenApp(appPath: String?, urls: [URL], containerURL: URL?) {
        guard let appPath else { return }
        let appURL = URL(fileURLWithPath: appPath)
        guard FileManager.default.fileExists(atPath: appURL.path) else {
            notify("未找到应用：\(appPath)", isError: true)
            return
        }
        let targets = !urls.isEmpty ? urls : (containerURL.map { [$0] } ?? [])
        guard !targets.isEmpty else {
            NSWorkspace.shared.openApplication(at: appURL, configuration: NSWorkspace.OpenConfiguration())
            return
        }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.open(targets, withApplicationAt: appURL, configuration: config) { [weak self] _, err in
            DispatchQueue.main.async {
                if let err {
                    self?.notify("打开应用失败：\(err.localizedDescription)", isError: true)
                } else {
                    self?.notify("已使用 \(appURL.deletingPathExtension().lastPathComponent) 打开。", isError: false)
                }
            }
        }
    }

    private func handleCopyPath(urls: [URL], containerURL: URL?) {
        let items = !urls.isEmpty ? urls : (containerURL.map { [$0] } ?? [])
        guard !items.isEmpty else { return }
        let hasNewline = items.contains { $0.path.contains("\n") || $0.path.contains("\r") }
        let text = hasNewline ? items.map(\.absoluteString).joined(separator: "\n") : items.map(\.path).joined(separator: "\n")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        notify(hasNewline ? "路径含换行符，已改用 file:// URL 格式复制。" : "已拷贝 \(items.count) 项路径。", isError: false)
    }

    private func handleCopyFilename(urls: [URL]) {
        guard !urls.isEmpty else { return }
        let text = urls.map(\.lastPathComponent).joined(separator: "\n")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        notify("已拷贝 \(urls.count) 项名称。", isError: false)
    }

    private func handleFileInfo(urls: [URL], containerURL: URL?) {
        let items = !urls.isEmpty ? urls : (containerURL.map { [$0] } ?? [])
        guard !items.isEmpty else { return }

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let details: [FileInfoItemDetails] = items.map { url in
                let isDir = self?.isDirectory(url) ?? false
                let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
                let perms = (attrs?[.posixPermissions] as? NSNumber)?.intValue ?? 0
                let permString = String(format: "%04o", perms)
                let created = attrs?[.creationDate] as? Date
                let modified = attrs?[.modificationDate] as? Date

                var totalSize: UInt64 = (attrs?[.size] as? NSNumber)?.uint64Value ?? 0
                var subCount: Int?
                if isDir {
                    var count = 0
                    var sum: UInt64 = 0
                    if let en = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey]) {
                        for case let child as URL in en {
                            count += 1
                            if let rv = try? child.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
                               rv.isRegularFile == true {
                                sum += UInt64(rv.fileSize ?? 0)
                            }
                        }
                    }
                    totalSize = sum
                    subCount = count
                }

                var md5Hex: String?
                var sha256Hex: String?
                if !isDir && totalSize <= 64 * 1024 * 1024 {
                    (md5Hex, sha256Hex) = Self.streamingDigests(ofFileAt: url)
                }

                let typeDesc = (try? url.resourceValues(forKeys: [.localizedTypeDescriptionKey]).localizedTypeDescription) ?? (isDir ? "文件夹" : "文件")
                return FileInfoItemDetails(
                    name: url.lastPathComponent,
                    path: url.path,
                    isDirectory: isDir,
                    byteSize: totalSize,
                    itemCount: subCount,
                    typeDescription: typeDesc,
                    createdAt: created,
                    modifiedAt: modified,
                    posixPermissions: permString,
                    md5: md5Hex,
                    sha256: sha256Hex
                )
            }

            DispatchQueue.main.async {
                self?.onShowFileInfo?(details)
            }
        }
    }

    private func handleNewFolderWithSelection(urls: [URL]) {
        guard let first = urls.first else { return }
        let parent = first.deletingLastPathComponent()
        let baseName = urls.count == 1 ? first.deletingPathExtension().lastPathComponent : "新建文件夹"
        let destFolder = Self.uniqueDestinationURL(in: parent, originalName: baseName.isEmpty ? "新建文件夹" : baseName)

        do {
            try FileManager.default.createDirectory(at: destFolder, withIntermediateDirectories: false)
            for src in urls {
                let target = Self.uniqueDestinationURL(in: destFolder, originalName: src.lastPathComponent)
                try Self.safeMoveItem(from: src, to: target)
            }
            NSWorkspace.shared.activateFileViewerSelecting([destFolder])
            notify("已新建「\(destFolder.lastPathComponent)」并移入 \(urls.count) 项。", isError: false)
        } catch {
            notify("新建文件夹失败：\(error.localizedDescription)", isError: true)
        }
    }

    private func handleCutFiles(urls: [URL]) {
        guard !urls.isEmpty else { return }
        let state = CutClipboardState(filePaths: urls.map(\.path))
        try? store.writeCutClipboardAtomically(state)
        notify("已剪切 \(urls.count) 个项目，在目标文件夹空白处右键即可粘贴移动。", isError: false)
    }

    private func handlePasteCutFiles(into containerURL: URL?) {
        guard let destDir = containerURL, let cut = store.readCutClipboard() else {
            notify("没有可粘贴的剪切项目（或已超过 30 分钟过期）。", isError: true)
            return
        }
        let urls = cut.filePaths.map { URL(fileURLWithPath: $0) }
        handleTransfer(to: destDir.path, urls: urls, move: true)
        try? store.writeCutClipboardAtomically(nil)
    }

    private func handleDissolveFolder(urls: [URL]) {
        guard let folder = urls.first, isDirectory(folder) else { return }
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "确定解散文件夹「\(folder.lastPathComponent)」？"
        alert.informativeText = "文件夹内的所有项目将被移动到上一级目录，空文件夹将被移入废纸篓。"
        alert.addButton(withTitle: "解散文件夹")
        alert.addButton(withTitle: "取消")
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        let parent = folder.deletingLastPathComponent()
        do {
            let children = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            for child in children {
                let target = Self.uniqueDestinationURL(in: parent, originalName: child.lastPathComponent)
                try Self.safeMoveItem(from: child, to: target)
            }
            try FileManager.default.trashItem(at: folder, resultingItemURL: nil)
            notify("已解散「\(folder.lastPathComponent)」，移出 \(children.count) 项。", isError: false)
        } catch {
            notify("解散文件夹失败：\(error.localizedDescription)", isError: true)
        }
    }

    private func handleSendAliasToDesktop(urls: [URL]) {
        let desktop = SharedContainerStore.realUserHomeURL().appendingPathComponent("Desktop", isDirectory: true)
        var created = 0
        for src in urls {
            let aliasURL = Self.uniqueDestinationURL(in: desktop, originalName: "\(src.lastPathComponent) 替身")
            if let bookmark = try? src.bookmarkData(
                options: [.suitableForBookmarkFile],
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            ) {
                if (try? URL.writeBookmarkData(bookmark, to: aliasURL)) != nil {
                    created += 1
                }
            }
        }
        notify("已在桌面创建 \(created) 个替身。", isError: false)
    }

    private func handleSetWallpaper(_ imageURL: URL) {
        var applied = 0
        for screen in NSScreen.screens {
            if (try? NSWorkspace.shared.setDesktopImageURL(imageURL, for: screen, options: [:])) != nil {
                applied += 1
            }
        }
        notify("已将「\(imageURL.lastPathComponent)」设为桌面墙纸（\(applied) 块屏幕）。", isError: false)
    }

    private func handlePrintFile(_ fileURL: URL) {
        NSApp.activate(ignoringOtherApps: true)
        if let image = NSImage(contentsOf: fileURL) {
            let imageView = NSImageView(frame: NSRect(origin: .zero, size: image.size))
            imageView.image = image
            NSPrintOperation(view: imageView).run()
            return
        }
        if let text = try? String(contentsOf: fileURL, encoding: .utf8) {
            let textView = NSTextView(frame: NSRect(x: 0, y: 0, width: 520, height: 700))
            textView.string = text
            NSPrintOperation(view: textView).run()
            return
        }
        NSWorkspace.shared.open(fileURL)
    }

    private func handleConvertImages(_ urls: [URL], toExtension ext: String) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var converted = 0
            for src in urls {
                let parent = src.deletingLastPathComponent()
                let stem = src.deletingPathExtension().lastPathComponent
                let dest = Self.uniqueDestinationURL(in: parent, originalName: "\(stem).\(ext)")

                let proc = Process()
                proc.executableURL = URL(fileURLWithPath: "/usr/bin/sips")
                proc.arguments = ["-s", "format", Self.sipsFormatName(for: ext), src.path, "--out", dest.path]
                proc.standardOutput = Pipe()
                proc.standardError = Pipe()
                if (try? proc.run()) != nil {
                    proc.waitUntilExit()
                    if proc.terminationStatus == 0 {
                        converted += 1
                    }
                }
            }
            DispatchQueue.main.async {
                self?.notify("已完成 \(converted) 张图片转换为 \(ext.uppercased())。", isError: false)
            }
        }
    }

    private func handleGrantWritePermission(urls: [URL]) {
        var updated = 0
        for url in urls {
            if let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
               let perm = (attrs[.posixPermissions] as? NSNumber)?.intValue {
                let newPerm = perm | 0o200
                if (try? FileManager.default.setAttributes([.posixPermissions: newPerm], ofItemAtPath: url.path)) != nil {
                    updated += 1
                }
            }
        }
        notify("已为 \(updated) 个项目赋予当前用户写入权限。", isError: false)
    }

    private func handleToggleHidden(urls: [URL]) {
        var updated = 0
        for var url in urls {
            var rv = URLResourceValues()
            let currentHidden = (try? url.resourceValues(forKeys: [.isHiddenKey]).isHidden) ?? false
            rv.isHidden = !currentHidden
            if (try? url.setResourceValues(rv)) != nil {
                updated += 1
            }
        }
        notify("已切换 \(updated) 个项目的隐藏属性。", isError: false)
    }

    private func handlePermanentDelete(urls: [URL], requireConfirm: Bool) {
        guard !urls.isEmpty else { return }
        if requireConfirm {
            NSApp.activate(ignoringOtherApps: true)
            let alert = NSAlert()
            alert.alertStyle = .critical
            alert.messageText = "彻底删除 \(urls.count) 个项目？"
            let names = urls.prefix(5).map(\.lastPathComponent).joined(separator: "、")
            alert.informativeText = "此操作不会经过废纸篓且无法恢复：\(names)\(urls.count > 5 ? " 等" : "")"
            alert.addButton(withTitle: "彻底删除")
            alert.addButton(withTitle: "取消")
            guard alert.runModal() == .alertFirstButtonReturn else { return }
        }

        var deleted = 0
        for url in urls {
            if (try? FileManager.default.removeItem(at: url)) != nil {
                deleted += 1
            }
        }
        notify("已彻底删除 \(deleted) 个项目。", isError: false)
    }

    // MARK: - QuickZip Linkage

    private func handleQuickZipAction(
        _ actionKind: String,
        targetPaths: [String],
        containerPath: String?,
        settings: FrostClickSettings
    ) {
        let customPath = settings.toolbox.items.first(where: { $0.kind == .quickZipArchive })?.appPath
        guard let quickZipAppURL = QuickZipLinkageHelper.locateQuickZipAppURL(customPath: customPath) else {
            presentQuickZipInstallGuide()
            return
        }

        let launchURL: URL
        let directURL = QuickZipLinkageHelper.buildActionURL(
            action: actionKind,
            targetPaths: targetPaths,
            containerPath: containerPath
        )
        if targetPaths.count > 30 || directURL == nil || (directURL?.absoluteString.count ?? 0) > 6000 {
            do {
                launchURL = try QuickZipLinkageHelper.enqueueFileHandoffToQuickZip(
                    action: actionKind,
                    targetPaths: targetPaths,
                    containerPath: containerPath
                )
            } catch {
                notify("写入快捷压缩交接任务失败：\(error.localizedDescription)", isError: true)
                return
            }
        } else if let directURL {
            launchURL = directURL
        } else {
            notify("无法构建快捷压缩调用链接。", isError: true)
            return
        }

        let needsForeground = (actionKind == "browseArchive" || actionKind == "compressCustom")
        let config = NSWorkspace.OpenConfiguration()
        config.activates = needsForeground
        config.hides = !needsForeground

        NSWorkspace.shared.open([launchURL], withApplicationAt: quickZipAppURL, configuration: config) { [weak self] _, err in
            DispatchQueue.main.async {
                if let err {
                    self?.notify("调用快捷压缩失败：\(err.localizedDescription)", isError: true)
                } else {
                    self?.notify("已交由「快捷压缩」处理 \(max(1, targetPaths.count)) 个项目。", isError: false)
                }
            }
        }
    }

    func presentQuickZipInstallGuide() {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = "尚未安装「快捷压缩 (QuickZip)」"
        alert.informativeText = """
        右键压缩、加密、分卷与解压功能由配套开源应用「快捷压缩 (QuickZip)」提供：

        • 支持 ZIP / 7z / RAR / TAR 与多卷分卷压缩包
        • 支持 WinZip AES-256 密码加密与后台静默压缩/解压
        • 纯本地离线运行，安装后自动与快捷扩展双向联动

        官方下载页：\(FrostClickConstants.quickZipReleasesURL)
        """
        alert.addButton(withTitle: "前往下载 QuickZip…")
        alert.addButton(withTitle: "手动定位 QuickZip.app…")
        alert.addButton(withTitle: "暂不显示此菜单")
        alert.addButton(withTitle: "取消")

        let response = alert.runModal()
        switch response {
        case .alertFirstButtonReturn:
            if let url = URL(string: FrostClickConstants.quickZipReleasesURL) {
                NSWorkspace.shared.open(url)
            }
            notify("已打开快捷压缩官方下载页，安装后即可在右键菜单直接使用。", isError: false)
        case .alertSecondButtonReturn:
            let panel = NSOpenPanel()
            panel.canChooseFiles = true
            panel.canChooseDirectories = false
            panel.allowsMultipleSelection = false
            panel.allowedContentTypes = [.applicationBundle]
            panel.directoryURL = URL(fileURLWithPath: "/Applications")
            panel.prompt = "选择 QuickZip.app"
            if panel.runModal() == .OK, let appURL = panel.url {
                let bundleId = Bundle(url: appURL)?.bundleIdentifier
                if bundleId == FrostClickConstants.quickZipBundleIdentifier {
                    onQuickZipAppPathUpdated?(appURL.path)
                    notify("已关联快捷压缩：\(appURL.path)", isError: false)
                } else {
                    notify("所选应用并非快捷压缩（Bundle ID 应为 \(FrostClickConstants.quickZipBundleIdentifier)）。", isError: true)
                }
            }
        case .alertThirdButtonReturn:
            onDisableQuickZipLinkage?()
            notify("已关闭快捷压缩右键联动，可随时在「右键动作」重新开启。", isError: false)
        default:
            break
        }
    }

    // MARK: - QuickNote Linkage

    private func handleQuickNoteOpen(
        targetPaths: [String],
        containerPath: String?,
        settings: FrostClickSettings
    ) {
        let customPath = settings.toolbox.items.first(where: { $0.kind == .quickNoteEditor })?.appPath
        guard let quickNoteAppURL = QuickNoteLinkageHelper.locateQuickNoteAppURL(customPath: customPath) else {
            presentQuickNoteInstallGuide()
            return
        }

        let rawPaths = targetPaths.isEmpty ? (containerPath.map { [$0] } ?? []) : targetPaths
        let urls = rawPaths.map { URL(fileURLWithPath: $0) }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true

        if urls.isEmpty {
            NSWorkspace.shared.openApplication(at: quickNoteAppURL, configuration: config) { [weak self] _, err in
                DispatchQueue.main.async {
                    if let err {
                        self?.notify("打开快捷笔记失败：\(err.localizedDescription)", isError: true)
                    } else {
                        self?.notify("已打开「快捷笔记」。", isError: false)
                    }
                }
            }
            return
        }

        NSWorkspace.shared.open(urls, withApplicationAt: quickNoteAppURL, configuration: config) { [weak self] _, err in
            DispatchQueue.main.async {
                if let err {
                    self?.notify("用快捷笔记打开失败：\(err.localizedDescription)", isError: true)
                } else {
                    self?.notify("已使用「快捷笔记」打开 \(urls.count) 个项目。", isError: false)
                }
            }
        }
    }

    func presentQuickNoteInstallGuide() {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = "尚未安装「快捷笔记 (QuickNote)」"
        alert.informativeText = """
        右键快速打开文本、代码或项目文件夹功能由配套开源应用「快捷笔记 (QuickNote)」提供：

        • 极简液态玻璃双模式文本与代码编辑器，支持多栏对照与离线 Markdown 预览
        • 支持与快捷扩展双向同步常用保存目录
        • 纯本地离线运行，安装后自动启用双向联动

        官方下载页：\(FrostClickConstants.quickNoteReleasesURL)
        """
        alert.addButton(withTitle: "前往下载 QuickNote…")
        alert.addButton(withTitle: "手动定位 QuickNote.app…")
        alert.addButton(withTitle: "暂不启用此联动")
        alert.addButton(withTitle: "取消")

        let response = alert.runModal()
        switch response {
        case .alertFirstButtonReturn:
            if let url = URL(string: FrostClickConstants.quickNoteReleasesURL) {
                NSWorkspace.shared.open(url)
            }
            notify("已打开快捷笔记官方下载页，安装后即可在右键菜单直接使用。", isError: false)
        case .alertSecondButtonReturn:
            let panel = NSOpenPanel()
            panel.canChooseFiles = true
            panel.canChooseDirectories = false
            panel.allowsMultipleSelection = false
            panel.allowedContentTypes = [.applicationBundle]
            panel.directoryURL = URL(fileURLWithPath: "/Applications")
            panel.prompt = "选择 QuickNote.app"
            if panel.runModal() == .OK, let appURL = panel.url {
                let bundleId = Bundle(url: appURL)?.bundleIdentifier
                if bundleId == FrostClickConstants.quickNoteBundleIdentifier {
                    onQuickNoteAppPathUpdated?(appURL.path)
                    notify("已关联快捷笔记：\(appURL.path)", isError: false)
                } else {
                    notify("所选应用并非快捷笔记（Bundle ID 应为 \(FrostClickConstants.quickNoteBundleIdentifier)）。", isError: true)
                }
            }
        case .alertThirdButtonReturn:
            onDisableQuickNoteLinkage?()
            notify("已关闭快捷笔记右键联动，可随时在「右键动作」重新开启。", isError: false)
        default:
            break
        }
    }

    // MARK: - Helpers

    private nonisolated func isDirectory(_ url: URL) -> Bool {
        var isDir: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) && isDir.boolValue
    }

    private nonisolated static func uniqueDestinationURL(in directory: URL, originalName: String) -> URL {
        let candidate = directory.appendingPathComponent(originalName)
        if !FileManager.default.fileExists(atPath: candidate.path) {
            return candidate
        }
        let ext = (originalName as NSString).pathExtension
        let stem = (originalName as NSString).deletingPathExtension
        for idx in 2...999 {
            let nextName = ext.isEmpty ? "\(stem) \(idx)" : "\(stem) \(idx).\(ext)"
            let url = directory.appendingPathComponent(nextName)
            if !FileManager.default.fileExists(atPath: url.path) {
                return url
            }
        }
        return directory.appendingPathComponent("\(UUID().uuidString)-\(originalName)")
    }

    private nonisolated static func safeMoveItem(from src: URL, to dst: URL) throws {
        do {
            try FileManager.default.moveItem(at: src, to: dst)
        } catch {
            // Cross-volume fallback: copy first, verify destination exists, then remove source.
            try FileManager.default.copyItem(at: src, to: dst)
            guard FileManager.default.fileExists(atPath: dst.path) else {
                throw error
            }
            try FileManager.default.removeItem(at: src)
        }
    }

    private nonisolated static func sipsFormatName(for ext: String) -> String {
        switch ext.lowercased() {
        case "jpg", "jpeg": return "jpeg"
        case "heic": return "heic"
        case "tiff": return "tiff"
        case "bmp": return "bmp"
        default: return "png"
        }
    }

    private nonisolated static func streamingDigests(ofFileAt url: URL) -> (md5: String?, sha256: String?) {
        guard let handle = try? FileHandle(forReadingFrom: url) else {
            return (nil, nil)
        }
        defer { try? handle.close() }

        var md5Hasher = Insecure.MD5()
        var shaHasher = SHA256()
        let chunkSize = 1024 * 1024

        while true {
            let chunk: Data = autoreleasepool {
                (try? handle.read(upToCount: chunkSize)) ?? Data()
            }
            if chunk.isEmpty { break }
            md5Hasher.update(data: chunk)
            shaHasher.update(data: chunk)
        }

        let md5Hex = md5Hasher.finalize().map { String(format: "%02x", $0) }.joined()
        let shaHex = shaHasher.finalize().map { String(format: "%02x", $0) }.joined()
        return (md5Hex, shaHex)
    }

    private func notify(_ message: String, isError: Bool) {
        onStatusUpdate?(message, isError)
    }
}
