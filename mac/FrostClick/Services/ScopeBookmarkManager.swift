import AppKit
import Foundation
import UniformTypeIdentifiers

public struct AuthorizedScopeEntry: Codable, Identifiable, Equatable {
    public let id: String
    public var displayName: String
    public var bookmarkData: Data
    public var cachedPath: String

    public init(id: String = UUID().uuidString, displayName: String, bookmarkData: Data, cachedPath: String) {
        self.id = id
        self.displayName = displayName
        self.bookmarkData = bookmarkData
        self.cachedPath = cachedPath
    }
}

public struct AuthorizedAppEntry: Codable, Identifiable, Equatable {
    public let id: String
    public var displayName: String
    public var bundleIdentifier: String?
    public var bookmarkData: Data
    public var cachedPath: String

    public init(id: String, displayName: String, bundleIdentifier: String?, bookmarkData: Data, cachedPath: String) {
        self.id = id
        self.displayName = displayName
        self.bundleIdentifier = bundleIdentifier
        self.bookmarkData = bookmarkData
        self.cachedPath = cachedPath
    }
}

/// Manages private folder/app bookmarks strictly inside the host app's container
/// (never shared to App Group). Supports both sandboxed security-scoped bookmarks
/// and direct-distribution non-sandboxed bookmarks.
final class ScopeBookmarkManager {
    private let defaults: UserDefaults
    private let scopesKey = "frostclick.private.authorizedScopes"
    private let appsKey = "frostclick.private.authorizedApps"

