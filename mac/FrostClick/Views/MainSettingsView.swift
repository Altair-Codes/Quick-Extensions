import SwiftUI

struct MainSettingsView: View {
    @Bindable var state: FrostClickAppState
    @Bindable var updateManager: AppUpdateManager

    var body: some View {
        NavigationSplitView {
            VStack(spacing: 0) {
                sidebarHeader
                List(SettingsSection.allCases, selection: $state.selectedSection) { section in
                    HStack(spacing: 10) {
                        Image(systemName: section.systemImage)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 24, height: 24)
                            .background(Color(nsColor: section.badgeColor).gradient, in: RoundedRectangle(cornerRadius: 6, style: .continuous))

                        Text(section.title)
                            .font(.body)

                        Spacer()

                        if section == .updates, case .available = updateManager.phase {
                            Circle()
                                .fill(Color.cyan)
                                .frame(width: 8, height: 8)
                        }
                    }
                    .padding(.vertical, 3)
                    .tag(section)
                }
                .listStyle(.sidebar)

                Divider()
                sidebarFooter
            }
            .navigationSplitViewColumnWidth(min: 195, ideal: 215, max: 240)
        } detail: {
            VStack(spacing: 0) {
                detailView
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                statusBar
            }
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .navigationSplitViewStyle(.balanced)
    }

    private var sidebarHeader: some View {
        VStack(spacing: 6) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .shadow(color: .cyan.opacity(0.25), radius: 8, y: 3)

            Text("霜键 · FrostClick")
                .font(.headline)

            Text("v\(updateManager.currentVersion) · 一键触达，无限可能。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 10)
    }

    private var sidebarFooter: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(state.extensionEnabled == true ? Color.green : Color.orange)
                .frame(width: 8, height: 8)
            Text(state.extensionEnabled == true ? "Finder 扩展已启用" : "Finder 扩展未启用")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Button {
                state.openExtensionSettings()
            } label: {
                Image(systemName: "gearshape")
                    .font(.caption)
            }
            .buttonStyle(.borderless)
            .help("打开系统扩展设置")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }

    @ViewBuilder
    private var detailView: some View {
        switch state.selectedSection {
        case .general:
            GeneralSettingsView(state: state)
        case .newFile:
            NewFileSettingsView(state: state)
        case .sendTo:
            SendToSettingsView(state: state)
        case .favorites:
            FavoritesSettingsView(state: state)
        case .folderIcons:
            FolderIconSettingsView(state: state)
        case .toolbox:
            ToolboxSettingsView(state: state)
        case .updates:
            UpdatesSettingsView(updateManager: updateManager)
        }
    }

    private var statusBar: some View {
        HStack(spacing: 8) {
            if let err = state.lastErrorMessage {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                Text(err)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .lineLimit(1)
            } else {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.cyan)
                Text(state.lastStatusMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            Text("r\(state.settings.revision)")
                .font(.caption.monospaced())
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 7)
        .background(.bar)
        .overlay(alignment: .top) { Divider() }
    }
}
