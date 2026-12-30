import SwiftUI

/// 专注任务行（概览页与任务页共用）
struct FocusTaskRow: View {
    @Environment(\.auroraTheme) private var theme
    let task: FocusTask
    let onToggle: () -> Void
    var onDelete: (() -> Void)? = nil
    var onOpen: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onToggle) {
                Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(task.isDone ? theme.accent : theme.textTertiary)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 4) {
                Text(task.title)
                    .font(theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(task.isDone ? theme.textTertiary : theme.textPrimary)
                    .strikethrough(task.isDone, color: theme.textTertiary)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    TagBadge(text: task.tag, tint: theme.accent)
                    Text("预计 \(task.estimateMinutes) 分钟")
                        .font(theme.font(.caption2))
                        .foregroundStyle(theme.textTertiary)
                }
            }

            Spacer(minLength: 6)

            if let onOpen {
                Button(action: onOpen) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(theme.textTertiary)
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("查看任务详情")
            }

            if let onDelete {
                Menu {
                    Button(role: .destructive, action: onDelete) {
                        Label("删除任务", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(theme.textTertiary)
                        .frame(width: 28, height: 28)
                }
            }
        }
        .padding(.vertical, 4)
    }
}
