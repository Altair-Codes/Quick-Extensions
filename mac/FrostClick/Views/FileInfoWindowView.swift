import AppKit
import SwiftUI

struct FileInfoWindowView: View {
    let items: [FileInfoItemDetails]

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                if items.isEmpty {
                    Text("暂无文件信息")
                        .foregroundStyle(.secondary)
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
                                    Text(item.typeDescription)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("拷贝路径") {
                                    NSPasteboard.general.clearContents()
                                    NSPasteboard.general.setString(item.path, forType: .string)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }

                            Divider()

                            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                                GridRow {
                                    Text("大小").foregroundStyle(.secondary)
                                    Text("\(ByteCountFormatter.string(fromByteCount: Int64(item.byteSize), countStyle: .file))（\(item.byteSize) 字节）")
                                        .textSelection(.enabled)
                                }
                                if let count = item.itemCount {
                                    GridRow {
                                        Text("包含项目").foregroundStyle(.secondary)
                                        Text("\(count) 项")
                                    }
                                }
                                GridRow {
                                    Text("权限").foregroundStyle(.secondary)
                                    Text(item.posixPermissions).font(.caption.monospaced())
                                }
                                if let created = item.createdAt {
                                    GridRow {
                                        Text("创建时间").foregroundStyle(.secondary)
                                        Text(created.formatted(date: .abbreviated, time: .standard))
                                    }
                                }
                                if let modified = item.modifiedAt {
                                    GridRow {
                                        Text("修改时间").foregroundStyle(.secondary)
                                        Text(modified.formatted(date: .abbreviated, time: .standard))
                                    }
                                }
                                GridRow {
                                    Text("位置").foregroundStyle(.secondary)
                                    Text(item.path)
                                        .font(.caption.monospaced())
                                        .textSelection(.enabled)
                                }
                                if let md5 = item.md5 {
                                    GridRow {
                                        Text("MD5").foregroundStyle(.secondary)
                                        HStack(spacing: 8) {
                                            Text(md5)
                                                .font(.caption.monospaced())
                                                .textSelection(.enabled)
                                            Button("复制") {
                                                NSPasteboard.general.clearContents()
                                                NSPasteboard.general.setString(md5, forType: .string)
                                            }
                                            .buttonStyle(.borderless)
                                            .font(.caption)
                                        }
                                    }
                                }
                                if let sha256 = item.sha256 {
                                    GridRow {
                                        Text("SHA-256").foregroundStyle(.secondary)
                                        HStack(spacing: 8) {
                                            Text(sha256)
                                                .font(.caption.monospaced())
                                                .textSelection(.enabled)
                                            Button("复制") {
                                                NSPasteboard.general.clearContents()
                                                NSPasteboard.general.setString(sha256, forType: .string)
                                            }
                                            .buttonStyle(.borderless)
                                            .font(.caption)
                                        }
                                    }
                                }
                            }
                            .font(.callout)
                        }
                        .padding(16)
                        .frostGlassCard()
                    }
                }
            }
            .padding(16)
        }
        .scrollIndicators(.hidden)
        .frame(minWidth: 480, minHeight: 340)
        .hideMacOSScrollBars(trigger: items.count)
    }
}
