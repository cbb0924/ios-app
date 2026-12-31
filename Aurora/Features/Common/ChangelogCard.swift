import SwiftUI

/// 「更新记录」卡片：在任意模块的「我的」页签展示 App 历次更新内容。
///
/// 默认展开最新一条，点击标题可展开 / 收起对应记录。
struct ChangelogCard: View {
    @Environment(\.auroraTheme) private var theme

    /// 当前展开的记录 ID 集合（默认展开最新一条）
    @State private var expandedIDs: Set<String> = {
        if let first = AppChangelog.entries.first {
            return [first.id]
        }
        return []
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "更新记录", subtitle: "每次改动的详细说明，点击可展开或收起")
            AuroraCard(padding: 16) {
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
            }
        }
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
