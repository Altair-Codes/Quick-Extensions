import AppKit
import SwiftUI
import UniformTypeIdentifiers

private struct FolderDropTarget: Equatable {
    let itemID: String
    let insertAfter: Bool
}

struct FoldersHubView: View {
    enum Tab: String, CaseIterable, Identifiable {
        case favorites = "常用目录"
        case sendTo = "发送文件到…"

        var id: String { rawValue }
    }

    @Bindable var state: FrostClickAppState
    @Environment(\.quickSuiteTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var activeTab: Tab = .favorites
    @State private var selectedID: String?
    @State private var editingID: String?
    @State private var editingName: String = ""
    @State private var isDropTargeted = false
    @State private var draggingID: String?
    @State private var dropTarget: FolderDropTarget?
    @State private var hoveredID: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("目录直达")
                        .font(QuickDesignTokens.Typography.pageTitleFont)
                        .foregroundStyle(tokens.text)
                        .lineLimit(1)
                        .fixedSize()
                    Text("支持直接拖入文件夹添加 · 拖动行可调整右键菜单排序")
                        .font(QuickDesignTokens.Typography.bodyFont)
                        .foregroundStyle(tokens.secondaryText)
                }
                Spacer()
                QuickSpringSegmentedPicker(
                    options: Tab.allCases,
                    selection: $activeTab,
                    title: { $0.rawValue }
                )
            }
            .padding(.top, QuickDesignTokens.Geometry.titlebarHeight + 10)

            if activeTab == .favorites {
                favoritesSection
            } else {
                sendToSection
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 18)
        .onChange(of: activeTab) { _, _ in
            selectedID = nil
            draggingID = nil
            dropTarget = nil
        }
    }

    private var favoritesSection: some View {
        let home = SharedContainerStore.realUserHomeURL()
        return VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Color.clear.frame(width: 14, height: 1)
                    Text("图标").frame(width: 30, alignment: .leading)
                    Text("路径（支持拖入文件夹）").frame(maxWidth: .infinity, alignment: .leading)
                    Text("状态").frame(width: 72, alignment: .leading)
                    Text("显示名称（双击编辑）").frame(width: 190, alignment: .leading)
                }
                .font(QuickDesignTokens.Typography.captionFont)
                .foregroundStyle(tokens.secondaryText)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

                Rectangle().fill(tokens.divider).frame(height: 1)

                ScrollView(.vertical) {
                    LazyVStack(spacing: 2) {
                        ForEach($state.settings.favorites.items) { $fav in
                            let itemID = fav.id
                            let resolved = fav.resolvedURL(homeDirectory: home)
                            let exists = FileManager.default.fileExists(atPath: resolved.path)
                            let isDragging = draggingID == itemID
                            let showTopLine = dropTarget?.itemID == itemID && dropTarget?.insertAfter == false
                            let showBottomLine = dropTarget?.itemID == itemID && dropTarget?.insertAfter == true

                            VStack(spacing: 0) {
                                if showTopLine {
                                    ReorderInsertionLine()
                                        .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .leading)))
                                }

                                folderRow(
                                    item: $fav,
                                    resolvedPath: resolved.path,
                                    exists: exists,
                                    isDragging: isDragging
                                )
                                .onDrag {
                                    draggingID = itemID
                                    return NSItemProvider(object: "quickext-fav:\(itemID)" as NSString)
                                }
                                .onDrop(
                                    of: [.text],
                                    delegate: FolderReorderDropDelegate(
                                        targetID: itemID,
                                        items: $state.settings.favorites.items,
                                        draggingID: $draggingID,
                                        dropTarget: $dropTarget,
                                        reduceMotion: reduceMotion,
                                        onCommit: { state.persistSettings() }
                                    )
                                )

                                if showBottomLine {
                                    ReorderInsertionLine()
                                        .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .leading)))
                                }
                            }
                            .animation(QuickDesignTokens.Springs.snappy.animation(reduceMotion: reduceMotion), value: dropTarget)
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 6)
                }
                .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                    handleDroppedFolders(providers, toFavorites: true)
                }
                .onHover { _ in
                    if draggingID != nil && NSEvent.pressedMouseButtons == 0 {
                        draggingID = nil
                        dropTarget = nil
                    }
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: QuickRadii.panel, style: .continuous)
                    .strokeBorder(tokens.accent.opacity(isDropTargeted ? 0.65 : 0), lineWidth: 2)
            )
            .frostGlassCard(cornerRadius: QuickRadii.panel)

            HStack(spacing: 8) {
                Button("添加目录…") {
                    state.addFavoriteFolder()
                }
                .buttonStyle(FrostPrimaryPillButtonStyle())

                Button("移除") {
                    if let selectedID {
                        state.settings.favorites.items.removeAll { $0.id == selectedID }
                        self.selectedID = nil
                        state.persistSettings()
                    }
                }
                .buttonStyle(FrostSecondaryPillButtonStyle())
                .disabled(selectedID == nil)

                if let selectedID,
                   let selected = state.settings.favorites.items.first(where: { $0.id == selectedID }) {
                    let resolved = selected.resolvedURL(homeDirectory: home)
                    Button("重新定位…") {
                        state.relocateFolderItem(id: selectedID, inFavorites: true)
                    }
                    .buttonStyle(FrostSecondaryPillButtonStyle())

                    Button("拷贝路径") {
                        copyPath(resolved.path)
                    }
                    .buttonStyle(FrostSecondaryPillButtonStyle())

                    if FileManager.default.fileExists(atPath: resolved.path) {
                        Button("在 Finder 打开") {
                            state.openFavoriteInFinder(selected)
                        }
                        .buttonStyle(FrostSecondaryPillButtonStyle())
                    }
                }

                Spacer()

                Button("重置默认") {
                    state.resetFavorites()
                }
                .buttonStyle(FrostSecondaryPillButtonStyle())
            }

            HStack(spacing: 22) {
                Toggle("显示图标", isOn: Binding(
                    get: { state.settings.favorites.showIcons },
                    set: { state.settings.favorites.showIcons = $0; state.persistSettings() }
                ))
                Toggle("启用常用目录", isOn: Binding(
                    get: { state.settings.favorites.enabled },
                    set: { state.settings.favorites.enabled = $0; state.persistSettings() }
                ))
                Spacer()
            }
            .font(QuickDesignTokens.Typography.bodyFont)
            .toggleStyle(.switch)
            .controlSize(.small)
            .padding(14)
            .frostGlassCard(cornerRadius: QuickRadii.panel)
        }
    }

    private var sendToSection: some View {
        let home = SharedContainerStore.realUserHomeURL()
        return VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Color.clear.frame(width: 14, height: 1)
                    Text("图标").frame(width: 30, alignment: .leading)
                    Text("目标路径（支持拖入文件夹）").frame(maxWidth: .infinity, alignment: .leading)
                    Text("状态").frame(width: 72, alignment: .leading)
                    Text("显示名称（双击编辑）").frame(width: 190, alignment: .leading)
                }
                .font(QuickDesignTokens.Typography.captionFont)
                .foregroundStyle(tokens.secondaryText)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

                Rectangle().fill(tokens.divider).frame(height: 1)

                ScrollView(.vertical) {
                    LazyVStack(spacing: 2) {
                        ForEach($state.settings.sendTo.destinations) { $dest in
                            let itemID = dest.id
                            let resolved = dest.resolvedURL(homeDirectory: home)
                            let exists = FileManager.default.fileExists(atPath: resolved.path)
                            let isDragging = draggingID == itemID
                            let showTopLine = dropTarget?.itemID == itemID && dropTarget?.insertAfter == false
                            let showBottomLine = dropTarget?.itemID == itemID && dropTarget?.insertAfter == true

                            VStack(spacing: 0) {
                                if showTopLine {
                                    ReorderInsertionLine()
                                        .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .leading)))
                                }

                                folderRow(
                                    item: $dest,
                                    resolvedPath: resolved.path,
                                    exists: exists,
                                    isDragging: isDragging
                                )
                                .onDrag {
                                    draggingID = itemID
                                    return NSItemProvider(object: "quickext-send:\(itemID)" as NSString)
                                }
                                .onDrop(
                                    of: [.text],
                                    delegate: FolderReorderDropDelegate(
                                        targetID: itemID,
                                        items: $state.settings.sendTo.destinations,
                                        draggingID: $draggingID,
                                        dropTarget: $dropTarget,
                                        reduceMotion: reduceMotion,
                                        onCommit: { state.persistSettings() }
                                    )
                                )

                                if showBottomLine {
                                    ReorderInsertionLine()
                                        .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .leading)))
                                }
                            }
                            .animation(QuickDesignTokens.Springs.snappy.animation(reduceMotion: reduceMotion), value: dropTarget)
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 6)
                }
                .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                    handleDroppedFolders(providers, toFavorites: false)
                }
                .onHover { _ in
                    if draggingID != nil && NSEvent.pressedMouseButtons == 0 {
                        draggingID = nil
                        dropTarget = nil
                    }
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: QuickRadii.panel, style: .continuous)
                    .strokeBorder(tokens.accent.opacity(isDropTargeted ? 0.65 : 0), lineWidth: 2)
            )
            .frostGlassCard(cornerRadius: QuickRadii.panel)

            HStack(spacing: 8) {
                Button("添加目标…") {
                    state.addSendToFolder()
                }
                .buttonStyle(FrostPrimaryPillButtonStyle())

                Button("移除") {
                    if let selectedID {
                        state.settings.sendTo.destinations.removeAll { $0.id == selectedID }
                        self.selectedID = nil
                        state.persistSettings()
                    }
                }
                .buttonStyle(FrostSecondaryPillButtonStyle())
                .disabled(selectedID == nil)

                if let selectedID,
                   let selected = state.settings.sendTo.destinations.first(where: { $0.id == selectedID }) {
                    let resolved = selected.resolvedURL(homeDirectory: home)
                    Button("重新定位…") {
                        state.relocateFolderItem(id: selectedID, inFavorites: false)
                    }
                    .buttonStyle(FrostSecondaryPillButtonStyle())

                    Button("拷贝路径") {
                        copyPath(resolved.path)
                    }
                    .buttonStyle(FrostSecondaryPillButtonStyle())
                }

                Spacer()

                Button("重置默认") {
                    state.resetSendTo()
                }
                .buttonStyle(FrostSecondaryPillButtonStyle())
            }

            HStack(spacing: 22) {
                Toggle("移动文件到…", isOn: Binding(
                    get: { state.settings.sendTo.enableMoveTo },
                    set: { state.settings.sendTo.enableMoveTo = $0; state.persistSettings() }
                ))
                Toggle("复制文件到…", isOn: Binding(
                    get: { state.settings.sendTo.enableCopyTo },
                    set: { state.settings.sendTo.enableCopyTo = $0; state.persistSettings() }
                ))
                Spacer()
            }
            .font(QuickDesignTokens.Typography.bodyFont)
            .toggleStyle(.switch)
            .controlSize(.small)
            .padding(14)
            .frostGlassCard(cornerRadius: QuickRadii.panel)
        }
    }

    @ViewBuilder
    private func folderRow(item: Binding<FolderShortcutItem>, resolvedPath: String, exists: Bool, isDragging: Bool) -> some View {
        let itemID = item.wrappedValue.id
        let isSelected = selectedID == itemID
        let isHovered = hoveredID == itemID

        HStack(spacing: 12) {
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(isHovered || isSelected ? tokens.secondaryText : tokens.tertiaryText)
                .frame(width: 14)
                .help("按住拖动调整排序")

            Image(nsImage: FolderIconRenderer.menuIcon(forFolderPath: resolvedPath, size: 20))
                .resizable()
                .frame(width: 20, height: 20)
                .frame(width: 30, alignment: .leading)

            Text(item.wrappedValue.path)
                .font(QuickDesignTokens.Typography.monoFont)
                .foregroundStyle(tokens.secondaryText)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)

            Group {
                if exists {
                    HStack(spacing: 5) {
                        Circle().fill(tokens.statusSuccessFg).frame(width: 6, height: 6)
                        Text("就绪")
                            .font(QuickDesignTokens.Typography.captionFont)
                            .foregroundStyle(tokens.secondaryText)
                    }
                } else {
                    StatusPill(text: "未连接", tone: .orange)
                }
            }
            .frame(width: 72, alignment: .leading)

            if editingID == itemID {
                TextField("显示名称", text: $editingName, onCommit: {
                    let trimmed = editingName.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        item.wrappedValue.displayName = trimmed
                        state.persistSettings()
                    }
                    editingID = nil
                })
                .textFieldStyle(.roundedBorder)
                .frame(width: 190)
                .onExitCommand { editingID = nil }
            } else {
                Text(item.wrappedValue.displayName)
                    .font(.system(size: QuickDesignTokens.Typography.body, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? tokens.selectionFg : tokens.text)
                    .frame(width: 190, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) {
                        editingName = item.wrappedValue.displayName
                        editingID = itemID
                    }
                    .onTapGesture(count: 1) {
                        selectedID = itemID
                    }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background {
            if isDragging {
                RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous)
                    .fill(tokens.selectionBg.opacity(0.6))
                    .overlay(
                        RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous)
                            .strokeBorder(
                                tokens.accent.opacity(0.5),
                                style: StrokeStyle(lineWidth: 1, dash: [4, 3])
                            )
                    )
            } else if isSelected {
                RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous)
                    .fill(tokens.selectionBg)
            } else if isHovered {
                RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous)
                    .fill(tokens.subtleControlBg)
            }
        }
        .overlay(alignment: .leading) {
            if isSelected && !isDragging {
                RoundedRectangle(cornerRadius: QuickDesignTokens.Selection.indicatorCornerRadius, style: .continuous)
                    .fill(tokens.selectionIndicator)
                    .frame(width: QuickDesignTokens.Selection.indicatorWidth)
                    .padding(.vertical, QuickDesignTokens.Selection.indicatorVerticalInset)
            }
        }
        .opacity(isDragging ? 0.42 : 1.0)
        .scaleEffect(isDragging && !reduceMotion ? 0.99 : 1.0)
        .contentShape(RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous))
        .onTapGesture { selectedID = itemID }
        .onHover { hovering in
            if hovering {
                hoveredID = itemID
            } else if hoveredID == itemID {
                hoveredID = nil
            }
        }
        .animation(QuickDesignTokens.Springs.snappy.animation(reduceMotion: reduceMotion), value: isDragging)
        .animation(QuickDesignTokens.Springs.snappy.animation(reduceMotion: reduceMotion), value: isHovered)
    }

    private func copyPath(_ path: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(path, forType: .string)
        state.lastStatusMessage = "已拷贝路径：\(path)"
    }

    private func handleDroppedFolders(_ providers: [NSItemProvider], toFavorites: Bool) -> Bool {
        var accepted = false
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            accepted = true
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { rawItem, _ in
                let url: URL?
                if let data = rawItem as? Data {
                    url = URL(dataRepresentation: data, relativeTo: nil)
                } else {
                    url = rawItem as? URL
                }
                guard let url else { return }
                var isDir: ObjCBool = false
                guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir),
                      isDir.boolValue,
                      url.pathExtension.lowercased() != "app" else {
                    return
                }
                Task { @MainActor in
                    if toFavorites {
                        state.addFavorite(rawPath: url.path, displayName: url.lastPathComponent)
                    } else {
                        state.addSendTo(rawPath: url.path, displayName: url.lastPathComponent)
                    }
                }
            }
        }
        return accepted
    }
}

