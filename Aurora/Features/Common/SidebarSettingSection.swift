import SwiftUI

/// 各模块"我的"页签共用的侧边栏开关区：直接控制侧边栏总开关，并可进入详细设置。
struct SidebarSettingSection: View {
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.auroraTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(
                title: "侧边栏",
                subtitle: "拖到哪一侧就吸附哪一侧，向内滑动展开；透明度可自定义"
            )
            AuroraCard(padding: 16) {
                VStack(spacing: 14) {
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
                            Text("显示侧边栏")
                                .font(theme.font(.subheadline, weight: .semibold))
                                .foregroundStyle(theme.textPrimary)
                            Text(env.settings.sidebarEnabled ? "所有页面均可唤出当前模块专属侧边栏" : "已关闭，开启后所有页面恢复显示")
                                .font(theme.font(.caption))
                                .foregroundStyle(theme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 8)
                        AuroraToggle(isOn: env.binding(\.sidebarEnabled))
                    }
                    Divider().overlay(theme.cardBorder)
                    // 快捷透明度调节：手柄挡视野时可以直接在这里调淡
                    SidebarSliderRow(
                        symbol: "circle.lefthalf.filled",
                        title: "手柄透明度",
                        value: env.binding(\.handleOpacity),
                        range: SettingsStore.minHandleOpacity...1,
                        step: 0.05,
                        valueText: "\(Int((env.settings.handleOpacity * 100).rounded()))%"
                    )
                    Divider().overlay(theme.cardBorder)
                    Button {
                        Haptics.selection()
                        env.sidebarSettingsPresented = true
                    } label: {
                        HStack {
                            Label("侧边栏设置", systemImage: "gearshape.fill")
                                .font(theme.font(.subheadline, weight: .medium))
                                .foregroundStyle(theme.textPrimary)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .bold))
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
