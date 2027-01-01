import SwiftUI

/// 按天分组的日程列表项（日程页使用）
struct CalendarDayGroup: Identifiable {
    let day: Date
    let items: [CalendarOccurrence]

    var id: Date { day }
}

/// 单条日程行：展示时间、标题、分类、提醒状态与备注，支持点击进入详情、长按编辑 / 删除。
struct CalendarEventRow: View {
    @Environment(\.auroraTheme) private var theme
    let occurrence: CalendarOccurrence
    let onTap: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .center, spacing: 10) {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(occurrence.event.category.color)
                    .frame(width: 4, height: 40)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(occurrence.event.title)
                            .font(theme.font(.subheadline, weight: .semibold))
                            .foregroundStyle(theme.textPrimary)
                            .lineLimit(1)
                        if occurrence.event.isRepeating {
                            Image(systemName: "repeat")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(theme.textTertiary)
                        }
                        Spacer(minLength: 4)
                        if occurrence.event.reminder != .none {
                            Image(systemName: "bell.fill")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(theme.accent)
                        }
                    }
                    Text(subtitleText)
                        .font(theme.font(.caption))
                        .foregroundStyle(theme.textSecondary)
                        .lineLimit(1)
                    if !occurrence.event.notes.isEmpty {
                        Text(occurrence.event.notes)
                            .font(theme.font(.caption2))
                            .foregroundStyle(theme.textTertiary)
                            .lineLimit(1)
                    }
                }

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(theme.textTertiary)
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                theme.track.opacity(0.35),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                onEdit()
            } label: {
                Label("编辑", systemImage: "square.and.pencil")
            }
            Button(role: .destructive) {
                onDelete()
            } label: {
                Label("删除", systemImage: "trash")
            }
        }
    }

    /// 时间 + 分类 + 提醒状态的副标题
    private var subtitleText: String {
        var parts: [String] = []
        if occurrence.event.isAllDay {
            let calendar = Calendar.current
            let span = calendar.dateComponents(
                [.day],
                from: calendar.startOfDay(for: occurrence.start),
                to: calendar.startOfDay(for: occurrence.end)
            ).day ?? 0
            parts.append(span > 0 ? "全天 · 连续 \(span + 1) 天" : "全天")
        } else {
            parts.append("\(CalendarDate.timeText(occurrence.start)) – \(CalendarDate.timeText(occurrence.end))")
        }
        parts.append(occurrence.event.category.title)
        if occurrence.event.reminder != .none {
            parts.append(occurrence.event.reminder.title + "提醒")
        }
        return parts.joined(separator: " · ")
    }
}
