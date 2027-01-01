import SwiftUI

/// 外链模块 · 我的页签
struct LinkMeView: View {
    @EnvironmentObject private var env: AppEnvironment
    @EnvironmentObject private var router: ModuleRouter
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: LinkRuntime

    var body: some View {
        ModulePage(
            eyebrow: "LINKS · 我的",
            title: "我的",
            subtitle: "管理模块、侧边栏与外链显示偏好"
        ) {
            ProfileHeaderCard(
                name: "我的外链",
                role: "共 \(runtime.links.count) 个站点 · 置顶 \(runtime.pinnedCount) 个",
                badge: "\(runtime.links.count) 个站点",
                stats: [
                    ProfileStat(title: "站点总数", value: "\(runtime.links.count) 个"),
                    ProfileStat(title: "置顶站点", value: "\(runtime.pinnedCount) 个"),
                    ProfileStat(title: "最近打开", value: recentSummary)
                ]
            )
            ModuleSwitcherSection()
            LaunchPreferenceSection()
            SidebarSettingSection()
            preferencesCard
            recentCard
            DataBackupCard(
                module: .link,
                summary: backupSummary,
                exportData: { try runtime.makeBackupData() },
                importData: { try runtime.restoreBackup($0) }
            )
            ChangelogEntryCard { router.push(.changelog()) }
            aboutCard
        }
    }

    // MARK: - 文案

    /// 最近一次打开的站点名称
    private var recentSummary: String {
        guard let latest = runtime.recentlyOpened(limit: 1).first else { return "暂无" }
        return latest.title
    }

    private var backupSummary: String {
        "\(runtime.links.count) 个站点 · 置顶 \(runtime.pinnedCount) 个 · 全部在 App 内打开"
    }

    // MARK: - 显示偏好

    private var preferencesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(
                title: "浏览偏好",
                subtitle: "所有外链都在 App 内置浏览器中打开，这里决定卡片上显示哪些信息"
            )
            AuroraCard(padding: 16) {
                SidebarToggleRow(
                    symbol: "textformat.alt",
                    title: "卡片显示域名",
                    subtitle: "在首页卡片标题下方显示站点域名（如 zhihu.com）",
                    isOn: $runtime.showAddressOnCard
                )
            }
        }
    }

    // MARK: - 最近打开

    @ViewBuilder
    private var recentCard: some View {
        let recent = runtime.recentlyOpened(limit: 3)
        if !recent.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "最近打开", subtitle: "按打开时间倒序展示最近使用的站点")
                AuroraCard(padding: 14) {
                    VStack(spacing: 12) {
                        ForEach(Array(recent.enumerated()), id: \.element.id) { index, link in
                            if index > 0 {
                                Divider().overlay(theme.cardBorder)
                            }
                            Button {
                                open(link)
                            } label: {
                                HStack(spacing: 10) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .fill(
                                                LinearGradient(
                                                    colors: [Color(hex: link.tintHex), Color(hex: link.secondaryHex)],
                                                    startPoint: .topLeading,
                                                    endPoint: .bottomTrailing
                                                )
                                            )
                                            .frame(width: 32, height: 32)
                                        Image(systemName: link.symbol)
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(.white)
                                    }
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(link.title)
                                            .font(theme.font(.subheadline, weight: .medium))
                                            .foregroundStyle(theme.textPrimary)
                                            .lineLimit(1)
                                        Text(runtime.openedText(link.lastOpenedAt))
                                            .font(theme.font(.caption2))
                                            .foregroundStyle(theme.textSecondary)
                                    }
                                    Spacer(minLength: 6)
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(theme.textTertiary)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    // MARK: - 关于

    private var aboutCard: some View {
        Button {
            router.push(.about(.link))
        } label: {
            AuroraCard(padding: 16) {
                HStack(spacing: 12) {
                    Image(systemName: "info.circle.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(theme.accent)
                    Text("关于 \(ModuleID.link.displayName)")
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

    // MARK: - 打开站点

    private func open(_ link: ExternalLink) {
        guard link.url != nil else {
            env.toast.show("网址无效：\(link.address)", symbol: "exclamationmark.triangle.fill")
            return
        }
        Haptics.selection()
        runtime.recordOpen(link)
        router.push(.linkWeb(link))
    }
}
