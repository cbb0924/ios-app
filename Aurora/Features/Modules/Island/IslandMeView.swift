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
            iconSizeCard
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

    // MARK: - 图标大小

    /// 灵动岛图标大小：用滑条直接调节图标在胶囊与展开态里的显示尺寸，带实时预览
    private var iconSizeCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "灵动岛图标大小", subtitle: "调节图标在灵动岛胶囊与展开态里的显示尺寸")
            AuroraCard(padding: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(theme.accent)
                        Text("图标尺寸")
                            .font(theme.font(.subheadline, weight: .medium))
                            .foregroundStyle(theme.textPrimary)
                        Spacer(minLength: 0)
                        Text("\(Int(runtime.iconSize.rounded())) pt")
                            .font(theme.font(.caption, weight: .semibold))
                            .foregroundStyle(theme.accent)
                            .monospacedDigit()
                    }
                    Slider(
                        value: $runtime.iconSize,
                        in: Double(IslandIconMetrics.minSize)...Double(IslandIconMetrics.maxSize),
                        step: 1
                    )
                    .tint(theme.accent)
                    .accessibilityLabel("灵动岛图标尺寸")
                    if let preview = runtime.activeComponent ?? runtime.components.first {
                        IslandMockPill(
                            spec: preview,
                            date: runtime.minuteNow,
                            iconSize: CGFloat(runtime.iconSize)
                        )
                        .frame(maxWidth: .infinity)
                    }
                    Text("范围 \(Int(IslandIconMetrics.minSize))–\(Int(IslandIconMetrics.maxSize)) pt，调节后立即同步到灵动岛；尺寸过大时会被灵动岛高度裁切，建议 18–24 pt。")
                        .font(theme.font(.caption2))
                        .foregroundStyle(theme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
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
