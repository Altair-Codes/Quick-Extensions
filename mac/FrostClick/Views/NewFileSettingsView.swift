import AppKit
import SwiftUI
import UniformTypeIdentifiers

private struct TemplateDropTarget: Equatable {
    let itemID: String
    let insertAfter: Bool
}

struct NewFileSettingsView: View {
    @Bindable var state: FrostClickAppState
    @Environment(QuickSuiteThemeStore.self) private var themeStore
    @Environment(\.quickSuiteTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedID: String?
    @State private var editingID: String?
    @State private var editingName: String = ""
    @State private var sheetTemplate: NewFileTemplateItem?
    @State private var draggingID: String?
    @State private var dropTarget: TemplateDropTarget?
    @State private var searchQuery: String = ""
    @State private var showingDisabledTemplates: Bool = false
    @FocusState private var isSearchFocused: Bool

    private var trimmedSearch: String {
        searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isSearching: Bool {
        !trimmedSearch.isEmpty
    }

    private var enabledTemplateIndices: [Int] {
        state.settings.newFile.templates.indices.filter { state.settings.newFile.templates[$0].enabled }
    }

    private var disabledTemplateIndices: [Int] {
        state.settings.newFile.templates.indices.filter { !state.settings.newFile.templates[$0].enabled }
    }

    private var filteredSearchIndices: [Int] {
        let q = trimmedSearch.lowercased()
        return state.settings.newFile.templates.indices.filter { idx in
            let tpl = state.settings.newFile.templates[idx]
            return tpl.name.lowercased().contains(q)
                || tpl.suffix.lowercased().contains(q)
                || tpl.defaultStem.lowercased().contains(q)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("新建模板")
                        .font(QuickDesignTokens.Typography.pageTitleFont)
                        .foregroundStyle(tokens.text)
                    Text("悬停行可预览默认正文 · 拖动行可调整右键菜单顺序")
                        .font(QuickDesignTokens.Typography.bodyFont)
                        .foregroundStyle(tokens.secondaryText)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(tokens.tertiaryText)
                    TextField("搜索模板 (⌘F)…", text: $searchQuery)
                        .textFieldStyle(.plain)
                        .font(QuickDesignTokens.Typography.bodyFont)
                        .focused($isSearchFocused)
                    if isSearching {
                        Button {
                            searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(tokens.tertiaryText)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("清除搜索")
                    }
                }
                .padding(.horizontal, 10)
                .frame(width: 176, height: QuickDesignTokens.Geometry.formControlHeight)
                .background(tokens.controlSurface, in: RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous)
                        .strokeBorder(isSearchFocused ? tokens.accent : tokens.borderControl, lineWidth: 1)
                )

                Button("新建文本模板…") {
                    sheetTemplate = NewFileTemplateItem(
                        id: "tpl.custom.\(UUID().uuidString)",
                        enabled: true,
                        name: "新文本模板",
                        defaultStem: "未命名",
                        suffix: "txt",
                        pinToMainMenu: false,
                        kind: .text,
                        body: ""
                    )
                }
                .buttonStyle(FrostSecondaryPillButtonStyle())
                Button("导入模板文件…") {
                    state.importTemplateFile()
                }
                .buttonStyle(FrostPrimaryPillButtonStyle())
            }
            .padding(.top, QuickDesignTokens.Geometry.titlebarHeight + 10)

            // Hidden ⌘F trigger for keyboard search focus
            Button("") {
                isSearchFocused = true
            }
            .keyboardShortcut("f", modifiers: .command)
            .hidden()

            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    if !isSearching {
                        Color.clear.frame(width: 14, height: 1)
                    }
                    Text("启用").frame(width: 48, alignment: .leading)
                    Text("图标").frame(width: 30, alignment: .leading)
                    Text("名称（双击改名 · 悬停预览正文）")
                    Spacer()
                    Text("后缀").frame(width: 66, alignment: .leading)
                    Text("置顶主菜单").frame(width: 72, alignment: .center)
                }
                .font(QuickDesignTokens.Typography.captionFont)
                .foregroundStyle(tokens.secondaryText)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

                Rectangle().fill(tokens.divider).frame(height: 1)

                ScrollView(.vertical) {
                    LazyVStack(spacing: 2) {
                        if isSearching {
                            let matchedIndices = filteredSearchIndices
                            if matchedIndices.isEmpty {
                                VStack(spacing: 6) {
                                    Text("未找到与「\(trimmedSearch)」匹配的模板")
                                        .font(QuickDesignTokens.Typography.bodyMediumFont)
                                        .foregroundStyle(tokens.secondaryText)
                                    Text("已同时搜索已启用与停用模板，可尝试按扩展名如 md、java、docx 搜索。")
                                        .font(QuickDesignTokens.Typography.captionFont)
                                        .foregroundStyle(tokens.tertiaryText)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 32)
                            } else {
                                ForEach(matchedIndices, id: \.self) { index in
                                    templateRowContainer(
                                        binding: $state.settings.newFile.templates[index],
                                        allowDragReorder: false,
                                        isMutedRow: !state.settings.newFile.templates[index].enabled
                                    )
                                }
                            }
                        } else {
                            let activeIndices = enabledTemplateIndices
                            if activeIndices.isEmpty {
                                Text("当前未启用任何模板，可展开下方「更多模板」勾选启用，或新建自定义模板。")
                                    .font(QuickDesignTokens.Typography.bodyFont)
                                    .foregroundStyle(tokens.secondaryText)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 18)
                            } else {
                                ForEach(activeIndices, id: \.self) { index in
                                    templateRowContainer(
                                        binding: $state.settings.newFile.templates[index],
                                        allowDragReorder: true,
                                        isMutedRow: false
                                    )
                                }
                            }

                            let inactiveIndices = disabledTemplateIndices
                            if !inactiveIndices.isEmpty {
                                Rectangle()
                                    .fill(tokens.divider)
                                    .frame(height: 1)
                                    .padding(.horizontal, 8)
                                    .padding(.top, 8)
                                    .padding(.bottom, 4)

                                Button {
                                    if reduceMotion {
                                        showingDisabledTemplates.toggle()
                                    } else {
                                        withAnimation(QuickDesignTokens.Springs.gentle.animation) {
                                            showingDisabledTemplates.toggle()
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 10.5, weight: .semibold))
                                            .foregroundStyle(tokens.secondaryText)
                                            .rotationEffect(.degrees(showingDisabledTemplates ? 90 : 0))
                                            .animation(QuickDesignTokens.Springs.gentle.animation(reduceMotion: reduceMotion), value: showingDisabledTemplates)
                                            .frame(width: 14)

                                        Text("更多模板（\(inactiveIndices.count)）")
                                            .font(QuickDesignTokens.Typography.bodyMediumFont)
                                            .monospacedDigit()
                                            .foregroundStyle(tokens.secondaryText)

                                        Text("默认折叠已停用项，勾选即可启用到主列表")
                                            .font(QuickDesignTokens.Typography.captionFont)
                                            .foregroundStyle(tokens.tertiaryText)
                                            .lineLimit(1)

                                        Spacer()
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 8)
                                    .background(tokens.subtleControlBg.opacity(0.7), in: RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous))
                                    .contentShape(RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(showingDisabledTemplates ? "收起更多模板，共 \(inactiveIndices.count) 项" : "展开更多模板，共 \(inactiveIndices.count) 项")

                                if showingDisabledTemplates {
                                    ForEach(inactiveIndices, id: \.self) { index in
                                        templateRowContainer(
                                            binding: $state.settings.newFile.templates[index],
                                            allowDragReorder: true,
                                            isMutedRow: true
                                        )
                                        .transition(
                                            reduceMotion
                                                ? .opacity
                                                : .opacity.combined(with: .move(edge: .top))
                                        )
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 6)
                }
                .onHover { _ in
                    if draggingID != nil && NSEvent.pressedMouseButtons == 0 {
                        draggingID = nil
                        dropTarget = nil
                    }
                }
            }
            .frostGlassCard(cornerRadius: QuickRadii.panel)

            HStack(spacing: 10) {
                Button("上移") { moveSelected(offset: -1) }
                    .buttonStyle(FrostSecondaryPillButtonStyle())
                    .disabled(!canMoveSelected(offset: -1))

                Button("下移") { moveSelected(offset: 1) }
                    .buttonStyle(FrostSecondaryPillButtonStyle())
                    .disabled(!canMoveSelected(offset: 1))

                Button("编辑内容…") {
                    if let selectedID,
                       let tpl = state.settings.newFile.templates.first(where: { $0.id == selectedID }) {
                        sheetTemplate = tpl
                    }
                }
                .buttonStyle(FrostSecondaryPillButtonStyle())
                .disabled(!canEditSelectedTemplate)

                Button("删除") { removeSelected() }
                    .buttonStyle(FrostSecondaryPillButtonStyle())
                    .disabled(selectedID == nil || selectedID == "tpl.custom")

                Spacer()

                Button("补充开发者预设") { state.addMissingDeveloperPresets() }
                    .buttonStyle(FrostSecondaryPillButtonStyle())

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
                Spacer()
            }
            .font(QuickDesignTokens.Typography.bodyFont)
            .toggleStyle(.switch)
            .controlSize(.small)
            .padding(14)
            .frostGlassCard(cornerRadius: QuickRadii.panel)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 18)
        .sheet(item: $sheetTemplate) { draft in
            QuickSuiteThemedRoot(themeStore: themeStore) {
                TemplateEditorSheet(draft: draft) { saved in
                    state.upsertCustomTextTemplate(saved)
                }
                .background(WindowAppearanceSync(appearance: themeStore.nsAppearance))
            }
        }
    }

    private var canEditSelectedTemplate: Bool {
        guard let selectedID,
              let tpl = state.settings.newFile.templates.first(where: { $0.id == selectedID }) else {
            return false
        }
        return tpl.kind == .text
    }

    @ViewBuilder
    private func templateRowContainer(
        binding: Binding<NewFileTemplateItem>,
        allowDragReorder: Bool,
        isMutedRow: Bool
    ) -> some View {
        let tplID = binding.wrappedValue.id
        let isDragging = allowDragReorder && draggingID == tplID
        let showTopLine = allowDragReorder && dropTarget?.itemID == tplID && dropTarget?.insertAfter == false
        let showBottomLine = allowDragReorder && dropTarget?.itemID == tplID && dropTarget?.insertAfter == true

        VStack(spacing: 0) {
            if showTopLine {
                ReorderInsertionLine()
                    .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .leading)))
            }

