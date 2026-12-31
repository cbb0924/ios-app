import SwiftUI

/// 专注任务行（概览页与任务页共用）
struct FocusTaskRow: View {
    @Environment(\.auroraTheme) private var theme
    let task: FocusTask
    let onToggle: () -> Void
    var onDelete: (() -> Void)? = nil
    var onEdit: (() -> Void)? = nil
    var onTogglePin: (() -> Void)? = nil
    var onOpen: (() -> Void)? = nil
    /// 开始为这个任务计时
    var onStart: (() -> Void)? = nil

    private var hasMenuActions: Bool {
        onEdit != nil || onTogglePin != nil || onDelete != nil || onStart != nil
    }

    var body: some View {
        if hasMenuActions {
            rowContent
                .contentShape(Rectangle())
                .contextMenu {
                    menuContent
                }
        } else {
            rowContent
        }
    }

    @ViewBuilder
    private var menuContent: some View {
        if let onStart, !task.isDone {
            Button(action: onStart) {
                Label("开始计时", systemImage: "play.circle")
            }
        }
        if let onEdit {
            Button(action: onEdit) {
                Label("编辑", systemImage: "square.and.pencil")
            }
        }
        if let onTogglePin {
            Button(action: onTogglePin) {
                Label(task.isPinned ? "取消置顶" : "置顶", systemImage: task.isPinned ? "pin.slash" : "pin")
            }
        }
        if let onDelete {
            Button(role: .destructive, action: onDelete) {
                Label("删除", systemImage: "trash")
            }
        }
    }

    private var rowContent: some View {
        HStack(spacing: 12) {
            Button(action: onToggle) {
                Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(task.isDone ? theme.accent : theme.textTertiary)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    if task.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(theme.accent)
                    }
                    Text(task.title)
                        .font(theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(task.isDone ? theme.textTertiary : theme.textPrimary)
                        .strikethrough(task.isDone, color: theme.textTertiary)
                        .lineLimit(1)
                }
                HStack(spacing: 6) {
                    TagBadge(text: task.tag, tint: theme.accent)
                    Text("预计 \(task.estimateText)")
                        .font(theme.font(.caption2))
                        .foregroundStyle(theme.textTertiary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 6)

            if let onStart, !task.isDone {
                Button(action: onStart) {
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(theme.accent)
                        .frame(width: 30, height: 30)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("为「\(task.title)」开始计时")
            }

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

            if hasMenuActions {
                if onEdit != nil || onTogglePin != nil || onDelete != nil {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(theme.textTertiary)
                        .frame(width: 28, height: 28)
                        .contextMenu {
                            menuContent
                        }
                }
            }
        }
        .padding(.vertical, 4)
    }
}
