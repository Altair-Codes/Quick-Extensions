import SwiftUI

struct FolderIconSettingsView: View {
    @Bindable var state: FrostClickAppState
    @State private var selectedCategory: FolderIconCategory = .common

    private let columns = [GridItem(.adaptive(minimum: 112), spacing: 12)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                headerCard
                presetGridCard
                customIconsCard
            }
            .padding(20)
        }
    }

    private var headerCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("文件（夹）图标")
                    .font(.headline)
                Text("点击下方任意图标可直接选择文件夹立即换标；也可在 Finder 右键菜单快速更换或恢复默认。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("在右键菜单中显示", isOn: Binding(
                get: { state.settings.folderIcons.enabledInContextMenu },
                set: { state.settings.folderIcons.enabledInContextMenu = $0; state.persistSettings() }
            ))
            Button("恢复默认图标…") {
                state.resetFolderIconInteractively()
            }
            .buttonStyle(.bordered)
        }
        .padding(16)
        .frostGlassCard()
    }

    private var presetGridCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("内置图标库（共 \(FolderIconPreset.builtInPresets.count) 款）")
                    .font(.headline)
                Spacer()
                Picker("分类", selection: $selectedCategory) {
                    ForEach(FolderIconCategory.allCases, id: \.self) { cat in
                        Text(cat.rawValue).tag(cat)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 260)
            }

            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(FolderIconPreset.builtInPresets.filter { $0.category == selectedCategory }) { preset in
                    Button {
                        state.applyPresetIconInteractively(preset)
                    } label: {
                        VStack(spacing: 6) {
                            Image(nsImage: FolderIconRenderer.renderFolderPresetIcon(preset, size: 72))
                                .resizable()
                                .frame(width: 60, height: 60)
                            Text(preset.name)
                                .font(.caption)
                                .foregroundStyle(.primary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Color.cyan.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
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
                .buttonStyle(.borderedProminent)
            }

            if state.settings.folderIcons.customIcons.isEmpty {
                Text("暂未导入自定义图标。支持导入任意图片并自动裁剪为 512×512 高清文件夹图标。")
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
                                    .frame(width: 56, height: 56)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            Text(item.name)
                                .font(.caption)
                                .lineLimit(1)
                            HStack(spacing: 8) {
                                Button("应用") {
                                    state.applyCustomIconInteractively(item)
                                }
                                .buttonStyle(.bordered)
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
                        .padding(8)
                        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
            }
        }
        .padding(16)
        .frostGlassCard()
    }
}
