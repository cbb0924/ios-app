import SwiftUI

/// 主按钮样式：主题渐变胶囊 + 按压回弹
struct AuroraPrimaryButtonStyle: ButtonStyle {
    let theme: ModuleTheme
    var fullWidth: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(theme.font(.headline, weight: .semibold))
            .foregroundStyle(theme.onAccent)
            .lineLimit(1)
            .padding(.horizontal, 22)
            .frame(height: 50)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(
                LinearGradient(
                    colors: [theme.accent, theme.accentSecondary],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: Capsule()
            )
            .shadow(color: theme.accent.opacity(0.35), radius: 10, x: 0, y: 5)
            .opacity(configuration.isPressed ? 0.86 : 1)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

/// 次级按钮样式：主题色浅底 + 主题色文字
struct AuroraSecondaryButtonStyle: ButtonStyle {
    let theme: ModuleTheme
    var fullWidth: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(theme.font(.subheadline, weight: .semibold))
            .foregroundStyle(theme.accent)
            .lineLimit(1)
            .padding(.horizontal, 18)
            .frame(height: 46)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(theme.accent.opacity(theme.isDark ? 0.16 : 0.12), in: Capsule())
            .overlay(Capsule().strokeBorder(theme.accent.opacity(0.25), lineWidth: 1))
            .opacity(configuration.isPressed ? 0.8 : 1)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

/// 圆形图标按钮样式
struct AuroraIconButtonStyle: ButtonStyle {
    let theme: ModuleTheme
    var size: CGFloat = 50

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: size * 0.34, weight: .semibold))
            .foregroundStyle(theme.accent)
            .frame(width: size, height: size)
            .background(theme.cardFill, in: Circle())
            .overlay(Circle().strokeBorder(theme.cardBorder, lineWidth: 1))
            .shadow(color: theme.shadowColor, radius: theme.shadowRadius * 0.6, x: 0, y: 4)
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}
