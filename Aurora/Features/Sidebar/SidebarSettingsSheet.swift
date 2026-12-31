import SwiftUI

/// "侧边栏设置"弹层：管理侧边栏开关、手柄大小 / 透明度 / 停靠边缘与触感反馈。
/// 可从侧边栏底部按钮或"我的"页签进入。
struct SidebarSettingsSheet: View {
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.dismiss) private var dismiss
    @Environment(\.auroraTheme) private var theme

    var body: some View {
        NavigationStack {
            ZStack {
                ModuleBackground(theme: theme)
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        intro
                        enableCard
                        appearanceCard
                        positionCard
                        resetCard
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 40)
                }
            }
            .navigationTitle("侧边栏设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .tint(theme.accent)
        }
        .presentationDragIndicator(.visible)
    }

    // MARK: - 说明

    private var intro: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "hand.draw.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(theme.accent)
                .frame(width: 40, height: 40)
                .background(theme.accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            Text("悬浮手柄可以拖到任意位置，松手后会吸附在较近的一侧并记住该侧；朝屏幕内侧滑动手柄即可展开当前模块专属的侧边栏。觉得挡视野可以在下方把透明度调低。")
                .font(theme.font(.footnote))
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.cardFill.opacity(0.75), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(theme.cardBorder, lineWidth: 1))
    }

    // MARK: - 开关

    private var enableCard: some View {
        AuroraCard(padding: 16) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(theme.accent.opacity(0.14))
                        .frame(width: 40, height: 40)
                    Image(systemName: "sidebar.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(theme.accent)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("启用侧边栏")
                        .font(theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                    Text("关闭后手柄与面板都会隐藏")
                        .font(theme.font(.caption))
                        .foregroundStyle(theme.textSecondary)
                }
                Spacer(minLength: 8)
                AuroraToggle(isOn: env.binding(\.sidebarEnabled))
            }
        }
    }

    // MARK: - 外观

    private var appearanceCard: some View {
        AuroraCard(padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeader(title: "手柄外观")
                sliderRow(
                    symbol: "arrow.up.left.and.arrow.down.right",
                    title: "手柄大小",
                    value: env.binding(\.handleSize),
                    range: 44...64,
                    step: 2,
                    valueText: "\(Int(env.settings.handleSize)) pt"
                )
                sliderRow(
                    symbol: "circle.lefthalf.filled",
                    title: "手柄透明度",
                    value: env.binding(\.handleOpacity),
                    range: SettingsStore.minHandleOpacity...1,
                    step: 0.05,
                    valueText: "\(Int((env.settings.handleOpacity * 100).rounded()))%"
                )
                SidebarToggleRow(
                    symbol: "iphone.radiowaves.left.and.right",
                    title: "触感反馈",
                    subtitle: "操作手柄与开关时提供轻微震动",
                    isOn: env.binding(\.hapticsEnabled)
                )
            }
        }
    }

    // MARK: - 停靠位置

    private var positionCard: some View {
        AuroraCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "停靠边缘", subtitle: "接下来展开的面板会从这一侧滑出，也可以直接把手柄拖到另一侧")
                HStack(spacing: 10) {
                    sideOption(title: "左侧", symbol: "rectangle.leadinghalf.inset.filled", side: .left)
                    sideOption(title: "右侧", symbol: "rectangle.trailinghalf.inset.filled", side: .right)
                }
            }
        }
    }

    private func sideOption(title: String, symbol: String, side: SidebarSide) -> some View {
        let isSelected = env.settings.handleSide == side
        return Button {
            Haptics.selection()
            withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
                env.settings.handleSide = side
            }
        } label: {
            VStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.system(size: 20, weight: .semibold))
                Text(title)
                    .font(theme.font(.footnote, weight: .semibold))
            }
            .foregroundStyle(isSelected ? theme.accent : theme.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                (isSelected ? theme.accent.opacity(0.12) : theme.track.opacity(0.4)),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(isSelected ? theme.accent.opacity(0.5) : theme.cardBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - 重置

    private var resetCard: some View {
        Button {
            Haptics.impact(.light)
            withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
                env.settings.resetSidebarAppearance()
            }
            env.toast.show("已重置手柄位置与外观", symbol: "arrow.counterclockwise.circle.fill")
        } label: {
            Label("重置手柄位置与外观", systemImage: "arrow.counterclockwise")
        }
        .buttonStyle(AuroraSecondaryButtonStyle(theme: theme))
    }

    // MARK: - 组件

    private func sliderRow(
        symbol: String,
        title: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double,
        valueText: String
    ) -> some View {
        SidebarSliderRow(
            symbol: symbol,
            title: title,
            value: value,
            range: range,
            step: step,
            valueText: valueText
        )
    }
}