            let row = TemplateListRowView(
                template: binding,
                isSelected: selectedID == tplID,
                isEditing: editingID == tplID,
                isDragging: isDragging,
                showDragHandle: allowDragReorder,
                isMutedRow: isMutedRow,
                editingName: $editingName,
                onSelect: { selectedID = tplID },
                onStartEdit: {
                    editingName = binding.wrappedValue.name
                    editingID = tplID
                },
                onCommitEdit: {
                    let trimmed = editingName.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        binding.wrappedValue.name = trimmed
                        state.persistSettings()
                    }
                    editingID = nil
                },
                onCancelEdit: { editingID = nil },
                onPersist: {
                    if reduceMotion {
                        state.persistSettings()
                    } else {
                        withAnimation(QuickDesignTokens.Springs.gentle.animation) {
                            state.persistSettings()
                        }
                    }
                }
            )

            if allowDragReorder {
                row
                    .onDrag {
                        draggingID = tplID
                        return NSItemProvider(object: "quickext-tpl:\(tplID)" as NSString)
                    }
                    .onDrop(
                        of: [.text],
                        delegate: TemplateReorderDropDelegate(
                            targetID: tplID,
                            items: $state.settings.newFile.templates,
                            draggingID: $draggingID,
                            dropTarget: $dropTarget,
                            reduceMotion: reduceMotion,
                            onCommit: { state.persistSettings() }
                        )
                    )
            } else {
                row
            }

            if showBottomLine {
                ReorderInsertionLine()
                    .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .leading)))
            }
        }
        .animation(QuickDesignTokens.Springs.snappy.animation(reduceMotion: reduceMotion), value: dropTarget)
    }

    private func removeSelected() {
        guard let selectedID, selectedID != "tpl.custom" else { return }
        state.settings.newFile.templates.removeAll { $0.id == selectedID }
        self.selectedID = nil
        state.persistSettings()
    }

    private func canMoveSelected(offset: Int) -> Bool {
        guard !isSearching,
              let selectedID,
              let selected = state.settings.newFile.templates.first(where: { $0.id == selectedID }) else {
            return false
        }
        let group = selected.enabled ? enabledTemplateIndices : disabledTemplateIndices
        guard let pos = group.firstIndex(where: { state.settings.newFile.templates[$0].id == selectedID }) else {
            return false
        }
        let targetPos = pos + offset
        return targetPos >= 0 && targetPos < group.count
    }

    private func moveSelected(offset: Int) {
        guard !isSearching,
              let selectedID,
              let selected = state.settings.newFile.templates.first(where: { $0.id == selectedID }) else {
            return
        }
        let group = selected.enabled ? enabledTemplateIndices : disabledTemplateIndices
        guard let pos = group.firstIndex(where: { state.settings.newFile.templates[$0].id == selectedID }) else {
            return
        }
        let targetPos = pos + offset
        guard targetPos >= 0 && targetPos < group.count else { return }
        let idx = group[pos]
        let target = group[targetPos]
        if reduceMotion {
            state.settings.newFile.templates.swapAt(idx, target)
        } else {
            withAnimation(QuickDesignTokens.Springs.snappy.animation) {
                state.settings.newFile.templates.swapAt(idx, target)
            }
        }
        state.persistSettings()
    }
}

