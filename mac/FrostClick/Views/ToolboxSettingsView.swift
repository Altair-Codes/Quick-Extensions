import SwiftUI

struct ToolboxSettingsView: View {
    enum FilterTab: String, CaseIterable {
        case all = "全部"
        case apps = "进入 App"
        case fileOps = "文件工具"
        case system = "图片与权限"
    }

    @Bindable var state: FrostClickAppState
    @State private var activeFilter: FilterTab = .all
    @State private var searchQuery: String = ""
    @State private var selectedID: String?
    @State private var editingID: String?
    @State private var editingName: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                Text("右键动作")
                    .font(.largeTitle.weight(.bold))
                Spacer()
                TextField("搜索动作…", text: $searchQuery)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 170)

                Picker("分类", selection: $activeFilter) {
                    ForEach(FilterTab.allCases, id: \.self) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 280)
            }
            .padding(.top, 24)

            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Text("启用").frame(width: 48, alignment: .leading)
                    Text("图标").frame(width: 32, alignment: .leading)
                    Text("名称（双击改名）")
                    Spacer()
                    Text("选项 / 路径").frame(width: 200, alignment: .leading)
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

                Divider()

                List(selection: $selectedID) {
                    ForEach($state.settings.toolbox.items) { $item in
                        if matchesFilter(item) {
                            HStack(spacing: 12) {
                                if searchQuery.isEmpty && activeFilter == .all {
                                    Image(systemName: "line.3.horizontal")
                                        .font(.caption)
                                        .foregroundStyle(.tertiary)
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
                                    .frame(width: 200, alignment: .leading)
                            }
                            .padding(.vertical, 3)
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
            }
            .frostGlassCard()

            HStack(spacing: 10) {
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

                Button("上移") { moveSelected(offset: -1) }
                    .buttonStyle(FrostSecondaryPillButtonStyle())
                    .disabled(!canMoveSelected(offset: -1))

                Button("下移") { moveSelected(offset: 1) }
                    .buttonStyle(FrostSecondaryPillButtonStyle())
                    .disabled(!canMoveSelected(offset: 1))

                if searchQuery.isEmpty && activeFilter == .all {
                    Text("提示：也可直接在列表内拖动排序")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button("重置默认") {
                    state.resetToolbox()
                }
                .buttonStyle(FrostSecondaryPillButtonStyle())
            }

            HStack(spacing: 20) {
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
            }
            .toggleStyle(.switch)
            .controlSize(.small)
            .padding(14)
            .frostGlassCard(cornerRadius: 12)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 24)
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
            return item.kind == .openApp
        case .fileOps:
            return [.copyPath, .copyFilename, .addFavorite, .fileInfo, .newFolderWithSelection, .cutFiles, .dissolveFolder, .airDrop, .sendAliasToDesktop].contains(item.kind)
        case .system:
            return [.setWallpaper, .printFile, .convertImage, .grantWritePermission, .toggleHidden, .permanentDelete].contains(item.kind)
        }
    }

    private var canDeleteSelectedApp: Bool {
        guard let selectedID,
              let item = state.settings.toolbox.items.first(where: { $0.id == selectedID }) else {
            return false
        }
        return item.kind == .openApp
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
        case .openApp:
            Text(item.wrappedValue.appPath ?? "")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
        default:
            EmptyView()
        }
    }
}
