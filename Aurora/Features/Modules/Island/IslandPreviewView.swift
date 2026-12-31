import SwiftUI

/// 灵动岛模块 · 预览页签：可用组件、场景切换（灵动岛 / 锁屏 / 桌面）、一键生效。
struct IslandPreviewView: View {
    @EnvironmentObject private var env: AppEnvironment
    @EnvironmentObject private var router: ModuleRouter
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: IslandRuntime

    /// 当前场景：0 灵动岛 / 1 锁屏 / 2 桌面
    @State private var sceneIndex = 0
    /// 当前选择的预览组件（nil 时取生效组件或第一个组件）
    @State private var selectingID: UUID?

    private let sceneTitles = ["灵动岛", "锁屏", "桌面"]

    /// 当前预览的组件
    private var previewComponent: IslandComponent? {
        if let selectingID, let found = runtime.components.first(where: { $0.id == selectingID }) {
            return found
        }
        return runtime.activeComponent ?? runtime.sortedComponents.first
    }

    var body: some View {
        ModulePage(
            eyebrow: "ISLAND · 预览",
            title: "效果预览",
            subtitle: "选择组件与场景，实时查看灵动岛、锁屏与桌面效果"
        ) {
            componentPicker
            PillSelector(options: sceneTitles, selection: $sceneIndex)
            previewCanvas
            actionArea
            tipCard
        }
    }

    // MARK: - 组件选择

