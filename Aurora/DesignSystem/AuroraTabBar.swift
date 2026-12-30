import SwiftUI

/// 自研底部页签栏，根据主题在"悬浮胶囊"与"通栏停靠"两种形态之间切换。
struct AuroraTabBar: View {
    @EnvironmentObject private var router: ModuleRouter
    @Environment(\.auroraTheme) private var theme

    var body: some View {
        ZStack {
            if theme.tabBarStyle == .floating {
                floatingBar
            } else {
                dockedBar
            }
        }
    }

    // MARK: - 悬浮胶囊样式

    private var floatingBar: some View {
        HStack(spacing: 2) {
            ForEach(router.moduleID.tabs) { tab in
                floatingItem(tab: tab, isSelected: router.selectedTab == tab)
            }
        }
        .padding(6)
        .background(theme.tabBarFill.opacity(theme.isDark ? 0.94 : 0.98), in: Capsule())
        .overlay(Capsule().strokeBorder(theme.cardBorder, lineWidth: 1))
        .shadow(color: theme.shadowColor, radius: theme.shadowRadius, x: 0, y: 8)
    }

    private func floatingItem(tab: ModuleTab, isSelected: Bool) -> some View {
        Button {
            select(tab)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: tab.symbol)
                    .font(.system(size: 16, weight: .semibold))
                if isSelected {
                    Text(tab.title)
                        .font(theme.font(.footnote, weight: .semibold))
                        .lineLimit(1)
                }
            }
            .foregroundStyle(isSelected ? theme.onAccent : theme.textSecondary)
            .padding(.horizontal, isSelected ? 16 : 15)
            .frame(height: 44)
            .background {
                if isSelected {
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [theme.accent, theme.accentSecondary],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
    }

    // MARK: - 通栏停靠样式

    private var dockedBar: some View {
        HStack(spacing: 0) {
            ForEach(router.moduleID.tabs) { tab in
                dockedItem(tab: tab, isSelected: router.selectedTab == tab)
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 10)
        .padding(.bottom, 2)
        .background {
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                theme.tabBarFill.opacity(0.9)
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .overlay(alignment: .top) {
            Rectangle()
                .fill(theme.cardBorder)
                .frame(height: 1)
        }
    }

    private func dockedItem(tab: ModuleTab, isSelected: Bool) -> some View {
        Button {
            select(tab)
        } label: {
            VStack(spacing: 4) {
                Image(systemName: tab.symbol)
                    .font(.system(size: 18, weight: isSelected ? .bold : .medium))
                Text(tab.title)
                    .font(theme.font(.caption2, weight: isSelected ? .semibold : .medium))
            }
            .foregroundStyle(isSelected ? theme.accent : theme.textTertiary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .overlay(alignment: .top) {
                Capsule()
                    .fill(theme.accent)
                    .frame(width: isSelected ? 22 : 0, height: 3)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
    }

    // MARK: - 选择

    private func select(_ tab: ModuleTab) {
        guard router.selectedTab != tab else { return }
        Haptics.selection()
        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
            router.selectedTab = tab
        }
    }
}