private struct TemplateListRowView: View {
    @Binding var template: NewFileTemplateItem
    let isSelected: Bool
    let isEditing: Bool
    let isDragging: Bool
    var showDragHandle: Bool = true
    var isMutedRow: Bool = false
    @Binding var editingName: String
    let onSelect: () -> Void
    let onStartEdit: () -> Void
    let onCommitEdit: () -> Void
    let onCancelEdit: () -> Void
    let onPersist: () -> Void

    @Environment(\.quickSuiteTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var isHovered = false
    @State private var showingPreview = false
    @State private var hoverPreviewTask: Task<Void, Never>?

    var body: some View {
        HStack(spacing: 12) {
            if showDragHandle {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(isHovered || isSelected ? tokens.secondaryText : tokens.tertiaryText)
                    .frame(width: 14)
                    .help("按住拖动调整右键菜单顺序")
            }

            Toggle("", isOn: Binding(
                get: { template.enabled },
                set: { template.enabled = $0; onPersist() }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.small)
            .frame(width: 48, alignment: .leading)

            Image(nsImage: FolderIconRenderer.menuIcon(forTemplate: template, size: 20))
                .resizable()
                .frame(width: 20, height: 20)
                .frame(width: 30, alignment: .leading)
                .opacity(isMutedRow ? 0.72 : 1.0)

            if isEditing {
                TextField("模板名称", text: $editingName, onCommit: onCommitEdit)
                    .textFieldStyle(.roundedBorder)
                    .onExitCommand(perform: onCancelEdit)
            } else {
                HStack(spacing: 6) {
                    Text(template.name)
                        .font(.system(size: QuickDesignTokens.Typography.body, weight: isSelected ? .semibold : .regular))
                        .foregroundStyle(isSelected ? tokens.selectionFg : (isMutedRow ? tokens.secondaryText : tokens.text))
                        .lineLimit(1)

                    if isHovered && !isDragging {
                        Image(systemName: "doc.text.magnifyingglass")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(tokens.tertiaryText)
                            .transition(.opacity)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
                .onTapGesture(count: 2) {
                    cancelHoverPreview()
                    onStartEdit()
                }
                .onTapGesture(count: 1) {
                    onSelect()
                }
            }

            Text(template.suffix.isEmpty ? "—" : ".\(template.suffix)")
                .font(QuickDesignTokens.Typography.monoFont)
                .foregroundStyle(isMutedRow ? tokens.tertiaryText : tokens.secondaryText)
                .frame(width: 66, alignment: .leading)

            Toggle("", isOn: Binding(
                get: { template.pinToMainMenu },
                set: { template.pinToMainMenu = $0; onPersist() }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.small)
            .frame(width: 72, alignment: .center)
            .disabled(!template.enabled)
            .opacity(template.enabled ? 1.0 : 0.45)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background {
            if isDragging {
                RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous)
                    .fill(tokens.selectionBg.opacity(0.6))
                    .overlay(
                        RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous)
                            .strokeBorder(
                                tokens.accent.opacity(0.5),
                                style: StrokeStyle(lineWidth: 1, dash: [4, 3])
                            )
                    )
            } else if isSelected {
                RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous)
                    .fill(tokens.selectionBg)
            } else if isHovered {
                RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous)
                    .fill(tokens.subtleControlBg)
            }
        }
        .overlay(alignment: .leading) {
            if isSelected && !isDragging {
                RoundedRectangle(cornerRadius: QuickDesignTokens.Selection.indicatorCornerRadius, style: .continuous)
                    .fill(tokens.selectionIndicator)
                    .frame(width: QuickDesignTokens.Selection.indicatorWidth)
                    .padding(.vertical, QuickDesignTokens.Selection.indicatorVerticalInset)
            }
        }
        .opacity(isDragging ? 0.42 : 1.0)
        .scaleEffect(isDragging && !reduceMotion ? 0.99 : 1.0)
        .contentShape(RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous))
        .onTapGesture { onSelect() }
        .onHover { hovering in
            isHovered = hovering
            if hovering && !isEditing && !isDragging {
                scheduleHoverPreview()
            } else {
                cancelHoverPreview()
            }
        }
        .onChange(of: isDragging) { _, dragging in
            if dragging { cancelHoverPreview() }
        }
        .onChange(of: isEditing) { _, editing in
            if editing { cancelHoverPreview() }
        }
        .onDisappear {
            cancelHoverPreview()
        }
        .popover(isPresented: $showingPreview, arrowEdge: .trailing) {
            TemplateHoverPreviewPopover(template: template)
        }
        .animation(QuickDesignTokens.Springs.snappy.animation(reduceMotion: reduceMotion), value: isDragging)
        .animation(QuickDesignTokens.Springs.snappy.animation(reduceMotion: reduceMotion), value: isHovered)
    }

    private func scheduleHoverPreview() {
        hoverPreviewTask?.cancel()
        hoverPreviewTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(320))
            guard !Task.isCancelled, isHovered, !isEditing, !isDragging else { return }
            showingPreview = true
        }
    }

    private func cancelHoverPreview() {
        hoverPreviewTask?.cancel()
        hoverPreviewTask = nil
        if showingPreview {
            showingPreview = false
        }
    }
}

