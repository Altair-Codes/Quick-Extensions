import SwiftUI

struct NewFileSettingsView: View {
    @Bindable var state: FrostClickAppState
    @State private var selectedID: String?
    @State private var editingID: String?
    @State private var editingName: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("新建模板")
                    .font(.largeTitle.weight(.bold))
                Spacer()
                Button("导入模板文件…") {
                    state.importTemplateFile()
                }
                .buttonStyle(FrostPrimaryPillButtonStyle())
            }
            .padding(.top, 24)

            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Text("启用").frame(width: 48, alignment: .leading)
                    Text("图标").frame(width: 32, alignment: .leading)
                    Text("名称（双击改名 / 拖动排序）")
                    Spacer()
                    Text("后缀").frame(width: 66, alignment: .leading)
                    Text("置顶主菜单").frame(width: 72, alignment: .center)
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

                Divider()

                List(selection: $selectedID) {
                    ForEach($state.settings.newFile.templates) { $tpl in
                        HStack(spacing: 12) {
                            Toggle("", isOn: Binding(
                                get: { tpl.enabled },
                                set: { tpl.enabled = $0; state.persistSettings() }
                            ))
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.small)
                            .frame(width: 48, alignment: .leading)

                            Image(nsImage: FolderIconRenderer.menuIcon(forTemplate: tpl, size: 20))
                                .resizable()
                                .frame(width: 20, height: 20)
                                .frame(width: 32, alignment: .leading)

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
                            .toggleStyle(.switch)
                            .controlSize(.small)
                            .frame(width: 72, alignment: .center)
                        }
                        .padding(.vertical, 3)
                        .tag(tpl.id)
                    }
                    .onMove { indices, newOffset in
                        state.settings.newFile.templates.move(fromOffsets: indices, toOffset: newOffset)
                        state.persistSettings()
                    }
                }
                .listStyle(.inset)
            }
            .frostGlassCard()

            HStack(spacing: 10) {
                Button("上移") { moveSelected(offset: -1) }
                    .buttonStyle(FrostSecondaryPillButtonStyle())
                    .disabled(!canMoveSelected(offset: -1))

                Button("下移") { moveSelected(offset: 1) }
                    .buttonStyle(FrostSecondaryPillButtonStyle())
                    .disabled(!canMoveSelected(offset: 1))

                Button("删除") { removeSelected() }
                    .buttonStyle(FrostSecondaryPillButtonStyle())
                    .disabled(selectedID == nil || selectedID == "tpl.custom")

                Spacer()

                Button("重置预设") { state.resetNewFileTemplates() }
                    .buttonStyle(FrostSecondaryPillButtonStyle())
            }

            HStack(spacing: 22) {
                Toggle("显示图标", isOn: Binding(
                    get: { state.settings.newFile.showIcons },
                    set: { state.settings.newFile.showIcons = $0; state.persistSettings() }
                ))
                Toggle("开启提示音", isOn: Binding(
                    get: { state.settings.newFile.playSound },
                    set: { state.settings.newFile.playSound = $0; state.persistSettings() }
                ))
                Toggle("创建后自动打开", isOn: Binding(
                    get: { state.settings.newFile.autoOpenAfterCreate },
                    set: { state.settings.newFile.autoOpenAfterCreate = $0; state.persistSettings() }
                ))
                Toggle("创建后在 Finder 定位", isOn: Binding(
                    get: { state.settings.newFile.revealInFinder },
                    set: { state.settings.newFile.revealInFinder = $0; state.persistSettings() }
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
