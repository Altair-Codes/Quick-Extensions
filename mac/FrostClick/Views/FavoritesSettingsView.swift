import SwiftUI

struct FavoritesSettingsView: View {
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
                ForEach($state.settings.favorites.items) { $fav in
                    HStack(spacing: 12) {
                        Image(nsImage: FolderIconRenderer.menuIcon(forFolderPath: fav.resolvedURL(homeDirectory: home).path, size: 20))
                            .resizable()
                            .frame(width: 20, height: 20)
                            .frame(width: 36, alignment: .leading)

                        Text(fav.path)
                            .font(.callout.monospaced())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        if editingID == fav.id {
                            TextField("显示名称", text: $editingName, onCommit: {
                                let trimmed = editingName.trimmingCharacters(in: .whitespacesAndNewlines)
                                if !trimmed.isEmpty {
                                    fav.displayName = trimmed
                                    state.persistSettings()
                                }
                                editingID = nil
                            })
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 220)
                            .onExitCommand { editingID = nil }
                        } else {
                            Text(fav.displayName)
                                .frame(width: 220, alignment: .leading)
                                .contentShape(Rectangle())
                                .onTapGesture(count: 2) {
                                    editingName = fav.displayName
                                    editingID = fav.id
                                }
                        }
                    }
                    .padding(.vertical, 3)
                    .tag(fav.id)
                }
                .onMove { indices, newOffset in
                    state.settings.favorites.items.move(fromOffsets: indices, toOffset: newOffset)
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
                    state.addFavoriteFolder()
                } label: {
                    Image(systemName: "plus")
                }

                Button {
                    if let selectedID {
                        state.settings.favorites.items.removeAll { $0.id == selectedID }
                        self.selectedID = nil
                        state.persistSettings()
                    }
                } label: {
                    Image(systemName: "minus")
                }
                .disabled(selectedID == nil)

                if let selectedID,
                   let selected = state.settings.favorites.items.first(where: { $0.id == selectedID }) {
                    Button("在 Finder 中打开") {
                        state.openFavoriteInFinder(selected)
                    }
                    .buttonStyle(.bordered)
                }

                Spacer()

                Button("重置") {
                    state.resetFavorites()
                }
                .buttonStyle(.bordered)
            }

            HStack(spacing: 40) {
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
            .padding(.bottom, 12)
        }
        .padding(.horizontal, 20)
    }
}