private struct FolderReorderDropDelegate: DropDelegate {
    let targetID: String
    @Binding var items: [FolderShortcutItem]
    @Binding var draggingID: String?
    @Binding var dropTarget: FolderDropTarget?
    let reduceMotion: Bool
    let onCommit: () -> Void

    func dropEntered(info: DropInfo) {
        updateTarget(info: info)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        guard draggingID != nil else { return DropProposal(operation: .cancel) }
        updateTarget(info: info)
        return DropProposal(operation: .move)
    }

    func dropExited(info: DropInfo) {
        if dropTarget?.itemID == targetID {
            dropTarget = nil
        }
    }

    func performDrop(info: DropInfo) -> Bool {
        defer {
            draggingID = nil
            dropTarget = nil
        }
        guard let draggedID = draggingID,
              draggedID != targetID,
              let fromIdx = items.firstIndex(where: { $0.id == draggedID }),
              let targetIdx = items.firstIndex(where: { $0.id == targetID }) else {
            return false
        }
        let insertAfter = info.location.y > 19
        var destination = insertAfter ? targetIdx + 1 : targetIdx
        if fromIdx < destination {
            destination -= 1
        }
        guard destination != fromIdx, destination >= 0, destination <= items.count else {
            return true
        }
        let applyMove = {
            let moved = items.remove(at: fromIdx)
            items.insert(moved, at: min(destination, items.count))
        }
        if reduceMotion {
            applyMove()
        } else {
            withAnimation(QuickDesignTokens.Springs.snappy.animation) {
                applyMove()
            }
        }
        onCommit()
        return true
    }

    private func updateTarget(info: DropInfo) {
        guard let draggedID = draggingID, draggedID != targetID else {
            if dropTarget?.itemID == targetID {
                dropTarget = nil
            }
            return
        }
        let next = FolderDropTarget(itemID: targetID, insertAfter: info.location.y > 19)
        if dropTarget != next {
            dropTarget = next
        }
    }
}
