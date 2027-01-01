import SwiftUI

extension FolderIconCategory: Identifiable {
    public var id: String { rawValue }
}

struct FolderIconSettingsView: View {
    @Bindable var state: FrostClickAppState
    @Environment(\.quickSuiteTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedCategory: FolderIconCategory = .common

    private let columns = [GridItem(.adaptive(minimum: 112), spacing: 14)]

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("图标工坊")
                            .font(QuickDesignTokens.Typography.pageTitleFont)
                            .foregroundStyle(tokens.text)
                        Text("点击内置或自定义图标即可为任意 Finder 文件夹一键换标")
                            .font(QuickDesignTokens.Typography.bodyFont)
                            .foregroundStyle(tokens.secondaryText)
                    }
                    Spacer()
                    Toggle("右键菜单显示", isOn: Binding(
                        get: { state.settings.folderIcons.enabledInContextMenu },
                        set: { state.settings.folderIcons.enabledInContextMenu = $0; state.persistSettings() }
                    ))
                    .font(QuickDesignTokens.Typography.bodyFont)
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
            .padding(.top, QuickDesignTokens.Geometry.titlebarHeight + 10)
            .padding(.bottom, 26)
        }
    }

    private var presetGridCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("内置图标库")
                    .font(QuickDesignTokens.Typography.titleFont)
                    .lineLimit(1)
                Text("\(FolderIconPreset.builtInPresets.count) 款")
                    .font(QuickDesignTokens.Typography.captionFont)
                    .monospacedDigit()
                    .foregroundStyle(tokens.tertiaryText)
                Spacer()
                QuickSpringSegmentedPicker(
                    options: FolderIconCategory.allCases,
                    selection: $selectedCategory,
                    title: { $0.rawValue }
                )
            }

            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(FolderIconPreset.builtInPresets.filter { $0.category == selectedCategory }) { preset in
                    IconPresetTileView(preset: preset) {
                        state.applyPresetIconInteractively(preset)
                    }
                }
            }
            .padding(.vertical, 2)
        }
        .padding(18)
        .frostGlassCard(cornerRadius: QuickRadii.panel)
    }

    private var customIconsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("自定义导入图标")
                    .font(QuickDesignTokens.Typography.titleFont)
                if !state.settings.folderIcons.customIcons.isEmpty {
                    Text("\(state.settings.folderIcons.customIcons.count) 项")
                        .font(QuickDesignTokens.Typography.captionFont)
                        .monospacedDigit()
                        .foregroundStyle(tokens.tertiaryText)
                }
                Spacer()
                Button("导入 PNG / JPG / ICNS…") {
                    state.importCustomFolderIcon()
                }
                .buttonStyle(FrostPrimaryPillButtonStyle())
            }

            if state.settings.folderIcons.customIcons.isEmpty {
                Text("暂未导入自定义图标。支持导入任意图片并自动裁剪归一化为 512×512 高清文件夹图标。")
                    .font(QuickDesignTokens.Typography.bodyFont)
                    .foregroundStyle(tokens.secondaryText)
            } else {
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(state.settings.folderIcons.customIcons) { item in
                        CustomIconTileView(
                            item: item,
                            image: loadCustomIconImage(item),
                            onApply: { state.applyCustomIconInteractively(item) },
                            onDelete: {
                                state.settings.folderIcons.customIcons.removeAll { $0.id == item.id }
                                state.persistSettings()
                            }
                        )
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .padding(18)
        .frostGlassCard(cornerRadius: QuickRadii.panel)
    }

    private func loadCustomIconImage(_ item: CustomFolderIconItem) -> NSImage? {
        guard let dir = try? state.store.iconsDirectoryURL() else { return nil }
        return NSImage(contentsOf: dir.appendingPathComponent(item.relativePath))
    }
}

private struct IconPresetTileView: View {
    let preset: FolderIconPreset
    let onTap: () -> Void

    @Environment(\.quickSuiteTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 6) {
                Image(nsImage: FolderIconRenderer.renderFolderPresetIcon(preset, size: 72))
                    .resizable()
                    .frame(width: 58, height: 58)
                Text(preset.name)
                    .font(QuickDesignTokens.Typography.captionFont)
                    .foregroundStyle(isHovered ? tokens.accent : tokens.text)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(
                isHovered ? tokens.selectionBg : tokens.subtleControlBg,
                in: RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous)
                    .strokeBorder(
                        isHovered ? tokens.accent.opacity(0.45) : tokens.borderHairline,
                        lineWidth: 1
                    )
            )
            .shadow(
                color: isHovered ? tokens.accent.opacity(tokens.isDark ? 0.20 : 0.12) : .clear,
                radius: isHovered ? 10 : 0,
                x: 0,
                y: isHovered ? 4 : 0
            )
        }
        .buttonStyle(IconTileButtonStyle(isHovered: isHovered, reduceMotion: reduceMotion))
        .zIndex(isHovered ? 2 : 0)
        .onHover { isHovered = $0 }
    }
}

private struct CustomIconTileView: View {
    let item: CustomFolderIconItem
    let image: NSImage?
    let onApply: () -> Void
    let onDelete: () -> Void

    @Environment(\.quickSuiteTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false

    var body: some View {
        VStack(spacing: 6) {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 54, height: 54)
                    .clipShape(RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous))
            }
            Text(item.name)
                .font(QuickDesignTokens.Typography.captionFont)
                .foregroundStyle(tokens.text)
                .lineLimit(1)
            HStack(spacing: 8) {
                Button("应用", action: onApply)
                    .buttonStyle(FrostSecondaryPillButtonStyle())
                    .controlSize(.mini)

                Button("删", action: onDelete)
                    .buttonStyle(.borderless)
                    .controlSize(.mini)
                    .foregroundStyle(tokens.statusDangerFg)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(10)
        .background(
            isHovered ? tokens.selectionBg : tokens.subtleControlBg,
            in: RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous)
                .strokeBorder(
                    isHovered ? tokens.accent.opacity(0.45) : tokens.borderHairline,
                    lineWidth: 1
                )
        )
        .scaleEffect(isHovered && !reduceMotion ? 1.06 : 1.0)
        .shadow(
            color: isHovered ? tokens.accent.opacity(tokens.isDark ? 0.20 : 0.12) : .clear,
            radius: isHovered ? 10 : 0,
            x: 0,
            y: isHovered ? 4 : 0
        )
        .zIndex(isHovered ? 2 : 0)
        .animation(QuickDesignTokens.Springs.bouncy.animation(reduceMotion: reduceMotion), value: isHovered)
        .onHover { isHovered = $0 }
    }
}

private struct IconTileButtonStyle: ButtonStyle {
    let isHovered: Bool
    let reduceMotion: Bool

    func makeBody(configuration: Configuration) -> some View {
        let targetScale: CGFloat = {
            guard !reduceMotion else { return 1.0 }
            if configuration.isPressed { return QuickDesignTokens.Motion.pressScale }
            return isHovered ? 1.06 : 1.0
        }()

        configuration.label
            .scaleEffect(targetScale)
            .animation(
                configuration.isPressed
                    ? QuickDesignTokens.Springs.snappy.animation(reduceMotion: reduceMotion)
                    : QuickDesignTokens.Springs.bouncy.animation(reduceMotion: reduceMotion),
                value: targetScale
            )
    }
}
