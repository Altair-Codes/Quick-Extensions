import SwiftUI

struct FoldersHubView: View {
    enum Tab: String, CaseIterable {
        case favorites = "常用目录"
        case sendTo = "发送文件到…"
    }

    @Bindable var state: FrostClickAppState
    @State private var activeTab: Tab = .favorites
    @State private var selectedID: String?
    @State private var editingID: String?
    @State private var editingName: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center) {
                Text("目录直达")
                    .font(.largeTitle.weight(.bold))
                Spacer()
                Picker("模式", selection: $activeTab) {
                    ForEach(Tab.allCases, id: \.self) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 240)
            }
            .padding(.top, 24)

            if activeTab == .favorites {
                favoritesSection
            } else {
                sendToSection
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 24)
    }

    private var favoritesSection: some View {
        let home = SharedContainerStore.realUserHomeURL()
        return VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Text("图标").frame(width: 32, alignment: .leading)
                    Text("路径").frame(maxWidth: .infinity, alignment: .leading)
                    Text("显示名称（双击编辑 / 拖动排序）").frame(width: 210, alignment: .leading)
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

                Divider()

                List(selection: $selectedID) {
                    ForEach($state.settings.favorites.items) { $fav in
                        HStack(spacing: 12) {
                            Image(nsImage: FolderIconRenderer.menuIcon(forFolderPath: fav.resolvedURL(homeDirectory: home).path, size: 20))
                                .resizable()
                                .frame(width: 20, height: 20)
                                .frame(width: 32, alignment: .leading)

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
                                .frame(width: 210)
                                .onExitCommand { editingID = nil }
                            } else {
                                Text(fav.displayName)
                                    .frame(width: 210, alignment: .leading)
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
                .listStyle(.inset)
            }
            .frostGlassCard()

            HStack(spacing: 10) {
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
                    Button("在 Finder 打开") {
                        state.openFavoriteInFinder(selected)
                    }
                    .buttonStyle(FrostSecondaryPillButtonStyle())
                }

                Spacer()

                Toggle("显示图标", isOn: Binding(
                    get: { state.settings.favorites.showIcons },
                    set: { state.settings.favorites.showIcons = $0; state.persistSettings() }
                ))
                .toggleStyle(.switch)
                .controlSize(.small)

                Toggle("启用常用目录", isOn: Binding(
                    get: { state.settings.favorites.enabled },
                    set: { state.settings.favorites.enabled = $0; state.persistSettings() }
                ))
                .toggleStyle(.switch)
                .controlSize(.small)

                Button("重置") {
                    state.resetFavorites()
                }
                .buttonStyle(FrostSecondaryPillButtonStyle())
            }
        }
    }

    private var sendToSection: some View {
        let home = SharedContainerStore.realUserHomeURL()
        return VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Text("图标").frame(width: 32, alignment: .leading)
                    Text("目标路径").frame(maxWidth: .infinity, alignment: .leading)
                    Text("显示名称（双击编辑 / 拖动排序）").frame(width: 210, alignment: .leading)
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

                Divider()

                List(selection: $selectedID) {
                    ForEach($state.settings.sendTo.destinations) { $dest in
                        HStack(spacing: 12) {
                            Image(nsImage: FolderIconRenderer.menuIcon(forFolderPath: dest.resolvedURL(homeDirectory: home).path, size: 20))
                                .resizable()
                                .frame(width: 20, height: 20)
                                .frame(width: 32, alignment: .leading)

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
                                .frame(width: 210)
                                .onExitCommand { editingID = nil }
                            } else {
                                Text(dest.displayName)
                                    .frame(width: 210, alignment: .leading)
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
                .listStyle(.inset)
            }
            .frostGlassCard()

            HStack(spacing: 10) {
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

                Spacer()

                Toggle("移动文件到…", isOn: Binding(
                    get: { state.settings.sendTo.enableMoveTo },
                    set: { state.settings.sendTo.enableMoveTo = $0; state.persistSettings() }
                ))
                .toggleStyle(.switch)
                .controlSize(.small)

                Toggle("复制文件到…", isOn: Binding(
                    get: { state.settings.sendTo.enableCopyTo },
                    set: { state.settings.sendTo.enableCopyTo = $0; state.persistSettings() }
                ))
                .toggleStyle(.switch)
                .controlSize(.small)

                Button("重置") {
                    state.resetSendTo()
                }
                .buttonStyle(FrostSecondaryPillButtonStyle())
            }
        }
    }
}
