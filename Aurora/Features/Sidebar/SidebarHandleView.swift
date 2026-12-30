import SwiftUI

/// 可拖动的侧边栏手柄。
/// 每个模块的图标与配色都不一样，手柄内侧带一个小箭头提示滑出方向。
struct SidebarHandleView: View {
    @Environment(\.auroraTheme) private var theme
    let moduleID: ModuleID
    let side: SidebarSide
    let isDragging: Bool
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [theme.accent, theme.accentSecondary],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Circle()
                .strokeBorder(Color.white.opacity(theme.isDark ? 0.3 : 0.65), lineWidth: 1)
            Image(systemName: moduleID.symbol)
                .font(.system(size: size * 0.38, weight: .bold))
                .foregroundStyle(Color(hex: moduleID.onAccentHex))
        }
        .frame(width: size, height: size)
        .overlay(alignment: side == .left ? .trailing : .leading) {
            Image(systemName: side == .left ? "chevron.right" : "chevron.left")
                .font(.system(size: size * 0.17, weight: .heavy))
                .foregroundStyle(theme.accent)
                .frame(width: size * 0.34, height: size * 0.34)
                .background(Color.white, in: Circle())
                .shadow(color: Color.black.opacity(0.2), radius: 4, x: 0, y: 2)
                .offset(x: side == .left ? size * 0.1 : -size * 0.1)
        }
        .shadow(color: theme.accent.opacity(0.45), radius: isDragging ? 18 : 12, x: 0, y: 6)
        .contentShape(Circle())
        .accessibilityLabel("侧边栏手柄")
        .accessibilityHint("拖动可移动位置，松手自动吸附到最近边缘；向内滑动可展开侧边栏")
    }
}