private struct TemplateHoverPreviewPopover: View {
    let template: NewFileTemplateItem
    @Environment(\.quickSuiteTokens) private var tokens

    private var defaultFilename: String {
        if template.kind == .customPrompt {
            return "创建时手动输入文件名"
        }
        return template.suffix.isEmpty ? template.defaultStem : "\(template.defaultStem).\(template.suffix)"
    }

    private var kindDisplayName: String {
        switch template.kind {
        case .customPrompt: return "交互命名创建"
        case .text: return "文本模板"
        case .officeDocx: return "Word / OpenXML 文档"
        case .officeXlsx: return "Excel / OpenXML 表格"
        case .officePptx: return "PPT / OpenXML 演示"
        case .binaryStub: return "iWork 文档模板"
        case .importedFile: return "自定义导入文件"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(nsImage: FolderIconRenderer.menuIcon(forTemplate: template, size: 24))
                    .resizable()
                    .frame(width: 24, height: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(template.name)
                        .font(QuickDesignTokens.Typography.titleFont)
                        .foregroundStyle(tokens.text)
                    Text(defaultFilename)
                        .font(QuickDesignTokens.Typography.monoFont)
                        .foregroundStyle(tokens.secondaryText)
                }
                Spacer(minLength: 6)
                Text(kindDisplayName)
                    .font(QuickDesignTokens.Typography.captionFont)
                    .foregroundStyle(tokens.accent)
            }

            Rectangle().fill(tokens.divider).frame(height: 1)

            if template.kind == .text {
                let previewText = template.body.trimmingCharacters(in: .whitespacesAndNewlines)
                if previewText.isEmpty {
                    Text("默认正文为空文件，创建后可直接编辑。")
                        .font(QuickDesignTokens.Typography.captionFont)
                        .foregroundStyle(tokens.secondaryText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .background(tokens.surface.opacity(0.65), in: RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous))
                } else {
                    Text(template.body)
                        .font(QuickDesignTokens.Typography.monoFont)
                        .foregroundStyle(tokens.text)
                        .lineLimit(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .background(tokens.surface.opacity(0.75), in: RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous)
                                .strokeBorder(tokens.borderHairline, lineWidth: 1)
                        )
                }
            } else {
                VStack(alignment: .leading, spacing: 5) {
                    Text(nonTextSummary)
                        .font(QuickDesignTokens.Typography.bodyFont)
                        .foregroundStyle(tokens.text.opacity(0.90))
                    if let importedPath = template.importedRelativePath, !importedPath.isEmpty {
                        Text("存储文件：\(importedPath)")
                            .font(QuickDesignTokens.Typography.monoFont)
                            .foregroundStyle(tokens.secondaryText)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(tokens.surface.opacity(0.65), in: RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous))
            }

            HStack(spacing: 12) {
                Text(template.enabled ? "状态：已启用" : "状态：未启用")
                Text("·")
                Text(template.pinToMainMenu ? "已置顶主菜单" : "位于「新建文件」子菜单")
            }
            .font(QuickDesignTokens.Typography.captionFont)
            .foregroundStyle(tokens.tertiaryText)
        }
        .padding(14)
        .frame(width: 320)
        .quickGlassCard(tier: .popover, cornerRadius: QuickRadii.panel, expandsWidth: false)
    }

