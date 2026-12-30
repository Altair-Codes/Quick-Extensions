import SwiftUI

struct MainSettingsView: View {
    @Bindable var state: FrostClickAppState
    @Bindable var updateManager: AppUpdateManager

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(SettingsSection.allCases) { section in
                        sidebarRow(section)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 12)

                Spacer(minLength: 0)

                sidebarFooter
            }
            .frame(width: 184)
            .frame(maxHeight: .infinity)
            .background(colorScheme == .dark ? Color.black.opacity(0.15) : Color(nsColor: .windowBackgroundColor))

            Divider()

            ZStack(alignment: .bottom) {
                detailView
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .hideMacOSScrollBars(trigger: state.selectedSection)

                if let err = state.lastErrorMessage {
                    toastBanner(text: err, isError: true)
                } else if state.lastStatusMessage != "已就绪" {
                    toastBanner(text: state.lastStatusMessage, isError: false)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(detailBackground)
        }
    }

    private var detailBackground: Color {
        colorScheme == .dark
            ? Color(nsColor: .windowBackgroundColor)
            : Color(red: 0.968, green: 0.975, blue: 0.985)
    }

    private func sidebarRow(_ section: SettingsSection) -> some View {
        let isSelected = state.selectedSection == section
        return Button {
            state.selectedSection = section
        } label: {
            HStack(spacing: 10) {
                Image(systemName: section.systemImage)
                    .font(.system(size: 13.5, weight: .medium))
                    .frame(width: 18, alignment: .center)
                Text(section.title)
                    .font(.system(size: 13.5, weight: isSelected ? .semibold : .regular))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 0)
                if section == .settings, case .available = updateManager.phase {
                    Circle()
                        .fill(isSelected ? Color.white : Color.cyan)
                        .frame(width: 7, height: 7)
                }
            }
            .foregroundStyle(isSelected ? Color.white : Color.primary.opacity(0.88))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isSelected ? Color.accentColor : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var sidebarFooter: some View {
        VStack(alignment: .leading, spacing: 6) {
            Divider()
            HStack(spacing: 6) {
                Circle()
                    .fill(state.extensionEnabled == true ? Color.green : Color.orange)
                    .frame(width: 7, height: 7)
                Text(state.extensionEnabled == true ? "扩展已启用" : "扩展未启用")
                    .font(.caption)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 4)
                Text("v\(updateManager.currentVersion)")
                    .font(.caption.monospaced())
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 10)
            .padding(.top, 4)
        }
    }

    @ViewBuilder
    private var detailView: some View {
        switch state.selectedSection {
        case .overview:
            OverviewDashboardView(state: state, updateManager: updateManager)
        case .actions:
            ToolboxSettingsView(state: state)
        case .templates:
            NewFileSettingsView(state: state)
        case .folders:
            FoldersHubView(state: state)
        case .icons:
            FolderIconSettingsView(state: state)
        case .settings:
            GeneralSettingsView(state: state, updateManager: updateManager)
        }
    }

    private func toastBanner(text: String, isError: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(isError ? Color.red : Color.accentColor)
            Text(text)
                .font(.caption)
                .lineLimit(1)
            Button {
                state.lastErrorMessage = nil
                state.lastStatusMessage = "已就绪"
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(
            reduceTransparency
                ? AnyShapeStyle(Color(nsColor: .windowBackgroundColor))
                : AnyShapeStyle(.regularMaterial),
            in: Capsule()
        )
        .overlay(Capsule().strokeBorder(Color.primary.opacity(reduceTransparency ? 0.25 : 0.08), lineWidth: 1))
        .padding(.bottom, 14)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.15), value: text)
    }
}
