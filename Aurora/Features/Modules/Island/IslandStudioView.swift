import SwiftUI

/// 灵动岛模块 · 工坊页签：展示、新建与管理全部自定义组件。
struct IslandStudioView: View {
    @EnvironmentObject private var env: AppEnvironment
    @EnvironmentObject private var router: ModuleRouter
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: IslandRuntime

    /// 新建组件回调（由模块根视图弹出编辑器）
    let onCreate: () -> Void
    /// 编辑组件回调
    let onEdit: (IslandComponent) -> Void

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        ModulePage(
            eyebrow: "ISLAND · 工坊",
            title: "组件工坊",
            subtitle: "\(runtime.components.count) 个组件 · 置顶 \(runtime.pinnedCount) 个 · 长按可编辑 / 复制 / 生效"
        ) {
            activeCard
            createButton
            if runtime.components.isEmpty {
                emptyCard
            } else {
                SectionHeader(title: "我的组件", subtitle: "点击编辑，长按弹出更多操作")
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(runtime.sortedComponents) { component in
                        componentCell(component)
                    }
                }
            }
        }
    }

    // MARK: - 当前生效

    private var activeCard: some View {
        AuroraCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("当前生效")
                            .font(theme.font(.subheadline, weight: .semibold))
                            .foregroundStyle(theme.textPrimary)
                        Text(activeSubtitle)
                            .font(theme.font(.caption))
                            .foregroundStyle(theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 6)
                    statusBadge
                }

                if let active = runtime.activeComponent {
                    activePreview(active)
                    HStack(spacing: 10) {
                        Button {
                            Haptics.selection()
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                                env.router.selectedTab = .islandPreview
                            }
                        } label: {
                            Label("去预览", systemImage: "eye.fill")
                        }
                        .buttonStyle(AuroraSecondaryButtonStyle(theme: theme, fullWidth: true))

                        Button {
                            Haptics.impact(.light)
                            runtime.deactivate()
                            env.toast.show("已结束灵动岛生效", symbol: "capsule.portrait")
                        } label: {
                            Label("结束生效", systemImage: "stop.circle.fill")
                        }
                        .buttonStyle(AuroraSecondaryButtonStyle(theme: theme, fullWidth: true))
                    }
                } else {
                    Text("还没有生效的组件。挑一个组件设为生效，或到「预览」页点击「在灵动岛上生效」，即可显示在灵动岛与锁屏。")
                        .font(theme.font(.footnote))
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    /// 当前生效组件的灵动岛预览：只有工坊页签可见时才运行 1 秒时间线，
    /// 切到其它页签后改用静态时间，避免隐藏视图持续刷新拖慢滚动
    @ViewBuilder
    private func activePreview(_ active: IslandComponent) -> some View {
        if router.selectedTab == .islandStudio {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                VStack(spacing: 10) {
                    IslandMockPill(spec: active, date: context.date)
                    IslandMockExpanded(spec: active, date: context.date)
                }
            }
        } else {
            VStack(spacing: 10) {
                IslandMockPill(spec: active, date: runtime.minuteNow)
                IslandMockExpanded(spec: active, date: runtime.minuteNow)
            }
        }
    }

    private var activeSubtitle: String {
        guard let active = runtime.activeComponent else {
            return "选中组件后可在灵动岛与锁屏显示"
        }
        let live = runtime.liveActivityEnabled ? "同步到灵动岛与锁屏" : "实时活动开关已关闭"
        return "\(active.name) · \(live)"
    }

    @ViewBuilder
    private var statusBadge: some View {
        if runtime.isLiveActive {
            TagBadge(text: "灵动岛运行中", tint: theme.success)
        } else if runtime.activeComponent != nil {
            TagBadge(text: "已选中", tint: theme.accent)
        } else {
            TagBadge(text: "未生效", tint: theme.textTertiary)
        }
    }

    // MARK: - 新建

    private var createButton: some View {
        Button {
            Haptics.impact(.light)
            onCreate()
        } label: {
            Label("新建组件", systemImage: "plus.circle.fill")
        }
        .buttonStyle(AuroraPrimaryButtonStyle(theme: theme))
    }

    // MARK: - 空状态

    private var emptyCard: some View {
        AuroraCard(padding: 20) {
            VStack(spacing: 10) {
                Image(systemName: "square.grid.2x2")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(theme.accent.opacity(0.8))
                Text("工坊里还没有组件")
                    .font(theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(theme.textPrimary)
                Text("点击上方「新建组件」，自定义图标、日期格式、农历日历、倒计时、时钟或文字签名，保存后即可在预览页生效到灵动岛。")
                    .font(theme.font(.footnote))
                    .foregroundStyle(theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - 组件格子

    private func componentCell(_ component: IslandComponent) -> some View {
        let isActive = component.id == runtime.activeComponentID
        return Button {
            onEdit(component)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                IslandCardView(spec: component, date: runtime.minuteNow, compact: true)
                    .frame(height: 116)
                    .overlay(alignment: .topTrailing) {
                        if isActive {
                            TagBadge(text: "生效中", tint: theme.accent, filled: true)
                                .padding(8)
                        }
                    }
                HStack(spacing: 5) {
                    if component.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(theme.accent)
                    }
                    Text(component.name)
                        .font(theme.font(.footnote, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Text(component.kind.title)
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(theme.textTertiary)
                        .lineLimit(1)
                }
            }
            .padding(8)
            .background(theme.cardFill, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(isActive ? theme.accent.opacity(0.5) : theme.cardBorder, lineWidth: isActive ? 1.5 : 1)
            )
            .shadow(color: theme.shadowColor, radius: 8, x: 0, y: 4)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                Haptics.selection()
                if isActive {
                    runtime.deactivate()
                } else {
                    runtime.activate(component)
                }
            } label: {
                Label(isActive ? "取消生效" : "设为生效", systemImage: "capsule.portrait.fill")
            }
            Button {
                runtime.togglePin(component)
            } label: {
                Label(component.isPinned ? "取消置顶" : "置顶", systemImage: component.isPinned ? "pin.slash" : "pin")
            }
            Button {
                runtime.duplicate(component)
            } label: {
                Label("复制组件", systemImage: "doc.on.doc")
            }
            Button {
                onEdit(component)
            } label: {
                Label("编辑", systemImage: "pencil")
            }
            Button(role: .destructive) {
                runtime.delete(component)
            } label: {
                Label("删除", systemImage: "trash")
            }
        }
    }
}