    private var nonTextSummary: String {
        switch template.kind {
        case .customPrompt:
            return "触发时弹出对话框输入自定义文件名与扩展名，由 Rust 独占防覆盖创建。"
        case .officeDocx, .officeXlsx, .officePptx:
            return "由内置 OfficeTemplateFactory 生成标准合法 OpenXML 空白文档，可直接被 Office / WPS / Numbers / Keynote 打开。"
        case .binaryStub:
            return "创建标准 iWork 文档占位文件，方便右键快速起稿。"
        case .importedFile:
            return "完整拷贝已导入的本地模板文件内容，并自动顺延重名序号。"
        case .text:
            return ""
        }
    }
}

private struct TemplateReorderDropDelegate: DropDelegate {
    let targetID: String
    @Binding var items: [NewFileTemplateItem]
    @Binding var draggingID: String?
    @Binding var dropTarget: TemplateDropTarget?
    let reduceMotion: Bool
    let onCommit: () -> Void

    func dropEntered(info: DropInfo) {
        updateTarget(info: info)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        guard draggingID != nil else { return DropProposal(operation: .cancel) }
        updateTarget(info: info)
        return DropProposal(operation: .move)
    }

    func dropExited(info: DropInfo) {
        if dropTarget?.itemID == targetID {
            dropTarget = nil
        }
    }

