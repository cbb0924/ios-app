import SwiftUI

/// 「更新记录」入口卡片：放在各模块「我的」页签，点击进入独立的更新记录页面。
///
/// 只展示入口行（不直接平铺全部记录），保持「我的」页签简洁。
struct ChangelogEntryCard: View {
    @Environment(\.auroraTheme) private var theme
    /// 点击入口的回调（由外部路由压栈到更新记录详情页）
    let onOpen: () -> Void

    private var subtitle: String {
        guard let latest = AppChangelog.entries.first else { return "暂无更新记录" }
        return "共 \(AppChangelog.entries.count) 条 · 最新：\(latest.title)"
    }

    var body: some View {
        Button {
            Haptics.selection()
            onOpen()
        } label: {
            AuroraCard(padding: 16) {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(theme.accent.opacity(0.14))
                            .frame(width: 42, height: 42)
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(theme.accent)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("更新记录")
                            .font(theme.font(.subheadline, weight: .semibold))
                            .foregroundStyle(theme.textPrimary)
                        Text(subtitle)
                            .font(theme.font(.caption))
                            .foregroundStyle(theme.textSecondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(theme.textTertiary)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("更新记录")
        .accessibilityHint("进入更新记录页面查看历次改动说明")
    }
}

/// 「更新记录」详情页内容：按时间倒序列出 App 历次更新，点击标题可展开 / 收起。
struct ChangelogDetail: View {
    @Environment(\.auroraTheme) private var theme

    /// 当前展开的记录 ID 集合（默认展开最新一条）
    @State private var expandedIDs: Set<String> = {
        if let first = AppChangelog.entries.first {
            return [first.id]
        }
        return []
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(AppChangelog.entries.indices, id: \.self) { index in
                let entry = AppChangelog.entries[index]
                if index > 0 {
                    Divider()
                        .overlay(theme.cardBorder)
                        .padding(.vertical, 10)
                }
                entryRow(entry, isLatest: index == 0)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: theme.cornerRadius, style: .continuous)
                .fill(theme.cardFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: theme.cornerRadius, style: .continuous)
                .strokeBorder(theme.cardBorder, lineWidth: 1)
        )
    }

    /// 单条更新记录
    private func entryRow(_ entry: AppChangelogEntry, isLatest: Bool) -> some View {
        let isExpanded = expandedIDs.contains(entry.id)
        return VStack(alignment: .leading, spacing: 8) {
            Button {
                Haptics.selection()
                withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                    if isExpanded {
                        expandedIDs.remove(entry.id)
                    } else {
                        expandedIDs.insert(entry.id)
                    }
                }
            } label: {
                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.title)
                            .font(theme.font(.subheadline, weight: .semibold))
                            .foregroundStyle(theme.textPrimary)
                            .multilineTextAlignment(.leading)
                        Text(entry.dateText)
                            .font(theme.font(.caption2))
                            .foregroundStyle(theme.textTertiary)
                    }
                    Spacer(minLength: 6)
                    if isLatest {
                        TagBadge(text: "最新", tint: theme.accent)
                    }
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(theme.textTertiary)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(entry.items.indices, id: \.self) { itemIndex in
                        let item = entry.items[itemIndex]
                        HStack(alignment: .top, spacing: 7) {
                            Circle()
                                .fill(theme.accent.opacity(0.75))
                                .frame(width: 5, height: 5)
                                .padding(.top, 5)
                            Text(item)
                                .font(theme.font(.caption))
                                .foregroundStyle(theme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(.leading, 2)
                .transition(.opacity)
            }
        }
    }
}