    private var isSandboxed: Bool {
        ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] != nil
    }

    private var bookmarkCreationOptions: URL.BookmarkCreationOptions {
        isSandboxed ? [.withSecurityScope] : []
    }

    private var bookmarkResolutionOptions: URL.BookmarkResolutionOptions {
        isSandboxed ? [.withSecurityScope] : []
    }

    private(set) var scopes: [AuthorizedScopeEntry] = []
    private(set) var apps: [AuthorizedAppEntry] = []

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        load()
    }

    func load() {
        if let data = defaults.data(forKey: scopesKey),
           let decoded = try? JSONDecoder().decode([AuthorizedScopeEntry].self, from: data) {
            scopes = decoded
        }
        if let data = defaults.data(forKey: appsKey),
           let decoded = try? JSONDecoder().decode([AuthorizedAppEntry].self, from: data) {
            apps = decoded
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(scopes) {
            defaults.set(data, forKey: scopesKey)
        }
        if let data = try? JSONEncoder().encode(apps) {
            defaults.set(data, forKey: appsKey)
        }
    }

    @MainActor
    func pickAuthorizedFolder() -> Result<AuthorizedScopeEntry, FrostClickErrorDTO>? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "授权测试根目录"
        panel.message = "请选择用于 T01 探针与右键验证的文件夹（例如新建测试根）。"

        guard panel.runModal() == .OK, let url = panel.url else {
            return nil
        }
        return addScopeFolder(url)
    }

    func addScopeFolder(_ url: URL) -> Result<AuthorizedScopeEntry, FrostClickErrorDTO> {
        do {
            let bookmark = try url.bookmarkData(
                options: bookmarkCreationOptions,
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
            let standardized = url.standardizedFileURL.path
            if let idx = scopes.firstIndex(where: { $0.cachedPath == standardized }) {
                scopes[idx].bookmarkData = bookmark
                scopes[idx].displayName = url.lastPathComponent
                persist()
                return .success(scopes[idx])
            }
            let entry = AuthorizedScopeEntry(
                displayName: url.lastPathComponent,
                bookmarkData: bookmark,
                cachedPath: standardized
            )
            scopes.append(entry)
            persist()
            return .success(entry)
        } catch {
            return .failure(.local(
                "PERMISSION_DENIED",
                zh: "无法为该目录创建系统安全书签。",
                recoveryZh: "请重新选择有权限访问的本地目录。",
                en: "Failed to create security-scoped bookmark.",
                recoveryEn: "Re-select an accessible local folder.",
                detail: error.localizedDescription
            ))
        }
    }

    func removeScope(id: String) {
        scopes.removeAll { $0.id == id }
        persist()
    }

    func removeApp(id: String) {
        apps.removeAll { $0.id == id }
        persist()
    }

    /// Inspects all persisted folder and app bookmarks for stale/unresolvable entries or vanished targets.
    func auditBookmarks(fileManager: FileManager = .default) -> (
        staleScopeIDs: [String],
        brokenScopePaths: [String],
        brokenAppPaths: [String]
    ) {
        var staleScopeIDs: [String] = []
        var brokenScopePaths: [String] = []
        var brokenAppPaths: [String] = []

        for entry in scopes {
            var isStale = false
            if let resolved = try? URL(
                resolvingBookmarkData: entry.bookmarkData,
                options: bookmarkResolutionOptions,
                relativeTo: nil,
                bookmarkDataIsStale: &isStale
            ) {
                var isDir: ObjCBool = false
                if !fileManager.fileExists(atPath: resolved.path, isDirectory: &isDir) || !isDir.boolValue {
                    brokenScopePaths.append(entry.cachedPath)
                } else if isStale {
                    staleScopeIDs.append(entry.id)
                }
            } else {
                brokenScopePaths.append(entry.cachedPath)
            }
        }

        for entry in apps {
            var isStale = false
            if let resolved = try? URL(
                resolvingBookmarkData: entry.bookmarkData,
                options: bookmarkResolutionOptions,
                relativeTo: nil,
                bookmarkDataIsStale: &isStale
            ) {
                if !fileManager.fileExists(atPath: resolved.path) {
                    brokenAppPaths.append(entry.cachedPath)
                }
            } else {
                brokenAppPaths.append(entry.cachedPath)
            }
        }

        return (staleScopeIDs, brokenScopePaths, brokenAppPaths)
    }

    /// Refreshes stale bookmarks whose target still exists on disk and removes unrecoverable/missing entries.
    func repairBookmarks(fileManager: FileManager = .default) -> (refreshedCount: Int, removedCount: Int) {
        var refreshedCount = 0
        var removedCount = 0

        var keptScopes: [AuthorizedScopeEntry] = []
        for var entry in scopes {
            var isStale = false
            if let resolved = try? URL(
                resolvingBookmarkData: entry.bookmarkData,
                options: bookmarkResolutionOptions,
                relativeTo: nil,
                bookmarkDataIsStale: &isStale
            ) {
                var isDir: ObjCBool = false
                if fileManager.fileExists(atPath: resolved.path, isDirectory: &isDir), isDir.boolValue {
                    if isStale,
                       let freshData = try? resolved.bookmarkData(
                           options: bookmarkCreationOptions,
                           includingResourceValuesForKeys: nil,
                           relativeTo: nil
                       ) {
                        entry.bookmarkData = freshData
                        entry.cachedPath = resolved.standardizedFileURL.path
                        refreshedCount += 1
                    }
                    keptScopes.append(entry)
                } else {
                    removedCount += 1
                }
            } else if !entry.cachedPath.isEmpty {
                var isDir: ObjCBool = false
                let candidateURL = URL(fileURLWithPath: entry.cachedPath, isDirectory: true)
                if fileManager.fileExists(atPath: candidateURL.path, isDirectory: &isDir),
                   isDir.boolValue,
                   let freshData = try? candidateURL.bookmarkData(
                       options: bookmarkCreationOptions,
                       includingResourceValuesForKeys: nil,
                       relativeTo: nil
                   ) {
                    entry.bookmarkData = freshData
                    refreshedCount += 1
                    keptScopes.append(entry)
                } else {
                    removedCount += 1
                }
            } else {
                removedCount += 1
            }
        }

        var keptApps: [AuthorizedAppEntry] = []
        for var entry in apps {
            var isStale = false
            if let resolved = try? URL(
                resolvingBookmarkData: entry.bookmarkData,
                options: bookmarkResolutionOptions,
                relativeTo: nil,
                bookmarkDataIsStale: &isStale
            ), fileManager.fileExists(atPath: resolved.path) {
                if isStale,
                   let freshData = try? resolved.bookmarkData(
                       options: bookmarkCreationOptions,
                       includingResourceValuesForKeys: nil,
                       relativeTo: nil
                   ) {
                    entry.bookmarkData = freshData
                    entry.cachedPath = resolved.standardizedFileURL.path
                    refreshedCount += 1
                }
                keptApps.append(entry)
            } else {
                let candidateURL = URL(fileURLWithPath: entry.cachedPath)
                if !entry.cachedPath.isEmpty,
                   fileManager.fileExists(atPath: candidateURL.path),
                   let freshData = try? candidateURL.bookmarkData(
                       options: bookmarkCreationOptions,
                       includingResourceValuesForKeys: nil,
                       relativeTo: nil
                   ) {
                    entry.bookmarkData = freshData
                    refreshedCount += 1
                    keptApps.append(entry)
                } else {
                    removedCount += 1
                }
            }
        }

        if refreshedCount > 0 || removedCount > 0 {
            scopes = keptScopes
            apps = keptApps
            persist()
        }
        return (refreshedCount, removedCount)
    }

    /// Saves a synthetic or externally prepared scope entry (primarily for diagnostics & automated tests).
    func saveScopeEntryForTesting(_ entry: AuthorizedScopeEntry) {
        scopes.removeAll { $0.id == entry.id }
        scopes.append(entry)
        persist()
    }

    @MainActor
    func pickPrimaryEditorApp() -> Result<AuthorizedAppEntry, FrostClickErrorDTO>? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.applicationBundle]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = "选择编辑器 .app"
        panel.message = "请选择常用编辑器（如 IntelliJ IDEA、Sublime Text 或 Antigravity）。"

        guard panel.runModal() == .OK, let url = panel.url else {
            return nil
        }

        do {
            let bookmark = try url.bookmarkData(
                options: bookmarkCreationOptions,
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
            let bundle = Bundle(url: url)
            let displayName = url.deletingPathExtension().lastPathComponent
            let entry = AuthorizedAppEntry(
                id: "primaryApp",
                displayName: displayName,
                bundleIdentifier: bundle?.bundleIdentifier,
                bookmarkData: bookmark,
                cachedPath: url.standardizedFileURL.path
            )
            apps.removeAll { $0.id == "primaryApp" }
            apps.append(entry)
            persist()
            return .success(entry)
        } catch {
            return .failure(.local(
                "APP_MISSING",
                zh: "无法保存所选应用的安全书签。",
                recoveryZh: "请重新选择有效的 .app 应用。",
                en: "Failed to bookmark selected .app bundle.",
                recoveryEn: "Re-select a valid .app bundle.",
                detail: error.localizedDescription
            ))
        }
    }

    /// Resolves all active scope root URLs for `FIFinderSyncController.directoryURLs`.
    func resolvedScopeURLStrings() -> [String] {
        var urls: [String] = []
        for entry in scopes {
            var stale = false
            if let url = try? URL(
                resolvingBookmarkData: entry.bookmarkData,
                options: bookmarkResolutionOptions,
                relativeTo: nil,
                bookmarkDataIsStale: &stale
            ) {
                urls.append(url.absoluteString)
            }
        }
        return urls
    }

    /// Finds an authorized scope covering `targetURL`, starts security-scoped access,
    /// invokes `body`, and always pairs `stopAccessingSecurityScopedResource()`.
    func withSecurityScopedAccess<T>(
        covering targetURL: URL,
        body: (URL) -> Result<T, FrostClickErrorDTO>
    ) -> Result<T, FrostClickErrorDTO> {
        let targetStd = targetURL.standardizedFileURL.resolvingSymlinksInPath().path

        for idx in scopes.indices {
            var isStale = false
            guard let scopeURL = try? URL(
                resolvingBookmarkData: scopes[idx].bookmarkData,
                options: bookmarkResolutionOptions,
                relativeTo: nil,
                bookmarkDataIsStale: &isStale
            ) else {
                continue
            }

            let scopeStd = scopeURL.standardizedFileURL.resolvingSymlinksInPath().path
            if targetStd == scopeStd || targetStd.hasPrefix(scopeStd + "/") {
                if isStale {
                    if let refreshed = try? scopeURL.bookmarkData(
                        options: bookmarkCreationOptions,
                        includingResourceValuesForKeys: nil,
                        relativeTo: nil
                    ) {
                        scopes[idx].bookmarkData = refreshed
                        persist()
                    } else {
                        return .failure(.local(
                            "STALE_BOOKMARK",
                            zh: "目录访问书签已失效。",
                            recoveryZh: "请在「通用与权限」中重新授权该目录。",
                            en: "The directory security-scoped bookmark is stale.",
                            recoveryEn: "Re-authorize the directory."
                        ))
                    }
                }

                let accessed = isSandboxed ? scopeURL.startAccessingSecurityScopedResource() : false
                defer {
                    if accessed {
                        scopeURL.stopAccessingSecurityScopedResource()
                    }
                }
                return body(scopeURL)
            }
        }

        return .failure(.local(
            "OUT_OF_SCOPE",
            zh: "目标不在已授权的目录范围内（注册观察范围不等于拥有写权限）。",
            recoveryZh: "请先在探针控制台授权该测试根目录。",
            en: "Target is outside authorized scopes.",
            recoveryEn: "Authorize the root folder in the probe console first."
        ))
    }

    func withAuthorizedAppAccess<T>(
        appId: String,
        body: (URL) -> Result<T, FrostClickErrorDTO>
    ) -> Result<T, FrostClickErrorDTO> {
        guard let appEntry = apps.first(where: { $0.id == appId }) else {
            return .failure(.local(
                "APP_MISSING",
                zh: "尚未配置目标应用。",
                recoveryZh: "请先在控制台选择一个本地编辑器 .app。",
                en: "No target application configured.",
                recoveryEn: "Choose a local editor .app in the console first."
            ))
        }

        var stale = false
        guard let appURL = try? URL(
            resolvingBookmarkData: appEntry.bookmarkData,
            options: bookmarkResolutionOptions,
            relativeTo: nil,
            bookmarkDataIsStale: &stale
        ), FileManager.default.fileExists(atPath: appURL.path) else {
            return .failure(.local(
                "APP_MISSING",
                zh: "已配置的 .app 缺失或书签失效。",
                recoveryZh: "请重新选择该编辑器 .app。",
                en: "Configured .app is missing or its bookmark is stale.",
                recoveryEn: "Re-select the editor .app."
            ))
        }

        let accessed = isSandboxed ? appURL.startAccessingSecurityScopedResource() : false
        defer {
            if accessed {
                appURL.stopAccessingSecurityScopedResource()
            }
        }
        return body(appURL)
    }

    /// Creates T01 probe fixture tree (`demo/`, `demo/src/`, `demo/readme.txt`) inside an authorized root
    /// without ever overwriting existing files.
    func createProbeFixtureTree(inside scopeId: String) -> Result<String, FrostClickErrorDTO> {
        guard let entry = scopes.first(where: { $0.id == scopeId }) else {
            return .failure(.local(
                "NO_TARGET",
                zh: "未找到指定的已授权根目录。",
                recoveryZh: "请先授权测试根目录。",
                en: "Authorized root not found.",
                recoveryEn: "Authorize a test root folder first."
            ))
        }

        var stale = false
        guard let rootURL = try? URL(
            resolvingBookmarkData: entry.bookmarkData,
            options: bookmarkResolutionOptions,
            relativeTo: nil,
            bookmarkDataIsStale: &stale
        ) else {
            return .failure(.local(
                "STALE_BOOKMARK",
                zh: "测试根目录书签已失效。",
                recoveryZh: "请重新授权测试根目录。",
                en: "Test root bookmark is stale.",
                recoveryEn: "Re-authorize the test root folder."
            ))
        }

        let accessed = isSandboxed ? rootURL.startAccessingSecurityScopedResource() : false
        defer {
            if accessed {
                rootURL.stopAccessingSecurityScopedResource()
            }
        }

        let demoDir = rootURL.appendingPathComponent("demo", isDirectory: true)
        let srcDir = demoDir.appendingPathComponent("src", isDirectory: true)
        let readmeFile = demoDir.appendingPathComponent("readme.txt", isDirectory: false)

        do {
            try FileManager.default.createDirectory(at: srcDir, withIntermediateDirectories: true)
            if !FileManager.default.fileExists(atPath: readmeFile.path) {
                try "FrostClick T01 probe fixture.\n".write(to: readmeFile, atomically: true, encoding: .utf8)
            }
            return .success("已就绪：demo/、demo/src/ 与 demo/readme.txt（未覆盖已有文件）")
        } catch {
            return .failure(.local(
                "PERMISSION_DENIED",
                zh: "无法在授权目录内创建 T01 测试夹具。",
                recoveryZh: "请检查目录写权限后重试。",
                en: "Failed to create T01 probe fixture tree.",
                recoveryEn: "Check directory write permissions and retry.",
                detail: error.localizedDescription
            ))
        }
    }
}
