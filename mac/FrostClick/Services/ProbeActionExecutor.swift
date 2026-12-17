import AppKit
import Darwin
import Foundation

struct ExecutionSummary {
    let message: String
}

final class ProbeActionExecutor {
    private let bookmarkManager: ScopeBookmarkManager

    init(bookmarkManager: ScopeBookmarkManager) {
        self.bookmarkManager = bookmarkManager
    }

    func execute(
        envelope: HandoffEnvelope,
        latestSnapshot: ConfigSnapshotDTO,
        onOpenSettings: @escaping () -> Void,
        onChooseTarget: @escaping () -> Void
    ) -> Result<ExecutionSummary, FrostClickErrorDTO> {
        switch FrostClickFFIBridge.validateAction(request: envelope.request, latest: latestSnapshot) {
        case let .failure(err):
            return .failure(err)
        case let .success(plan):
            return runPlan(
                plan,
                envelope: envelope,
                onOpenSettings: onOpenSettings,
                onChooseTarget: onChooseTarget
            )
        }
    }

    private func runPlan(
        _ plan: ActionPlanDTO,
        envelope: HandoffEnvelope,
        onOpenSettings: @escaping () -> Void,
        onChooseTarget: @escaping () -> Void
    ) -> Result<ExecutionSummary, FrostClickErrorDTO> {
        let targetURLs = envelope.targetURLStrings.compactMap { URL(string: $0) }
        let containerURL = envelope.containerURLString.flatMap { URL(string: $0) }

        switch plan {
        case let .copyPath(actionId: _):
            let items: [URL]
            if !targetURLs.isEmpty {
                items = targetURLs
            } else if let containerURL {
                items = [containerURL]
            } else {
                return .failure(.local(
                    "NO_TARGET",
                    zh: "未找到可复制路径的目标。",
                    recoveryZh: "请在 Finder 中选中目标后重试。",
                    en: "No target available for copying path.",
                    recoveryEn: "Select an item or folder in Finder and retry."
                ))
            }

            let hasNewlineInName = items.contains { $0.path.contains("\n") || $0.path.contains("\r") }
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()

            if hasNewlineInName {
                let text = items.map(\.absoluteString).joined(separator: "\n")
                pasteboard.setString(text, forType: .string)
                return .success(ExecutionSummary(message: "文件名含换行符，已改用逐项 file:// URL 格式复制（\(items.count) 项）。"))
            } else {
                let text = items.map(\.path).joined(separator: "\n")
                pasteboard.setString(text, forType: .string)
                return .success(ExecutionSummary(message: "已复制 \(items.count) 项 POSIX 路径到剪贴板。"))
            }

        case .copyFilename:
            guard let first = targetURLs.first else {
                return .failure(.local(
                    "NO_TARGET",
                    zh: "未选中可复制名称的文件或目录。",
                    recoveryZh: "请选中单个项目后重试。",
                    en: "No target selected.",
                    recoveryEn: "Select a single file or folder."
                ))
            }
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            pasteboard.setString(first.lastPathComponent, forType: .string)
            return .success(ExecutionSummary(message: "已复制名称「\(first.lastPathComponent)」。"))

        case let .openApp(actionId: _, appId: appId, label: label, multi: multi):
            let items = targetURLs
            guard !items.isEmpty else {
                return .failure(.local(
                    "NO_TARGET",
                    zh: "没有可打开的文件或目录。",
                    recoveryZh: "请选中目标后重试。",
                    en: "No target items to open.",
                    recoveryEn: "Select a target first."
                ))
            }
            let toOpen = multi ? items : [items[0]]
            guard let firstScopeTarget = toOpen.first else {
                return .failure(.local("NO_TARGET", zh: "无目标", recoveryZh: "", en: "No target", recoveryEn: ""))
            }
            return bookmarkManager.withSecurityScopedAccess(covering: firstScopeTarget) { _ in
                bookmarkManager.withAuthorizedAppAccess(appId: appId) { appURL in
                    let config = NSWorkspace.OpenConfiguration()
                    config.activates = true
                    let semaphore = DispatchSemaphore(value: 0)
                    var openError: Error?
                    NSWorkspace.shared.open(toOpen, withApplicationAt: appURL, configuration: config) { _, err in
                        openError = err
                        semaphore.signal()
                    }
                    _ = semaphore.wait(timeout: .now() + 5)
                    if let openError {
                        return .failure(.local(
                            "APP_MISSING",
                            zh: "无法使用 \(label) 打开目标。",
                            recoveryZh: "请检查应用是否完整并重新授权。",
                            en: "Failed to open target with \(label).",
                            recoveryEn: "Verify the app and re-authorize.",
                            detail: openError.localizedDescription
                        ))
                    }
                    return .success(ExecutionSummary(message: "已用 \(label) 打开 \(toOpen.count) 项。"))
                }
            }

        case .openTerminal:
            let dirURL: URL?
            if let first = targetURLs.first {
                var isDir: ObjCBool = false
                if FileManager.default.fileExists(atPath: first.path, isDirectory: &isDir), isDir.boolValue {
                    dirURL = first
                } else {
                    dirURL = first.deletingLastPathComponent()
                }
            } else {
                dirURL = containerURL
            }

            guard let targetDir = dirURL else {
                return .failure(.local(
                    "NO_TARGET",
                    zh: "未找到可用目录以打开终端。",
                    recoveryZh: "请在目录内右键或先选中文件夹。",
                    en: "No directory found for Terminal.",
                    recoveryEn: "Trigger inside a folder or on a folder selection."
                ))
            }

            let terminalURL = URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app")
            guard FileManager.default.fileExists(atPath: terminalURL.path) else {
                return .failure(.local(
                    "APP_MISSING",
                    zh: "未找到系统终端 Terminal.app。",
                    recoveryZh: "请确认 /System/Applications/Utilities/Terminal.app 可用。",
                    en: "Terminal.app not found.",
                    recoveryEn: "Verify Terminal.app availability."
                ))
            }

            return bookmarkManager.withSecurityScopedAccess(covering: targetDir) { _ in
                let config = NSWorkspace.OpenConfiguration()
                config.activates = true
                let semaphore = DispatchSemaphore(value: 0)
                var openError: Error?
                NSWorkspace.shared.open([targetDir], withApplicationAt: terminalURL, configuration: config) { _, err in
                    openError = err
                    semaphore.signal()
                }
                _ = semaphore.wait(timeout: .now() + 5)
                if let openError {
                    return .failure(.local(
                        "PERMISSION_DENIED",
                        zh: "打开 Terminal.app 失败。",
                        recoveryZh: "请检查系统权限设置后重试。",
                        en: "Failed to open Terminal.app.",
                        recoveryEn: "Check system permissions and retry.",
                        detail: openError.localizedDescription
                    ))
                }
                return .success(ExecutionSummary(message: "已在 Terminal.app 打开目录（请核对终端 pwd）。"))
            }

        case let .createText(actionId: _, template: template):
            let dirURL: URL?
            if let first = targetURLs.first {
                var isDir: ObjCBool = false
                if FileManager.default.fileExists(atPath: first.path, isDirectory: &isDir), isDir.boolValue {
                    dirURL = first
                } else {
                    dirURL = nil
                }
            } else {
                dirURL = containerURL
            }

            guard let destinationDir = dirURL else {
                return .failure(.local(
                    "UNSUPPORTED_CONTEXT",
                    zh: "当前目标不是可写入的文件夹。",
                    recoveryZh: "请在文件夹空白处或单选文件夹上新建文件。",
                    en: "Target is not a writable folder.",
                    recoveryEn: "Create files inside a folder or on a single folder."
                ))
            }

            return bookmarkManager.withSecurityScopedAccess(covering: destinationDir) { _ in
                let fd = Darwin.open(destinationDir.path, O_RDONLY | O_DIRECTORY | O_CLOEXEC)
                guard fd >= 0 else {
                    let err = errno
                    return .failure(.local(
                        err == EACCES || err == EPERM ? "PERMISSION_DENIED" : "IO_ERROR",
                        zh: "无法打开目标目录句柄。",
                        recoveryZh: "请重新授权该目录。",
                        en: "Failed to open directory descriptor.",
                        recoveryEn: "Re-authorize the target directory."
                    ))
                }
                defer { Darwin.close(fd) }

                switch FrostClickFFIBridge.createTextAtFD(dirFD: fd, template: template) {
                case let .success(created):
                    let newFileURL = destinationDir.appendingPathComponent(created.filename, isDirectory: false)
                    if created.revealInFinder {
                        DispatchQueue.main.async {
                            NSWorkspace.shared.activateFileViewerSelecting([newFileURL])
                        }
                    }
                    return .success(ExecutionSummary(message: "已创建「\(created.filename)」（\(created.bytesWritten) 字节，不覆盖已有文件）。"))
                case let .failure(err):
                    return .failure(err)
                }
            }

        case .addFavorite:
            return .success(ExecutionSummary(message: "常用目录收藏管理将在 T05 完整接入。"))

        case let .openFolder(actionId: _, favoriteId: _, label: label):
            return .success(ExecutionSummary(message: "常用目录「\(label)」打开逻辑将在 T05 接入书签定位。"))

        case .openSettings:
            DispatchQueue.main.async { onOpenSettings() }
            return .success(ExecutionSummary(message: "已打开控制台窗口。"))

        case .chooseTarget:
            DispatchQueue.main.async { onChooseTarget() }
            return .success(ExecutionSummary(message: "等待手动选择目标。"))
        }
    }
}
