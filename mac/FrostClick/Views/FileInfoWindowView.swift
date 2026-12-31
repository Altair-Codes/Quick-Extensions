import AppKit
import SwiftUI

struct FileInfoWindowView: View {
    let items: [FileInfoItemDetails]
    @Environment(\.quickSuiteTokens) private var tokens

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                if items.isEmpty {
                    Text("暂无文件信息")
                        .foregroundStyle(tokens.secondaryText)
                        .padding(20)
                } else {
                    ForEach(items) { item in
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 12) {
                                Image(nsImage: FolderIconRenderer.menuIcon(forFolderPath: item.path, size: 36))
                                    .resizable()
                                    .frame(width: 36, height: 36)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.name)
                                        .font(.headline)
                                        .foregroundStyle(tokens.text)
                                    Text(item.typeDescription)
                                        .font(.caption)
                                        .foregroundStyle(tokens.secondaryText)
                                }
                                Spacer()
                                Button("拷贝路径") {
                                    NSPasteboard.general.clearContents()
                                    NSPasteboard.general.setString(item.path, forType: .string)
                                }
                                .buttonStyle(FrostSecondaryPillButtonStyle())
                                .controlSize(.small)
                            }

                            Rectangle().fill(tokens.divider).frame(height: 1)

                            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                                GridRow {
                                    Text("大小").foregroundStyle(tokens.secondaryText)
                                    Text("\(ByteCountFormatter.string(fromByteCount: Int64(item.byteSize), countStyle: .file))（\(item.byteSize) 字节）")
                                        .monospacedDigit()
                                        .textSelection(.enabled)
                                }
                                if let count = item.itemCount {
                                    GridRow {
                                        Text("包含项目").foregroundStyle(tokens.secondaryText)
                                        Text("\(count) 项")
                                            .monospacedDigit()
                                    }
                                }
                                GridRow {
                                    Text("权限").foregroundStyle(tokens.secondaryText)
                                    Text(item.posixPermissions).font(.caption.monospaced().monospacedDigit())
                                }
                                if let created = item.createdAt {
                                    GridRow {
                                        Text("创建时间").foregroundStyle(tokens.secondaryText)
                                        Text(created.formatted(date: .abbreviated, time: .standard))
                                            .monospacedDigit()
                                    }
                                }
                                if let modified = item.modifiedAt {
                                    GridRow {
                                        Text("修改时间").foregroundStyle(tokens.secondaryText)
                                        Text(modified.formatted(date: .abbreviated, time: .standard))
                                            .monospacedDigit()
                                    }
                                }
                                GridRow {
                                    Text("位置").foregroundStyle(tokens.secondaryText)
                                    Text(item.path)
                                        .font(.caption.monospaced())
                                        .textSelection(.enabled)
                                }
                                if let md5 = item.md5 {
                                    GridRow {
                                        Text("MD5").foregroundStyle(tokens.secondaryText)
                                        HStack(spacing: 8) {
                                            Text(md5)
                                                .font(.caption.monospaced().monospacedDigit())
                                                .textSelection(.enabled)
                                            Button("复制") {
                                                NSPasteboard.general.clearContents()
                                                NSPasteboard.general.setString(md5, forType: .string)
                                            }
                                            .buttonStyle(.borderless)
                                            .font(.caption)
                                            .foregroundStyle(tokens.accent)
                                        }
                                    }
                                }
                                if let sha256 = item.sha256 {
                                    GridRow {
                                        Text("SHA-256").foregroundStyle(tokens.secondaryText)
                                        HStack(spacing: 8) {
                                            Text(sha256)
                                                .font(.caption.monospaced().monospacedDigit())
                                                .textSelection(.enabled)
                                            Button("复制") {
                                                NSPasteboard.general.clearContents()
                                                NSPasteboard.general.setString(sha256, forType: .string)
                                            }
                                            .buttonStyle(.borderless)
                                            .font(.caption)
                                            .foregroundStyle(tokens.accent)
                                        }
                                    }
                                }
                            }
                            .font(.callout)
                        }
                        .padding(16)
                        .frostGlassCard(cornerRadius: QuickRadii.panel)
                    }
                }
            }
            .padding(16)
        }
        .scrollIndicators(.hidden)
        .frame(minWidth: 480, minHeight: 340)
        .background(tokens.canvas)
        .hideMacOSScrollBars(trigger: items.count)
    }
}
