import SwiftUI

struct ToolboxSettingsView: View {
    @Bindable var state: FrostClickAppState
    @State private var selectedID: String?
    @State private var editingID: String?
    @State private var editingName: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Text("启用").frame(width: 44, alignment: .leading)
                Text("图标").frame(width: 36, alignment: .leading)
                Text("显示名称（双击编辑 / 拖动排序）")
                Spacer()
                Text("选项").frame(width: 190, alignment: .leading)
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 12)
            .padding(.top, 14)

            List(selection: $selectedID) {
                ForEach($state.settings.toolbox.items) { $item in
                    HStack(spacing: 12) {
                        Toggle("", isOn: Binding(
                            get: { item.enabled },
                            set: { item.enabled = $0; state.persistSettings() }
                        ))
                        .labelsHidden()
                        .frame(width: 44, alignment: .leading)

                        Image(nsImage: FolderIconRenderer.menuIcon(forToolbox: item, size: 20))
                            .resizable()
                            .frame(width: 20, height: 20)
                            .frame(width: 36, alignment: .leading)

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
                            .frame(width: 190, alignment: .leading)
                    }
                    .padding(.vertical, 3)
                    .tag(item.id)
                }
                .onMove { indices, newOffset in
                    state.settings.toolbox.items.move(fromOffsets: indices, toOffset: newOffset)
                    state.persistSettings()
                }
            }
            .listStyle(.inset(alternatesRowBackgrounds: true))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color(nsColor: .separatorColor).opacity(0.5), lineWidth: 1)
            )

            HStack(spacing: 10) {
                Button("新建进入 app…") {
                    state.addOpenAppAction()
                }
                .buttonStyle(.bordered)

                Button("删除") {
                    if let selectedID,
                       let target = state.settings.toolbox.items.first(where: { $0.id == selectedID }),
                       target.kind == .openApp {
                        state.settings.toolbox.items.removeAll { $0.id == selectedID }
                        self.selectedID = nil
                        state.persistSettings()
                    }
                }
                .disabled(!canDeleteSelectedApp)

                Spacer()

                Button("重置") {
                    state.resetToolbox()
                }
                .buttonStyle(.bordered)
            }

            Grid(alignment: .leading, horizontalSpacing: 36, verticalSpacing: 8) {
                GridRow {
                    Toggle("显示图标", isOn: Binding(
                        get: { state.settings.toolbox.showIcons },
                        set: { state.settings.toolbox.showIcons = $0; state.persistSettings() }
                    ))
                    Toggle("合并显示图片转换右键菜单", isOn: Binding(
                        get: { state.settings.toolbox.mergeImageConvertSubmenu },
                        set: { state.settings.toolbox.mergeImageConvertSubmenu = $0; state.persistSettings() }
                    ))
                }
                GridRow {
                    Toggle("合并显示文件（夹）右键菜单", isOn: Binding(
                        get: { state.settings.toolbox.mergeFileActionsSubmenu },
                        set: { state.settings.toolbox.mergeFileActionsSubmenu = $0; state.persistSettings() }
                    ))
                    Toggle("合并显示进入 app 右键菜单", isOn: Binding(
                        get: { state.settings.toolbox.mergeOpenAppSubmenu },
                        set: { state.settings.toolbox.mergeOpenAppSubmenu = $0; state.persistSettings() }
                    ))
                }
            }
            .padding(.bottom, 12)
        }
        .padding(.horizontal, 20)
    }

    private var canDeleteSelectedApp: Bool {
        guard let selectedID,
              let item = state.settings.toolbox.items.first(where: { $0.id == selectedID }) else {
            return false
        }
        return item.kind == .openApp
    }

    @ViewBuilder
    private func optionControl(for item: Binding<ToolboxActionItem>) -> some View {
        switch item.wrappedValue.kind {
        case .cutFiles:
            Picker("", selection: Binding(
                get: { item.wrappedValue.optionValue ?? "hide" },
                set: { item.wrappedValue.optionValue = $0; state.persistSettings() }
            )) {
                Text("剪切时不隐藏选中的文件").tag("hide")
                Text("粘贴时移动选中项目").tag("move")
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
