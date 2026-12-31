import AppKit
import SwiftUI

struct QuickActionSheetView: View {
    @Bindable var state: FrostClickAppState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.quickSuiteTokens) private var tokens

    @State private var showingMoveDestPicker = false

    private var targets: [URL] {
        state.serviceReceivedURLs
    }

    private var enabledApps: [ToolboxActionItem] {
        state.settings.toolbox.items.filter {
            $0.enabled && $0.kind == .openApp && ($0.appPath.map { FileManager.default.fileExists(atPath: $0) } ?? false)
        }
    }

    private var enabledTemplates: [NewFileTemplateItem] {
        state.settings.newFile.templates.filter(\.enabled)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: "bolt.circle.fill")
                    .font(.title2)
                    .foregroundStyle(tokens.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("快捷扩展快捷动作（系统服务 / 手选执行）")
                        .font(.headline)
                        .foregroundStyle(tokens.text)
                    Text("适用于 iCloud、OneDrive、桌面或任意受限目录的直达处理。")
                        .font(.caption)
                        .foregroundStyle(tokens.secondaryText)
                }
                Spacer()
                Button("选择目标…") {
                    state.pickServiceTargets()
                }
                .buttonStyle(FrostSecondaryPillButtonStyle())
            }

            targetListCard

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    if !enabledApps.isEmpty {
                        sectionCard(title: "用常用终端 / IDE 打开", icon: "terminal") {
                            FlowWrapGrid(columns: 3) {
                                ForEach(enabledApps) { app in
                                    Button {
                                        state.executeQuickAction(.openApp, payloadId: app.id, extraParam: app.appPath)
                                    } label: {
                                        Label {
                                            Text(app.displayName).lineLimit(1)
                                        } icon: {
                                            Image(nsImage: FolderIconRenderer.menuIcon(forToolbox: app, size: 16))
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                    .buttonStyle(FrostSecondaryPillButtonStyle())
                                    .disabled(targets.isEmpty)
                                }
                            }
                        }
                    }

                    if !enabledTemplates.isEmpty {
                        sectionCard(title: "在目标所在目录新建文件", icon: "doc.badge.plus") {
                            FlowWrapGrid(columns: 4) {
                                ForEach(enabledTemplates.prefix(12)) { tpl in
                                    Button {
                                        state.executeQuickAction(
                                            .createNewFile,
                                            payloadId: tpl.id,
                                            extraParam: tpl.kind == .customPrompt ? "customPrompt" : nil
                                        )
                                    } label: {
                                        Label {
                                            Text(tpl.name).lineLimit(1)
                                        } icon: {
                                            Image(nsImage: FolderIconRenderer.menuIcon(forTemplate: tpl, size: 15))
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                    .buttonStyle(FrostSecondaryPillButtonStyle())
                                    .disabled(targets.isEmpty)
                                }
                            }
                        }
                    }

                    if state.quickNoteInstalled {
                        sectionCard(title: "快捷笔记（QuickNote 联动）", icon: "square.and.pencil") {
                            FlowWrapGrid(columns: 3) {
                                quickToolButton("用快捷笔记打开", systemImage: "square.and.pencil", kind: .quickNoteOpen)
                            }
                        }
                    }

                    sectionCard(title: "快捷压缩（QuickZip 联动）", icon: "archivebox.fill") {
                        FlowWrapGrid(columns: 3) {
                            quickToolButton("压缩到此文件夹", systemImage: "doc.zipper", kind: .quickZipCompressHere)
                            quickToolButton("压缩到其他文件夹…", systemImage: "folder.badge.plus", kind: .quickZipCompressToFolder)
                            quickToolButton("自定义压缩（密码/分卷）", systemImage: "lock.doc", kind: .quickZipCompressCustom)
                            quickToolButton("解压到当前文件夹", systemImage: "arrow.up.bin", kind: .quickZipExtractHere)
                            quickToolButton("解压到同名文件夹", systemImage: "folder", kind: .quickZipExtractToSubfolder)
                            quickToolButton("在快捷压缩中浏览", systemImage: "eye", kind: .quickZipBrowse)
                        }
                    }

                    sectionCard(title: "文件工具与传输", icon: "wrench.and.screwdriver") {
                        FlowWrapGrid(columns: 3) {
                            quickToolButton("拷贝路径", systemImage: "link", kind: .copyPath)
                            quickToolButton("拷贝名称", systemImage: "doc.on.clipboard", kind: .copyFilename)
                            quickToolButton("文件信息", systemImage: "info.circle", kind: .fileInfo)
                            quickToolButton("隔空投送", systemImage: "dot.radiowaves.left.and.right", kind: .airDrop)
                            quickToolButton("加入常用目录", systemImage: "heart", kind: .addFavorite)
                            quickToolButton("恢复默认图标", systemImage: "arrow.uturn.backward.circle", kind: .resetFolderIcon)
                        }

                        if !state.settings.sendTo.destinations.isEmpty {
                            Rectangle().fill(tokens.divider).frame(height: 1).padding(.vertical, 4)
                            HStack(spacing: 8) {
                                Text("快速复制到：")
                                    .font(.caption)
                                    .foregroundStyle(tokens.secondaryText)
                                ForEach(state.settings.sendTo.destinations.prefix(4)) { dest in
                                    let home = SharedContainerStore.realUserHomeURL()
                                    let resolved = dest.resolvedURL(homeDirectory: home).path
                                    Button(dest.displayName) {
                                        state.executeQuickAction(.copyToFolder, payloadId: dest.id, extraParam: resolved)
                                    }
                                    .buttonStyle(FrostSecondaryPillButtonStyle())
                                    .disabled(targets.isEmpty)
                                }
                                Spacer()
                            }
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)

            HStack {
                if let err = state.lastErrorMessage {
                    Label(err, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(tokens.statusDangerFg)
                } else {
                    Text(state.lastStatusMessage)
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(tokens.secondaryText)
                }
                Spacer()
                Button("关闭") {
                    dismiss()
                }
                .buttonStyle(FrostSecondaryPillButtonStyle())
            }
        }
        .padding(18)
        .frame(minWidth: 620, minHeight: 480)
        .background(tokens.canvas)
        .hideMacOSScrollBars(trigger: state.serviceReceivedURLs.count)
    }

    private var targetListCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("当前已选目标（\(targets.count) 项）")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(tokens.secondaryText)
                Spacer()
            }
            if targets.isEmpty {
                Text("暂未接收到文件目标，可点击右上角「选择目标…」或从 Finder「服务 → 用快捷扩展打开…」触发。")
                    .font(.caption)
                    .foregroundStyle(tokens.secondaryText)
            } else {
                ForEach(targets.prefix(4), id: \.path) { url in
                    HStack(spacing: 8) {
                        Image(nsImage: FolderIconRenderer.menuIcon(forFolderPath: url.path, size: 16))
                            .resizable()
                            .frame(width: 16, height: 16)
                        Text(url.lastPathComponent)
                            .font(.callout.weight(.medium))
                        Text(url.path)
                            .font(.caption.monospaced())
                            .foregroundStyle(tokens.secondaryText)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                if targets.count > 4 {
                    Text("另有 \(targets.count - 4) 个已选项目…")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(tokens.secondaryText)
                }
            }
        }
        .padding(12)
        .frostGlassCard(cornerRadius: QuickRadii.panel)
    }

    private func sectionCard<Content: View>(title: String, icon: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
            content()
        }
        .padding(14)
        .frostGlassCard(cornerRadius: QuickRadii.panel)
    }

    private func quickToolButton(_ title: String, systemImage: String, kind: ExtensionCommandKind) -> some View {
        Button {
            state.executeQuickAction(kind)
        } label: {
            Label(title, systemImage: systemImage)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(FrostSecondaryPillButtonStyle())
        .disabled(targets.isEmpty)
    }
}

private struct FlowWrapGrid<Content: View>: View {
    let columns: Int
    @ViewBuilder let content: () -> Content

    var body: some View {
        let gridCols = Array(repeating: GridItem(.flexible(), spacing: 8), count: max(1, columns))
        LazyVGrid(columns: gridCols, spacing: 8) {
            content()
        }
    }
}
