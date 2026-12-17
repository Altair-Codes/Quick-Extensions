import SwiftUI

struct NewFileSettingsView: View {
    @Bindable var state: FrostClickAppState
    @State private var selectedID: String?
    @State private var editingID: String?
    @State private var editingName: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Text("启用").frame(width: 44, alignment: .leading)
                Text("图标").frame(width: 36, alignment: .leading)
                Text("显示名称（双击改名，可拖动或用按钮调整顺序）")
                Spacer()
                Text("后缀").frame(width: 66, alignment: .leading)
                Text("主菜单").frame(width: 56, alignment: .center)
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 12)
            .padding(.top, 14)

            List(selection: $selectedID) {
                ForEach($state.settings.newFile.templates) { $tpl in
                    HStack(spacing: 12) {
                        Toggle("", isOn: Binding(
                            get: { tpl.enabled },
                            set: { tpl.enabled = $0; state.persistSettings() }
                        ))
                        .labelsHidden()
                        .frame(width: 44, alignment: .leading)

                        Image(nsImage: FolderIconRenderer.menuIcon(forTemplate: tpl, size: 20))
                            .resizable()
                            .frame(width: 20, height: 20)
                            .frame(width: 36, alignment: .leading)

                        if editingID == tpl.id {
                            TextField("模板名称", text: $editingName, onCommit: {
                                let trimmed = editingName.trimmingCharacters(in: .whitespacesAndNewlines)
                                if !trimmed.isEmpty {
                                    tpl.name = trimmed
                                    state.persistSettings()
                                }
                                editingID = nil
                            })
                            .textFieldStyle(.roundedBorder)
                            .onExitCommand { editingID = nil }
                        } else {
                            Text(tpl.name)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                                .onTapGesture(count: 2) {
                                    editingName = tpl.name
                                    editingID = tpl.id
                                }
                        }

                        Text(tpl.suffix.isEmpty ? "—" : tpl.suffix)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                            .frame(width: 66, alignment: .leading)

                        Toggle("", isOn: Binding(
                            get: { tpl.pinToMainMenu },
                            set: { tpl.pinToMainMenu = $0; state.persistSettings() }
                        ))
                        .labelsHidden()
                        .frame(width: 56, alignment: .center)
                    }
                    .padding(.vertical, 3)
                    .tag(tpl.id)
                }
                .onMove { indices, newOffset in
                    state.settings.newFile.templates.move(fromOffsets: indices, toOffset: newOffset)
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
                Button("添加模板文件…") {
                    state.importTemplateFile()
                }
                .buttonStyle(.bordered)

                Button {
                    removeSelected()
                } label: {
                    Image(systemName: "minus")
                }
                .disabled(selectedID == nil || selectedID == "tpl.custom")

                Button {
                    moveSelected(offset: -1)
                } label: {
                    Image(systemName: "arrow.up")
                }
                .disabled(!canMoveSelected(offset: -1))

                Button {
                    moveSelected(offset: 1)
                } label: {
                    Image(systemName: "arrow.down")
                }
                .disabled(!canMoveSelected(offset: 1))

                Spacer()

                Button("重置") {
                    state.resetNewFileTemplates()
                }
                .buttonStyle(.bordered)
            }

            Grid(alignment: .leading, horizontalSpacing: 40, verticalSpacing: 8) {
                GridRow {
                    Toggle("显示图标", isOn: Binding(
                        get: { state.settings.newFile.showIcons },
                        set: { state.settings.newFile.showIcons = $0; state.persistSettings() }
                    ))
                    Toggle("开启提示音", isOn: Binding(
                        get: { state.settings.newFile.playSound },
                        set: { state.settings.newFile.playSound = $0; state.persistSettings() }
                    ))
                }
                GridRow {
                    Toggle("新建文件后自动打开", isOn: Binding(
                        get: { state.settings.newFile.autoOpenAfterCreate },
                        set: { state.settings.newFile.autoOpenAfterCreate = $0; state.persistSettings() }
                    ))
                    Toggle("创建后在 Finder 中定位", isOn: Binding(
                        get: { state.settings.newFile.revealInFinder },
                        set: { state.settings.newFile.revealInFinder = $0; state.persistSettings() }
                    ))
                }
            }
            .padding(.bottom, 12)
        }
        .padding(.horizontal, 20)
    }

    private func removeSelected() {
        guard let selectedID, selectedID != "tpl.custom" else { return }
        state.settings.newFile.templates.removeAll { $0.id == selectedID }
        self.selectedID = nil
        state.persistSettings()
    }

    private func canMoveSelected(offset: Int) -> Bool {
        guard let selectedID,
              let idx = state.settings.newFile.templates.firstIndex(where: { $0.id == selectedID }) else {
            return false
        }
        let target = idx + offset
        return target >= 0 && target < state.settings.newFile.templates.count
    }

    private func moveSelected(offset: Int) {
        guard let selectedID,
              let idx = state.settings.newFile.templates.firstIndex(where: { $0.id == selectedID }) else {
            return
        }
        let target = idx + offset
        guard target >= 0 && target < state.settings.newFile.templates.count else { return }
        state.settings.newFile.templates.swapAt(idx, target)
        state.persistSettings()
    }
}