    func performDrop(info: DropInfo) -> Bool {
        defer {
            draggingID = nil
            dropTarget = nil
        }
        guard let draggedID = draggingID,
              draggedID != targetID,
              let fromIdx = items.firstIndex(where: { $0.id == draggedID }),
              let targetIdx = items.firstIndex(where: { $0.id == targetID }) else {
            return false
        }
        let insertAfter = info.location.y > 19
        var destination = insertAfter ? targetIdx + 1 : targetIdx
        if fromIdx < destination {
            destination -= 1
        }
        guard destination != fromIdx, destination >= 0, destination <= items.count else {
            return true
        }
        let applyMove = {
            let moved = items.remove(at: fromIdx)
            items.insert(moved, at: min(destination, items.count))
        }
        if reduceMotion {
            applyMove()
        } else {
            withAnimation(QuickDesignTokens.Springs.snappy.animation) {
                applyMove()
            }
        }
        onCommit()
        return true
    }

    private func updateTarget(info: DropInfo) {
        guard let draggedID = draggingID, draggedID != targetID else {
            if dropTarget?.itemID == targetID {
                dropTarget = nil
            }
            return
        }
        let next = TemplateDropTarget(itemID: targetID, insertAfter: info.location.y > 19)
        if dropTarget != next {
            dropTarget = next
        }
    }
}

