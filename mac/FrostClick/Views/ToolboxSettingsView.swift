import SwiftUI
import UniformTypeIdentifiers

struct ToolboxSettingsView: View {
    enum FilterTab: String, CaseIterable, Identifiable {
        case all = "全部"
        case apps = "进入 App"
        case fileOps = "文件工具"
        case system = "图片与权限"

        var id: String { rawValue }
    }

    @Bindable var state: FrostClickAppState
    @Environment(QuickSuiteThemeStore.self) private var themeStore
    @Environment(\.quickSuiteTokens) private var tokens

    @State private var activeFilter: FilterTab = .all
    @State private var searchQuery: String = ""
    @State private var selectedID: String?
    @State private var editingID: String?
    @State private var editingName: String = ""
    @State private var showingMenuPreview = false
    @State private var isDropTargeted = false
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 10) {
                Text("右键动作")
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(tokens.text)
                    .lineLimit(1)
                    .fixedSize()
                Spacer()
                Button {
                    showingMenuPreview = true
                } label: {
                    Label("预览菜单", systemImage: "eye")
                }
                .buttonStyle(FrostSecondaryPillButtonStyle())
                .accessibilityLabel("预览右键菜单")

                TextField("搜索动作 (⌘F)…", text: $searchQuery)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 168)
                    .focused($isSearchFocused)

                QuickSpringSegmentedPicker(
                    options: FilterTab.allCases,
                    selection: $activeFilter,
                    title: { $0.rawValue }
                )
            }
            .padding(.top, 10)

            // Hidden ⌘F trigger for keyboard search focus
            Button("") {
                isSearchFocused = true
            }
            .keyboardShortcut("f", modifiers: .command)
            .hidden()

            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Text("启用").frame(width: 48, alignment: .leading)
                    Text("图标").frame(width: 32, alignment: .leading)
                    Text("名称（双击改名 · 支持拖入 .app）")
                    Spacer()
                    Text("选项 / 状态").frame(width: 235, alignment: .leading)
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(tokens.secondaryText)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

                Rectangle().fill(tokens.divider).frame(height: 1)

                List(selection: $selectedID) {
                    ForEach($state.settings.toolbox.items) { $item in
                        if matchesFilter(item) {
                            HStack(spacing: 12) {
                                if searchQuery.isEmpty && activeFilter == .all {
                                    Image(systemName: "line.3.horizontal")
                                        .font(.caption)
                                        .foregroundStyle(tokens.tertiaryText)
                                        .help("按住拖动调整右键菜单顺序")
                                }

                                Toggle("", isOn: Binding(
                                    get: { item.enabled },
                                    set: { item.enabled = $0; state.persistSettings() }
                                ))
                                .labelsHidden()
                                .toggleStyle(.switch)
                                .controlSize(.small)
                                .frame(width: 48, alignment: .leading)
                                .accessibilityLabel("启用 \(item.displayName)")

                                Image(nsImage: FolderIconRenderer.menuIcon(forToolbox: item, size: 20))
                                    .resizable()
                                    .frame(width: 20, height: 20)
                                    .frame(width: 32, alignment: .leading)

                                if editingID == item.id {
                                    TextField("动作名称", text: $editingName, onCommit: {
                                        let trimmed = editingName.trimmingCharacters(in: .whitespacesAndNewlines)
                                        if !trimmed.isEmpty {
                                            item.displayName = trimmed
                                            state.persistSettings()
                                        }
                                        editingID = nil
                                    })
                                    .textFieldStyle(.roundedBorder)
                                    .onExitCommand { editingID = nil }
                                } else {
                                    Text(item.displayName)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .contentShape(Rectangle())
                                        .onTapGesture(count: 2) {
                                            editingName = item.displayName
                                            editingID = item.id
                                        }
                                }

                                optionControl(for: $item)
                                    .frame(width: 235, alignment: .leading)
                            }
                            .padding(.vertical, 3)
                            .listRowBackground(Color.clear)
                            .tag(item.id)
                        }
                    }
                    .onMove { indices, newOffset in
                        guard searchQuery.isEmpty && activeFilter == .all else { return }
                        state.settings.toolbox.items.move(fromOffsets: indices, toOffset: newOffset)
                        state.persistSettings()
                    }
                }
                .listStyle(.inset)
                .scrollContentBackground(.hidden)
                .scrollIndicators(.hidden)
                .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                    handleDroppedApps(providers)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: QuickRadii.panel, style: .continuous)
                    .strokeBorder(tokens.accent.opacity(isDropTargeted ? 0.65 : 0), lineWidth: 2)
            )
            .frostGlassCard(cornerRadius: QuickRadii.panel)

            HStack(spacing: 8) {
                Button("添加应用 (.app)…") {
                    state.addOpenAppAction()
                }
                .buttonStyle(FrostPrimaryPillButtonStyle())

                Button("移除应用") {
                    if let selectedID,
                       let target = state.settings.toolbox.items.first(where: { $0.id == selectedID }),
                       target.kind == .openApp {
                        state.settings.toolbox.items.removeAll { $0.id == selectedID }
                        self.selectedID = nil
                        state.persistSettings()
                    }
                }
                .buttonStyle(FrostSecondaryPillButtonStyle())
                .disabled(!canDeleteSelectedApp)

                if let selectedAppItem {
                    Button("重新选择…") {
                        state.rebindOpenAppPath(id: selectedAppItem.id)
                    }
                    .buttonStyle(FrostSecondaryPillButtonStyle())

                    Button("测试打开") {
                        state.testOpenApp(selectedAppItem)
                    }
                    .buttonStyle(FrostSecondaryPillButtonStyle())
                    .disabled(!(selectedAppItem.appPath.map { FileManager.default.fileExists(atPath: $0) } ?? false))
                }

                Button("上移") { moveSelected(offset: -1) }
                    .buttonStyle(FrostSecondaryPillButtonStyle())
                    .disabled(!canMoveSelected(offset: -1))

                Button("下移") { moveSelected(offset: 1) }
                    .buttonStyle(FrostSecondaryPillButtonStyle())
                    .disabled(!canMoveSelected(offset: 1))

                Spacer()

                Button("重置默认") {
                    state.resetToolbox()
                }
                .buttonStyle(FrostSecondaryPillButtonStyle())
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("右键菜单显示方式")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(tokens.text)
                        Text(state.settings.general.menuDisplayStyle.summaryText)
                            .font(.caption)
                            .foregroundStyle(tokens.secondaryText)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 8)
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

                Rectangle().fill(tokens.divider).frame(height: 1)

                HStack(spacing: 14) {
                    Toggle("显示图标", isOn: Binding(
                        get: { state.settings.toolbox.showIcons },
                        set: { state.settings.toolbox.showIcons = $0; state.persistSettings() }
                    ))
                    Toggle("合并工具箱子菜单", isOn: Binding(
                        get: { state.settings.toolbox.mergeFileActionsSubmenu },
                        set: { state.settings.toolbox.mergeFileActionsSubmenu = $0; state.persistSettings() }
                    ))
                    Toggle("合并进入 App 子菜单", isOn: Binding(
                        get: { state.settings.toolbox.mergeOpenAppSubmenu },
                        set: { state.settings.toolbox.mergeOpenAppSubmenu = $0; state.persistSettings() }
                    ))
                    Toggle("合并图片转换子菜单", isOn: Binding(
                        get: { state.settings.toolbox.mergeImageConvertSubmenu },
                        set: { state.settings.toolbox.mergeImageConvertSubmenu = $0; state.persistSettings() }
                    ))
                    Toggle("合并快捷压缩子菜单", isOn: Binding(
                        get: { state.settings.toolbox.mergeQuickZipSubmenu },
                        set: { state.settings.toolbox.mergeQuickZipSubmenu = $0; state.persistSettings() }
                    ))
                }
                .toggleStyle(.switch)
                .controlSize(.small)
            }
            .padding(14)
            .frostGlassCard(cornerRadius: QuickRadii.panel)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 18)
        .sheet(isPresented: $showingMenuPreview) {
            QuickSuiteThemedRoot(themeStore: themeStore) {
                MenuPreviewSheetView(state: state)
                    .background(WindowAppearanceSync(appearance: themeStore.nsAppearance))
            }
        }
    }

    private func matchesFilter(_ item: ToolboxActionItem) -> Bool {
        if !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let q = searchQuery.lowercased()
            if !item.displayName.lowercased().contains(q) && !(item.appPath?.lowercased().contains(q) ?? false) {
                return false
            }
        }
        switch activeFilter {
        case .all:
            return true
        case .apps:
            return item.kind == .openApp || item.kind == .quickNoteEditor
        case .fileOps:
            return [.quickNoteEditor, .quickZipArchive, .copyPath, .copyFilename, .addFavorite, .fileInfo, .newFolderWithSelection, .cutFiles, .dissolveFolder, .airDrop, .sendAliasToDesktop].contains(item.kind)
        case .system:
            return [.setWallpaper, .printFile, .convertImage, .grantWritePermission, .toggleHidden, .permanentDelete].contains(item.kind)
        }
    }

    private var selectedAppItem: ToolboxActionItem? {
        guard let selectedID,
              let item = state.settings.toolbox.items.first(where: { $0.id == selectedID }),
              item.kind == .openApp else {
            return nil
        }
        return item
    }

    private var canDeleteSelectedApp: Bool {
        selectedAppItem != nil
    }

    private func canMoveSelected(offset: Int) -> Bool {
        guard searchQuery.isEmpty && activeFilter == .all,
              let selectedID,
              let idx = state.settings.toolbox.items.firstIndex(where: { $0.id == selectedID }) else {
            return false
        }
        let target = idx + offset
        return target >= 0 && target < state.settings.toolbox.items.count
    }

    private func moveSelected(offset: Int) {
        guard searchQuery.isEmpty && activeFilter == .all,
              let selectedID,
              let idx = state.settings.toolbox.items.firstIndex(where: { $0.id == selectedID }) else {
            return
        }
        let target = idx + offset
        guard target >= 0 && target < state.settings.toolbox.items.count else { return }
        state.settings.toolbox.items.swapAt(idx, target)
        state.persistSettings()
    }

    private func handleDroppedApps(_ providers: [NSItemProvider]) -> Bool {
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
                guard let url, url.pathExtension.lowercased() == "app" else { return }
                Task { @MainActor in
                    state.addOpenApp(from: url)
                }
            }
        }
        return accepted
    }

    @ViewBuilder
    private func optionControl(for item: Binding<ToolboxActionItem>) -> some View {
        switch item.wrappedValue.kind {
        case .cutFiles:
            Picker("", selection: Binding(
                get: { item.wrappedValue.optionValue ?? "hide" },
                set: { item.wrappedValue.optionValue = $0; state.persistSettings() }
            )) {
                Text("剪切时不隐藏文件").tag("hide")
                Text("粘贴时移动项目").tag("move")
            }
            .labelsHidden()
        case .permanentDelete:
            Picker("", selection: Binding(
                get: { item.wrappedValue.optionValue ?? "confirm" },
                set: { item.wrappedValue.optionValue = $0; state.persistSettings() }
            )) {
                Text("需要再次确认").tag("confirm")
                Text("直接彻底删除").tag("direct")
            }
            .labelsHidden()
        case .quickNoteEditor:
            HStack(spacing: 6) {
                if state.quickNoteInstalled {
                    StatusPill(text: "已联动 QuickNote", tone: .green)
                    Button("打开") {
                        state.openQuickNoteApp()
                    }
                    .buttonStyle(FrostSecondaryPillButtonStyle())
                    .controlSize(.small)
                } else {
                    StatusPill(text: "未安装（右键不显示）", tone: .orange)
                    Button("前往下载…") {
                        state.openQuickNoteDownloadPage()
                    }
                    .buttonStyle(FrostPrimaryPillButtonStyle())
                    .controlSize(.small)
                    Button("定位…") {
                        state.locateQuickNoteAppInteractively()
                    }
                    .buttonStyle(FrostSecondaryPillButtonStyle())
                    .controlSize(.small)
                }
            }
        case .quickZipArchive:
            HStack(spacing: 6) {
                if state.quickZipInstalled {
                    StatusPill(text: "已联动 QuickZip", tone: .green)
                    Button("打开") {
                        state.openQuickZipApp()
                    }
                    .buttonStyle(FrostSecondaryPillButtonStyle())
                    .controlSize(.small)
                } else {
                    StatusPill(text: "未安装", tone: .orange)
                    Button("前往下载…") {
                        state.openQuickZipDownloadPage()
                    }
                    .buttonStyle(FrostPrimaryPillButtonStyle())
                    .controlSize(.small)
                    Button("定位…") {
                        state.locateQuickZipAppInteractively()
                    }
                    .buttonStyle(FrostSecondaryPillButtonStyle())
                    .controlSize(.small)
                }
            }
        case .openApp:
            let path = item.wrappedValue.appPath ?? ""
            let exists = !path.isEmpty && FileManager.default.fileExists(atPath: path)
            HStack(spacing: 6) {
                if !exists {
                    StatusPill(text: "未安装", tone: .orange)
                }
                Text(path)
                    .font(.caption)
                    .foregroundStyle(tokens.secondaryText)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        default:
            EmptyView()
        }
    }
}
