import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct FoldersHubView: View {
    enum Tab: String, CaseIterable, Identifiable {
        case favorites = "常用目录"
        case sendTo = "发送文件到…"

        var id: String { rawValue }
    }

    @Bindable var state: FrostClickAppState
    @Environment(\.quickSuiteTokens) private var tokens

    @State private var activeTab: Tab = .favorites
    @State private var selectedID: String?
    @State private var editingID: String?
    @State private var editingName: String = ""
    @State private var isDropTargeted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center) {
                Text("目录直达")
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(tokens.text)
                    .lineLimit(1)
                    .fixedSize()
                Spacer()
                QuickSpringSegmentedPicker(
                    options: Tab.allCases,
                    selection: $activeTab,
                    title: { $0.rawValue }
                )
            }
            .padding(.top, 10)

            if activeTab == .favorites {
                favoritesSection
            } else {
                sendToSection
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 18)
        .hideMacOSScrollBars(trigger: activeTab)
    }

    private var favoritesSection: some View {
        let home = SharedContainerStore.realUserHomeURL()
        return VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Text("图标").frame(width: 32, alignment: .leading)
                    Text("路径（支持拖入文件夹）").frame(maxWidth: .infinity, alignment: .leading)
                    Text("状态").frame(width: 68, alignment: .leading)
                    Text("显示名称（双击编辑 / 拖动排序）").frame(width: 195, alignment: .leading)
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(tokens.secondaryText)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

                Rectangle().fill(tokens.divider).frame(height: 1)

                List(selection: $selectedID) {
                    ForEach($state.settings.favorites.items) { $fav in
                        let resolved = fav.resolvedURL(homeDirectory: home)
                        let exists = FileManager.default.fileExists(atPath: resolved.path)
                        folderRow(
                            item: $fav,
                            resolvedPath: resolved.path,
                            exists: exists
                        )
                    }
                    .onMove { indices, newOffset in
                        state.settings.favorites.items.move(fromOffsets: indices, toOffset: newOffset)
                        state.persistSettings()
                    }
                }
                .listStyle(.inset)
                .scrollContentBackground(.hidden)
                .scrollIndicators(.hidden)
                .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                    handleDroppedFolders(providers, toFavorites: true)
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
                    Text("图标").frame(width: 32, alignment: .leading)
                    Text("目标路径（支持拖入文件夹）").frame(maxWidth: .infinity, alignment: .leading)
                    Text("状态").frame(width: 68, alignment: .leading)
                    Text("显示名称（双击编辑 / 拖动排序）").frame(width: 195, alignment: .leading)
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(tokens.secondaryText)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

                Rectangle().fill(tokens.divider).frame(height: 1)

                List(selection: $selectedID) {
                    ForEach($state.settings.sendTo.destinations) { $dest in
                        let resolved = dest.resolvedURL(homeDirectory: home)
                        let exists = FileManager.default.fileExists(atPath: resolved.path)
                        folderRow(
                            item: $dest,
                            resolvedPath: resolved.path,
                            exists: exists
                        )
                    }
                    .onMove { indices, newOffset in
                        state.settings.sendTo.destinations.move(fromOffsets: indices, toOffset: newOffset)
                        state.persistSettings()
                    }
                }
                .listStyle(.inset)
                .scrollContentBackground(.hidden)
                .scrollIndicators(.hidden)
                .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                    handleDroppedFolders(providers, toFavorites: false)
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
            .toggleStyle(.switch)
            .controlSize(.small)
            .padding(14)
            .frostGlassCard(cornerRadius: QuickRadii.panel)
        }
    }

    @ViewBuilder
    private func folderRow(item: Binding<FolderShortcutItem>, resolvedPath: String, exists: Bool) -> some View {
        HStack(spacing: 12) {
            Image(nsImage: FolderIconRenderer.menuIcon(forFolderPath: resolvedPath, size: 20))
                .resizable()
                .frame(width: 20, height: 20)
                .frame(width: 32, alignment: .leading)

            Text(item.wrappedValue.path)
                .font(.callout.monospaced())
                .foregroundStyle(tokens.secondaryText)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)

            Group {
                if exists {
                    StatusPill(text: "就绪", tone: .green)
                } else {
                    StatusPill(text: "未连接", tone: .orange)
                }
            }
            .frame(width: 68, alignment: .leading)

            if editingID == item.wrappedValue.id {
                TextField("显示名称", text: $editingName, onCommit: {
                    let trimmed = editingName.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        item.wrappedValue.displayName = trimmed
                        state.persistSettings()
                    }
                    editingID = nil
                })
                .textFieldStyle(.roundedBorder)
                .frame(width: 195)
                .onExitCommand { editingID = nil }
            } else {
                Text(item.wrappedValue.displayName)
                    .frame(width: 195, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) {
                        editingName = item.wrappedValue.displayName
                        editingID = item.wrappedValue.id
                    }
            }
        }
        .padding(.vertical, 3)
        .listRowBackground(Color.clear)
        .tag(item.wrappedValue.id)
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