private struct TemplateEditorSheet: View {
    @State var draft: NewFileTemplateItem
    let onSave: (NewFileTemplateItem) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.quickSuiteTokens) private var tokens

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("编辑文本模板")
                .font(QuickDesignTokens.Typography.pageTitleFont)
                .foregroundStyle(tokens.text)

            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 10) {
                GridRow {
                    Text("菜单显示名").foregroundStyle(tokens.secondaryText)
                    TextField("例如：Java / README", text: $draft.name)
                        .textFieldStyle(.roundedBorder)
                }
                GridRow {
                    Text("默认文件名").foregroundStyle(tokens.secondaryText)
                    TextField("例如：Main 或 .gitignore", text: $draft.defaultStem)
                        .textFieldStyle(.roundedBorder)
                }
                GridRow {
                    Text("扩展名后缀").foregroundStyle(tokens.secondaryText)
                    TextField("留空表示无后缀（如 Dockerfile）", text: $draft.suffix)
                        .textFieldStyle(.roundedBorder)
                }
            }
            .font(QuickDesignTokens.Typography.bodyFont)

            Toggle("置顶到右键主菜单", isOn: $draft.pinToMainMenu)
                .font(QuickDesignTokens.Typography.bodyFont)
                .toggleStyle(.switch)
                .controlSize(.small)

            Text("初始文本内容")
                .font(QuickDesignTokens.Typography.captionFont)
                .foregroundStyle(tokens.secondaryText)

            TextEditor(text: $draft.body)
                .font(QuickDesignTokens.Typography.monoFont)
                .scrollContentBackground(.hidden)
                .frame(height: 170)
                .padding(6)
                .background(tokens.surface, in: RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous)
                        .strokeBorder(tokens.borderControl, lineWidth: 1)
                )

            HStack {
                Spacer()
                Button("取消") { dismiss() }
                    .buttonStyle(FrostSecondaryPillButtonStyle())
                Button("保存模板") {
                    draft.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
                    draft.defaultStem = draft.defaultStem.trimmingCharacters(in: .whitespacesAndNewlines)
                    draft.suffix = draft.suffix.trimmingCharacters(in: .whitespacesAndNewlines)
                        .trimmingCharacters(in: CharacterSet(charactersIn: "."))
                    if !draft.name.isEmpty, !draft.defaultStem.isEmpty {
                        onSave(draft)
                        dismiss()
                    }
                }
                .buttonStyle(FrostPrimaryPillButtonStyle())
                .disabled(draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || draft.defaultStem.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 480)
        .background(tokens.canvas)
    }
}
