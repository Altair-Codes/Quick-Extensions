import SwiftUI

struct MenuPreviewSheetView: View {
    enum PreviewScene: String, CaseIterable, Identifiable {
        case empty = "空白处"
        case singleFile = "单文件"
        case singleFolder = "单文件夹"
        case multiSelect = "多选"

        var id: String { rawValue }
    }

    @Bindable var state: FrostClickAppState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.quickSuiteTokens) private var tokens
    @State private var scene: PreviewScene = .singleFile

    private var settings: FrostClickSettings {
        state.settings
    }

    private var resolvedLocale: LocalePreference {
        switch settings.general.language {
        case .en: return .en
        case .zhHans: return .zhHans
        case .system: return FrostClickLocalization.currentSystemPreference()
        }
    }

    private struct PreviewNode: Identifiable {
        let id = UUID()
        let title: String
        let symbol: String
        let children: [PreviewNode]
        let isSeparator: Bool

        init(title: String, symbol: String = "circle", children: [PreviewNode] = [], isSeparator: Bool = false) {
            self.title = title
            self.symbol = symbol
            self.children = children
            self.isSeparator = isSeparator
        }
    }

    private var strings: MenuStrings {
        FrostClickLocalization.menuStrings(for: resolvedLocale)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("右键菜单实时预览")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(tokens.text)
                    Text("仅预览快捷扩展提供的菜单层级，切换收纳或展开模式会实时保存生效。")
                        .font(.caption)
                        .foregroundStyle(tokens.secondaryText)
                }
                Spacer()
                Button("关闭") { dismiss() }
                    .buttonStyle(FrostSecondaryPillButtonStyle())
            }

            HStack {
                QuickSpringSegmentedPicker(
                    options: PreviewScene.allCases,
                    selection: $scene,
                    title: { $0.rawValue }
                )

                Spacer()

                QuickSpringSegmentedPicker(
                    options: ContextMenuDisplayStyle.allCases,
                    selection: Binding(
                        get: { state.settings.general.menuDisplayStyle },
                        set: {
                            state.settings.general.menuDisplayStyle = $0
                            state.persistSettings()
                        }
                    ),
                    title: { $0.displayTitle },
                    systemImage: { $0.systemImage }
                )
            }

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 4) {
                    let nodes = buildPreviewNodes()
                    if settings.general.compactAllIntoSubmenu {
                        previewRow(node: PreviewNode(
                            title: FrostClickLocalization.brandName(for: resolvedLocale),
                            symbol: "cursorarrow.click.2",
                            children: nodes
                        ), depth: 0)
                    } else {
                        ForEach(nodes) { node in
                            previewRow(node: node, depth: 0)
                        }
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .quickGlassCard(tier: .panel, cornerRadius: QuickRadii.panel, expandsWidth: true)
            }
            .scrollIndicators(.hidden)
        }
        .padding(20)
        .frame(width: 560, height: 520)
        .background(tokens.canvas)
        .hideMacOSScrollBars(trigger: scene)
    }

    private func previewRow(node: PreviewNode, depth: Int) -> AnyView {
        if node.isSeparator {
            return AnyView(Rectangle().fill(tokens.divider).frame(height: 1).padding(.vertical, 4).padding(.leading, CGFloat(depth) * 18))
        }
        return AnyView(
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Image(systemName: node.symbol)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(tokens.accent)
                        .frame(width: 16)
                    Text(node.title)
                        .font(.callout)
                        .foregroundStyle(tokens.text)
                    Spacer()
                    if !node.children.isEmpty {
                        Text("› (\(node.children.count))")
                            .font(.caption.monospaced().monospacedDigit())
                            .foregroundStyle(tokens.secondaryText)
                    }
                }
                .padding(.vertical, 3)
                .padding(.horizontal, 8)
                .padding(.leading, CGFloat(depth) * 18)

                if !node.children.isEmpty {
                    ForEach(node.children.prefix(8)) { child in
                        previewRow(node: child, depth: depth + 1)
                    }
                    if node.children.count > 8 {
                        Text("… 另有 \(node.children.count - 8) 项")
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(tokens.tertiaryText)
                            .padding(.leading, CGFloat(depth + 1) * 18 + 32)
                    }
                }
            }
        )
    }

    private func buildPreviewNodes() -> [PreviewNode] {
        var nodes: [PreviewNode] = []

        if scene != .multiSelect {
            let apps = settings.toolbox.items.filter { $0.enabled && $0.kind == .openApp }
            let terminalSuffixes = ["/Terminal.app", "/iTerm.app", "/Warp.app", "/Ghostty.app", "/WezTerm.app"]
            let terminals = apps.filter { item in terminalSuffixes.contains { (item.appPath ?? "").hasSuffix($0) } }
            let others = apps.filter { item in !terminalSuffixes.contains { (item.appPath ?? "").hasSuffix($0) } }

            if settings.toolbox.mergeOpenAppSubmenu {
                if let primary = terminals.first {
                    nodes.append(PreviewNode(title: primary.displayName, symbol: "terminal"))
                }
                let rest = Array(terminals.dropFirst()) + others
                if rest.count >= 2 {
                    nodes.append(PreviewNode(
                        title: strings.openWithAppGroup,
                        symbol: "app.badge.fill",
                        children: rest.map { PreviewNode(title: $0.displayName, symbol: "app") }
                    ))
                } else {
                    rest.forEach { nodes.append(PreviewNode(title: $0.displayName, symbol: "app")) }
                }
            } else {
                apps.forEach { nodes.append(PreviewNode(title: $0.displayName, symbol: "app")) }
            }

            let enabledTpls = settings.newFile.templates.filter(\.enabled)
            if !enabledTpls.isEmpty {
                for tpl in enabledTpls.filter(\.pinToMainMenu) {
                    let t = tpl.kind == .customPrompt ? tpl.name : "\(strings.newFilePrefix)\(tpl.name)"
                    nodes.append(PreviewNode(title: t, symbol: "doc.badge.plus"))
                }
                nodes.append(PreviewNode(
                    title: strings.newFileGroup,
                    symbol: "doc.badge.plus",
                    children: enabledTpls.map { PreviewNode(title: $0.name, symbol: "doc.text") }
                ))
            }
        }

        if scene != .empty {
            if settings.sendTo.enableMoveTo && !settings.sendTo.destinations.isEmpty {
                nodes.append(PreviewNode(
                    title: strings.moveToGroup,
                    symbol: "arrow.right.doc.on.clipboard",
                    children: settings.sendTo.destinations.map { PreviewNode(title: $0.displayName, symbol: "folder") }
                ))
            }
            if settings.sendTo.enableCopyTo && !settings.sendTo.destinations.isEmpty {
                nodes.append(PreviewNode(
                    title: strings.copyToGroup,
                    symbol: "doc.on.doc.fill",
                    children: settings.sendTo.destinations.map { PreviewNode(title: $0.displayName, symbol: "folder") }
                ))
            }
            if let qnAction = settings.toolbox.items.first(where: { $0.enabled && $0.kind == .quickNoteEditor }),
               QuickNoteLinkageHelper.locateQuickNoteAppURL(customPath: qnAction.appPath) != nil {
                nodes.append(PreviewNode(title: strings.quickNoteOpen, symbol: "square.and.pencil"))
            }

            if let qzAction = settings.toolbox.items.first(where: { $0.enabled && $0.kind == .quickZipArchive }) {
                let installed = QuickZipLinkageHelper.locateQuickZipAppURL(customPath: qzAction.appPath) != nil
                if !installed {
                    nodes.append(PreviewNode(title: strings.quickZipNotInstalled, symbol: "arrow.down.circle.fill"))
                } else {
                    var children: [PreviewNode] = []
                    if scene == .singleFile {
                        children.append(contentsOf: [
                            PreviewNode(title: strings.quickZipExtractHere, symbol: "arrow.up.bin.fill"),
                            PreviewNode(title: strings.quickZipExtractToSubfolder, symbol: "arrow.up.bin.fill"),
                            PreviewNode(title: strings.quickZipExtractToFolder, symbol: "arrow.up.bin.fill"),
                            PreviewNode(title: strings.quickZipBrowse, symbol: "eye.fill"),
                            PreviewNode(title: "", isSeparator: true),
                        ])
                    }
                    children.append(contentsOf: [
                        PreviewNode(title: strings.quickZipCompressHere, symbol: "doc.zipper"),
                        PreviewNode(title: strings.quickZipCompressToFolder, symbol: "doc.zipper"),
                        PreviewNode(title: strings.quickZipCompressCustom, symbol: "doc.zipper"),
                    ])
                    if settings.toolbox.mergeQuickZipSubmenu {
                        nodes.append(PreviewNode(title: strings.quickZipGroup, symbol: "archivebox.fill", children: children))
                    } else {
                        nodes.append(contentsOf: children.filter { !$0.isSeparator })
                    }
                }
            }
        }

        if settings.favorites.enabled && !settings.favorites.items.isEmpty {
            nodes.append(PreviewNode(
                title: strings.favoritesGroup,
                symbol: "heart.circle.fill",
                children: settings.favorites.items.map { PreviewNode(title: $0.displayName, symbol: "folder.fill") }
            ))
        }

        if scene != .empty && settings.folderIcons.enabledInContextMenu {
            var iconChildren = FolderIconPreset.builtInPresets.prefix(10).map {
                PreviewNode(title: $0.name, symbol: $0.symbolName)
            }
            iconChildren.append(PreviewNode(title: strings.resetFolderIcon, symbol: "arrow.uturn.backward.circle"))
            nodes.append(PreviewNode(title: strings.folderIconGroup, symbol: "folder.badge.gearshape", children: iconChildren))
        }

        let allowedKinds: Set<ToolboxActionKind> = {
            switch scene {
            case .empty: return [.copyPath, .addFavorite, .fileInfo]
            case .singleFolder: return [.copyPath, .copyFilename, .fileInfo, .addFavorite, .cutFiles, .dissolveFolder, .airDrop, .sendAliasToDesktop, .grantWritePermission, .toggleHidden, .permanentDelete]
            case .singleFile: return [.copyPath, .copyFilename, .fileInfo, .newFolderWithSelection, .cutFiles, .airDrop, .setWallpaper, .printFile, .sendAliasToDesktop, .grantWritePermission, .toggleHidden, .permanentDelete]
            case .multiSelect: return [.copyPath, .copyFilename, .fileInfo, .newFolderWithSelection, .cutFiles, .airDrop, .sendAliasToDesktop, .grantWritePermission, .toggleHidden, .permanentDelete]
            }
        }()

        let tools = settings.toolbox.items.filter { $0.enabled && allowedKinds.contains($0.kind) }
        let builtToolNodes: [PreviewNode] = tools.map { tool in
            if tool.kind == .fileInfo && scene != .multiSelect {
                return PreviewNode(title: tool.displayName, symbol: "info.circle.fill", children: [
                    PreviewNode(title: "\(strings.infoNamePrefix)example.txt\(strings.infoClickToCopySuffix)", symbol: "doc.on.doc"),
                    PreviewNode(title: "\(strings.infoSizePrefix)12 KB", symbol: "doc.on.doc"),
                    PreviewNode(title: "\(strings.infoPermsPrefix)0644", symbol: "doc.on.doc"),
                    PreviewNode(title: strings.infoFullDetails, symbol: "info.circle.fill"),
                ])
            }
            return PreviewNode(title: tool.displayName, symbol: MenuSymbolSpec.forToolboxKind(tool.kind).name)
        }

        if settings.toolbox.mergeFileActionsSubmenu && builtToolNodes.count > 1 {
            nodes.append(PreviewNode(title: strings.toolboxGroup, symbol: "square.grid.2x2.fill", children: builtToolNodes))
        } else {
            nodes.append(contentsOf: builtToolNodes)
        }

        return nodes
    }
}
