import SwiftUI

/// 灵动岛模块 · 我的页签
struct IslandMeView: View {
    @EnvironmentObject private var env: AppEnvironment
    @EnvironmentObject private var router: ModuleRouter
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: IslandRuntime

    var body: some View {
        ModulePage(
            eyebrow: "ISLAND · 我的",
            title: "我的",
            subtitle: "管理灵动岛组件、模块与运行偏好"
        ) {
            ProfileHeaderCard(
                name: "我的灵动岛",
                role: "共 \(runtime.components.count) 个组件 · 置顶 \(runtime.pinnedCount) 个",
                badge: runtime.isLiveActive ? "生效中" : "未生效",
                stats: [
                    ProfileStat(title: "自定义组件", value: "\(runtime.components.count) 个"),
                    ProfileStat(title: "生效组件", value: runtime.activeComponent?.name ?? "无"),
                    ProfileStat(title: "实时活动", value: runtime.isLiveActive ? "运行中" : "未运行")
                ]
            )
            ModuleSwitcherSection()
            LaunchPreferenceSection()
            SidebarSettingSection()
            iconLibraryCard
            preferenceCard
            DataBackupCard(
                module: .island,
                summary: "\(runtime.components.count) 个自定义组件 · 生效：\(runtime.activeComponent?.name ?? "无")",
                exportData: { try runtime.makeBackupData() },
                importData: { try runtime.restoreBackup($0) }
            )
            ChangelogEntryCard { router.push(.changelog()) }
            aboutCard
        }
    }

    // MARK: - 图标栏位入口

    /// 图标栏位入口：点击进入独立的图标管理页
    private var iconLibraryCard: some View {
        Button {
            Haptics.selection()
            router.push(.islandIconLibrary())
        } label: {
            AuroraCard(padding: 16) {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(theme.accent.opacity(0.14))
                            .frame(width: 42, height: 42)
                        Image(systemName: "photo.stack.fill")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(theme.accent)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("图标栏位")
                            .font(theme.font(.subheadline, weight: .semibold))
                            .foregroundStyle(theme.textPrimary)
                        Text("12 个默认图标 · \(runtime.customIconCount) 个我的图标")
                            .font(theme.font(.caption))
                            .foregroundStyle(theme.textSecondary)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(theme.textTertiary)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("图标栏位")
        .accessibilityHint("进入图标管理页面，可新增、更换、重命名或删除自定义图标")
    }

    // MARK: - 运行偏好

    private var preferenceCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "灵动岛偏好")
            AuroraCard(padding: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    SidebarToggleRow(
                        symbol: "capsule.portrait.fill",
                        title: "灵动岛实时活动",
                        subtitle: "把生效中的组件同步显示到灵动岛与锁屏",
                        isOn: $runtime.liveActivityEnabled
                    )
                    if !runtime.islandLive.isSupported {
                        Text("系统当前未允许实时活动，请在「设置 → 小笼包 → 实时活动」中开启后再生效。")
                            .font(theme.font(.caption))
                            .foregroundStyle(theme.warning)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    // MARK: - 关于

    private var aboutCard: some View {
        Button {
            router.push(.about(.island))
        } label: {
            AuroraCard(padding: 16) {
                HStack(spacing: 12) {
                    Image(systemName: "info.circle.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(theme.accent)
                    Text("关于 \(ModuleID.island.displayName)")
                        .font(theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(theme.textTertiary)
                }
            }
        }
        .buttonStyle(.plain)
    }
}
