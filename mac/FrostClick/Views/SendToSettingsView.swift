import SwiftUI

struct SendToSettingsView: View {
    @Bindable var state: FrostClickAppState
    @State private var selectedID: String?
    @State private var editingID: String?
    @State private var editingName: String = ""

    var body: some View {
        let home = SharedContainerStore.realUserHomeURL()

        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Text("图标").frame(width: 36, alignment: .leading)
                Text("真实路径").frame(maxWidth: .infinity, alignment: .leading)
                Text("显示名称（双击编辑 / 拖动排序）").frame(width: 220, alignment: .leading)
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 12)
            .padding(.top, 14)

            List(selection: $selectedID) {
                ForEach($state.settings.sendTo.destinations) { $dest in
                    HStack(spacing: 12) {
                        Image(nsImage: FolderIconRenderer.menuIcon(forFolderPath: dest.resolvedURL(homeDirectory: home).path, size: 20))
                            .resizable()
                            .frame(width: 20, height: 20)
                            .frame(width: 36, alignment: .leading)

                        Text(dest.path)
                            .font(.callout.monospaced())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        if editingID == dest.id {
                            TextField("显示名称", text: $editingName, onCommit: {
                                let trimmed = editingName.trimmingCharacters(in: .whitespacesAndNewlines)
                                if !trimmed.isEmpty {
                                    dest.displayName = trimmed
                                    state.persistSettings()
                                }
                                editingID = nil
                            })
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 220)
                            .onExitCommand { editingID = nil }
                        } else {
                            Text(dest.displayName)
                                .frame(width: 220, alignment: .leading)
                                .contentShape(Rectangle())
                                .onTapGesture(count: 2) {
                                    editingName = dest.displayName
                                    editingID = dest.id
                                }
                        }
                    }
                    .padding(.vertical, 3)
                    .tag(dest.id)
                }
                .onMove { indices, newOffset in
                    state.settings.sendTo.destinations.move(fromOffsets: indices, toOffset: newOffset)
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
                Button {
                    state.addSendToFolder()
                } label: {
                    Image(systemName: "plus")
                }

                Button {
                    if let selectedID {
                        state.settings.sendTo.destinations.removeAll { $0.id == selectedID }
                        self.selectedID = nil
                        state.persistSettings()
                    }
                } label: {
                    Image(systemName: "minus")
                }
                .disabled(selectedID == nil)

                Spacer()

                Button("重置") {
                    state.resetSendTo()
                }
                .buttonStyle(.bordered)
            }

            HStack(spacing: 36) {
                Toggle("显示图标", isOn: Binding(
                    get: { state.settings.sendTo.showIcons },
                    set: { state.settings.sendTo.showIcons = $0; state.persistSettings() }
                ))
                Spacer()
                VStack(alignment: .leading, spacing: 6) {
                    Toggle("启用移动文件到…", isOn: Binding(
                        get: { state.settings.sendTo.enableMoveTo },
                        set: { state.settings.sendTo.enableMoveTo = $0; state.persistSettings() }
                    ))
                    Toggle("启用复制文件到…", isOn: Binding(
                        get: { state.settings.sendTo.enableCopyTo },
                        set: { state.settings.sendTo.enableCopyTo = $0; state.persistSettings() }
                    ))
                }
            }
            .padding(.bottom, 12)
        }
        .padding(.horizontal, 20)
    }
}
