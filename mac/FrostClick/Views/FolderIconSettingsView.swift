import SwiftUI

struct FolderIconSettingsView: View {
    @Bindable var state: FrostClickAppState
    @State private var selectedCategory: FolderIconCategory = .common

    private let columns = [GridItem(.adaptive(minimum: 112), spacing: 12)]

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center) {
                    Text("图标工坊")
                        .font(.largeTitle.weight(.bold))
                    Spacer()
                    Toggle("右键菜单显示", isOn: Binding(
                        get: { state.settings.folderIcons.enabledInContextMenu },
                        set: { state.settings.folderIcons.enabledInContextMenu = $0; state.persistSettings() }
                    ))
                    .toggleStyle(.switch)
                    .controlSize(.small)

                    Button("恢复默认图标…") {
                        state.resetFolderIconInteractively()
                    }
                    .buttonStyle(FrostSecondaryPillButtonStyle())
                }

                presetGridCard
                customIconsCard
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 18)
        }
        .scrollIndicators(.hidden)
    }

    private var presetGridCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("内置图标库（点击图标即可选择文件夹换标）")
                    .font(.headline)
                    .lineLimit(1)
                Spacer()
                Picker("分类", selection: $selectedCategory) {
                    ForEach(FolderIconCategory.allCases, id: \.self) { cat in
                        Text(cat.rawValue).tag(cat)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .fixedSize()
            }

            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(FolderIconPreset.builtInPresets.filter { $0.category == selectedCategory }) { preset in
                    Button {
                        state.applyPresetIconInteractively(preset)
                    } label: {
                        VStack(spacing: 6) {
                            Image(nsImage: FolderIconRenderer.renderFolderPresetIcon(preset, size: 72))
                                .resizable()
                                .frame(width: 58, height: 58)
                            Text(preset.name)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.primary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Color.accentColor.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(18)
        .frostGlassCard()
    }

    private var customIconsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("自定义导入图标")
                    .font(.headline)
                Spacer()
                Button("导入 PNG / JPG / ICNS…") {
                    state.importCustomFolderIcon()
                }
                .buttonStyle(FrostPrimaryPillButtonStyle())
            }

            if state.settings.folderIcons.customIcons.isEmpty {
                Text("暂未导入自定义图标。支持导入任意图片并自动裁剪归一化为 512×512 高清文件夹图标。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(state.settings.folderIcons.customIcons) { item in
                        VStack(spacing: 6) {
                            if let dir = try? state.store.iconsDirectoryURL(),
                               let img = NSImage(contentsOf: dir.appendingPathComponent(item.relativePath)) {
                                Image(nsImage: img)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 54, height: 54)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            Text(item.name)
                                .font(.caption)
                                .lineLimit(1)
                            HStack(spacing: 8) {
                                Button("应用") {
                                    state.applyCustomIconInteractively(item)
                                }
                                .buttonStyle(FrostSecondaryPillButtonStyle())
                                .controlSize(.mini)

                                Button("删") {
                                    state.settings.folderIcons.customIcons.removeAll { $0.id == item.id }
                                    state.persistSettings()
                                }
                                .buttonStyle(.borderless)
                                .controlSize(.mini)
                                .foregroundStyle(.red)
                            }
                        }
                        .padding(10)
                        .background(Color.secondary.opacity(0.07), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }
        }
        .padding(18)
        .frostGlassCard()
    }
}