    private var componentPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("选择组件")
                .font(theme.font(.caption, weight: .semibold))
                .foregroundStyle(theme.textSecondary)
            if runtime.components.isEmpty {
                Text("还没有组件，先去「工坊」新建一个吧。")
                    .font(theme.font(.footnote))
                    .foregroundStyle(theme.textSecondary)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(runtime.sortedComponents) { component in
                            chipButton(component)
                        }
                    }
                    .padding(.vertical, 2)
                    .padding(.horizontal, 1)
                }
            }
        }
    }

    private func chipButton(_ component: IslandComponent) -> some View {
        let selected = previewComponent?.id == component.id
        return Button {
            Haptics.selection()
            withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                selectingID = component.id
            }
        } label: {
            HStack(spacing: 6) {
                IslandIconView(iconID: component.leadingIcon, size: 16, tint: selected ? theme.onAccent : theme.accent)
                Text(component.name)
                    .font(theme.font(.caption, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(selected ? theme.onAccent : theme.textSecondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                selected ? AnyShapeStyle(theme.gradient) : AnyShapeStyle(theme.cardFill),
                in: Capsule()
            )
            .overlay(Capsule().strokeBorder(selected ? Color.clear : theme.cardBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: - 预览画布

    private var previewCanvas: some View {
        AuroraCard(padding: 16) {
            if let component = previewComponent {
                // 只有预览页签可见时才运行 1 秒时间线，切走后静态渲染，避免隐藏页签持续耗电与拖慢滚动
                if router.selectedTab == .islandPreview {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        VStack(spacing: 14) {
                            sceneView(component: component, date: context.date)
                        }
                        .frame(maxWidth: .infinity)
                    }
                } else {
                    VStack(spacing: 14) {
                        sceneView(component: component, date: runtime.minuteNow)
                    }
                    .frame(maxWidth: .infinity)
                }
            } else {
                Text("暂无可预览的组件")
                    .font(theme.font(.subheadline))
                    .foregroundStyle(theme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 30)
            }
        }
    }

    @ViewBuilder
    private func sceneView(component: IslandComponent, date: Date) -> some View {
        switch sceneIndex {
        case 1:
            lockScene(component: component, date: date)
        case 2:
            desktopScene(component: component, date: date)
        default:
            islandScene(component: component, date: date)
        }
    }

    /// 场景一：灵动岛胶囊与展开态
    private func islandScene(component: IslandComponent, date: Date) -> some View {
        VStack(spacing: 12) {
            IslandMockPill(spec: component, date: date)
            IslandMockExpanded(spec: component, date: date)
            Text("上方为紧凑胶囊，下方为展开态；在真机上长按灵动岛即可展开")
                .font(theme.font(.caption2))
                .foregroundStyle(theme.textTertiary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(
                colors: [Color(hex: 0xFFF6E4), Color(hex: 0xEAF6FF)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
    }

    /// 场景二：锁屏实时活动卡片
    private func lockScene(component: IslandComponent, date: Date) -> some View {
        VStack(spacing: 6) {
            Text(timeText(date))
                .font(.system(size: 46, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .monospacedDigit()
            Text(dateText(date))
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.72))
            IslandCardView(spec: component, date: date)
                .frame(height: 124)
                .padding(.top, 12)
            Text("锁屏上会显示同一套组件卡片")
                .font(theme.font(.caption2))
                .foregroundStyle(.white.opacity(0.6))
                .padding(.top, 4)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 20)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(
                colors: [Color(hex: 0x2A2F4A), Color(hex: 0x5B4B7A)],
                startPoint: .top,
                endPoint: .bottom
            ),
            in: RoundedRectangle(cornerRadius: 28, style: .continuous)
        )
    }

    /// 场景三：桌面小组件卡片
    private func desktopScene(component: IslandComponent, date: Date) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                ForEach(0..<4) { _ in
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.white.opacity(0.55))
                        .frame(width: 42, height: 42)
                }
            }
            HStack(alignment: .top, spacing: 12) {
                IslandCardView(spec: component, date: date, compact: true)
                    .frame(width: 148, height: 148)
                VStack(spacing: 10) {
                    ForEach(0..<3) { _ in
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.white.opacity(0.5))
                            .frame(width: 42, height: 42)
                    }
                }
            }
            Text("桌面长按 → 添加小组件 → 小笼包 → 灵动岛卡片")
                .font(theme.font(.caption2))
                .foregroundStyle(theme.textTertiary)
                .multilineTextAlignment(.center)
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(
                colors: [Color(hex: 0xD8ECFF), Color(hex: 0xFCE8F1)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 28, style: .continuous)
        )
    }

    // MARK: - 生效操作

    @ViewBuilder
    private var actionArea: some View {
        if let component = previewComponent {
            if runtime.activeComponentID == component.id {
                Button {
                    Haptics.impact(.medium)
                    runtime.deactivate()
                    env.toast.show("已结束灵动岛生效", symbol: "capsule.portrait")
                } label: {
                    Label("结束灵动岛生效", systemImage: "stop.circle.fill")
                }
                .buttonStyle(AuroraSecondaryButtonStyle(theme: theme))
            } else {
                Button {
                    Haptics.impact(.medium)
                    runtime.activate(component)
                    if !runtime.liveActivityEnabled {
                        env.toast.show("已选中「\(component.name)」，但实时活动开关已关闭", symbol: "exclamationmark.circle.fill")
                    } else if runtime.isLiveActive {
                        env.toast.show("「\(component.name)」已生效到灵动岛与锁屏", symbol: "capsule.portrait.fill")
                    } else {
                        env.toast.show("已选中「\(component.name)」，请在系统设置中允许「实时活动」", symbol: "exclamationmark.circle.fill")
                    }
                } label: {
                    Label("在灵动岛上生效", systemImage: "capsule.portrait.fill")
                }
                .buttonStyle(AuroraPrimaryButtonStyle(theme: theme))
            }
        }
    }

    // MARK: - 小贴士

    private var tipCard: some View {
        AuroraCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "使用小贴士")
                tipRow(
                    symbol: "photo.on.rectangle.angled",
                    text: "自定义图标：把图片命名为 island_cat 等图标槽位名（见编辑器图标列表）后放入 Shared/IslandAssets.xcassets，App 与小组件会自动使用图片；没有图片时回退到系统符号。"
                )
                tipRow(
                    symbol: "square.grid.2x2",
                    text: "桌面卡片：长按桌面 → 添加小组件 → 搜索「小笼包」→ 选择「灵动岛卡片」，可分别配置内容类型、图标、文案、日期格式与配色。"
                )
                tipRow(
                    symbol: "capsule.portrait",
                    text: "灵动岛生效：选中组件后点击上方按钮，灵动岛与锁屏立即显示；切换模块会自动结束实时活动，不残留后台耗电。"
                )
            }
        }
    }

    private func tipRow(symbol: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(theme.accent)
                .frame(width: 30, height: 30)
                .background(theme.accent.opacity(0.12), in: Circle())
            Text(text)
                .font(theme.font(.caption))
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - 时间格式

    private func timeText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    private func dateText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "M月d日 EEEE"
        return formatter.string(from: date)
    }
}
