import SwiftUI

struct UpdatesSettingsView: View {
    @Bindable var updateManager: AppUpdateManager

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                versionSummaryCard
                statusDetailCard
            }
            .padding(20)
        }
    }

    private var versionSummaryCard: some View {
        HStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 52, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text("霜键 · FrostClick 应用内更新")
                    .font(.title3.weight(.semibold))
                Text("当前版本：v\(updateManager.currentVersion) (Build \(updateManager.currentBuild) · \(updateManager.currentArch))")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Text("更新源：https://github.com/\(UpdateConstants.repositoryOwner)/\(UpdateConstants.repositoryName)/releases")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Toggle("启动时自动检查", isOn: $updateManager.autoCheckOnLaunch)
                .toggleStyle(.switch)
                .controlSize(.small)

            Button("检查更新") {
                Task {
                    await updateManager.checkForUpdates(silent: false)
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(updateManager.phase.isBusy)
        }
        .padding(16)
        .frostGlassCard()
    }

    private var statusDetailCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("更新状态与安全校验")
                .font(.headline)

            switch updateManager.phase {
            case .idle:
                if let checked = updateManager.lastCheckedAt {
                    Text("上次检查时间：\(checked.formatted(date: .abbreviated, time: .shortened))")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    Text("点击右上角「检查更新」即可从 GitHub Releases 检查最新版本，支持应用内校验 SHA-256 与签名后自动替换重启。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

            case .checking:
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("正在拉取最新 update-manifest.json …")
                        .font(.callout)
                }

            case let .upToDate(ver):
                Label("当前已安装最新版本（v\(ver)）。", systemImage: "checkmark.seal.fill")
                    .font(.callout)
                    .foregroundStyle(.green)

            case let .available(manifest, asset):
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("发现新版本 v\(manifest.version) (Build \(manifest.build))", systemImage: "sparkles")
                            .font(.headline)
                            .foregroundStyle(.cyan)
                        Spacer()
                        Text(ByteCountFormatter.string(fromByteCount: Int64(asset.sizeBytes), countStyle: .file))
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                    if !manifest.releaseNotes.isEmpty {
                        Text(manifest.releaseNotes)
                            .font(.callout)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                    }
                    Text("SHA-256：\(asset.sha256)")
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)

                    HStack(spacing: 12) {
                        Button("立即下载更新并重启") {
                            Task {
                                await updateManager.downloadAndInstallUpdate()
                            }
                        }
                        .buttonStyle(.borderedProminent)

                        Button("在浏览器查看 Releases") {
                            updateManager.openReleasesPage()
                        }
                        .buttonStyle(.link)
                    }
                }

            case let .downloading(progress):
                ProgressView(value: progress) {
                    Text("正在下载安装包：\(Int(progress * 100))%")
                        .font(.callout)
                }

            case .verifying:
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("正在校验 SHA-256、Bundle ID 与 codesign 完整性…")
                }

            case .installing:
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("正在备份旧版并原子替换为新版本，即将自动重启…")
                }

            case let .failed(msg):
                VStack(alignment: .leading, spacing: 8) {
                    Label(msg, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                    Button("前往 GitHub Releases") {
                        updateManager.openReleasesPage()
                    }
                    .buttonStyle(.link)
                }
            }
        }
        .padding(16)
        .frostGlassCard()
    }
}
