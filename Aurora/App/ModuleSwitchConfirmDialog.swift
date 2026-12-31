import SwiftUI

/// 模块切换确认弹窗（自绘样式，替代系统 `confirmationDialog`）。
/// 展示当前模块 → 目标模块的图标过渡、切换说明与资源释放提示。
struct ModuleSwitchConfirmDialog: View {
    @Environment(\.auroraTheme) private var theme
    let from: ModuleID
    let target: ModuleID
    let message: String
    let onCancel: () -> Void
    let onConfirm: () -> Void

    @State private var appeared = false

    private var targetTheme: ModuleTheme { target.theme }
    private var fromTheme: ModuleTheme { from.theme }

    var body: some View {
        ZStack {
            Color.black.opacity(theme.isDark ? 0.62 : 0.36)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { onCancel() }

            card
                .padding(.horizontal, 30)
                .scaleEffect(appeared ? 1 : 0.92)
                .opacity(appeared ? 1 : 0)
        }
        .onAppear {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) {
                appeared = true
            }
        }
    }

    // MARK: - 卡片主体

    private var card: some View {
        VStack(spacing: 16) {
            iconTransition

            VStack(spacing: 6) {
                Text("切换到「\(target.displayName)」？")
                    .font(.system(size: 20, weight: .bold, design: theme.fontDesign))
                    .foregroundStyle(theme.textPrimary)
                    .multilineTextAlignment(.center)
                Text("\(target.englishName) · \(target.tagline)")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(theme.accent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(theme.accent.opacity(0.12), in: Capsule())
            }

            Text(message)
                .font(theme.font(.footnote))
                .foregroundStyle(theme.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            releaseHint

            VStack(spacing: 8) {
                Button(action: onConfirm) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 14, weight: .bold))
                        Text("立即切换")
                            .font(theme.font(.headline, weight: .semibold))
                    }
                    .foregroundStyle(Color(hex: target.onAccentHex))
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(targetTheme.gradient, in: Capsule())
                    .shadow(color: targetTheme.accent.opacity(0.35), radius: 12, x: 0, y: 6)
                }
                .buttonStyle(.plain)

                Button(action: onCancel) {
                    Text("取消")
                        .font(theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(theme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(theme.track.opacity(0.7), in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 2)
        }
        .padding(22)
        .frame(maxWidth: 340)
        .background(theme.cardFill, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .strokeBorder(theme.cardBorder, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(theme.isDark ? 0.5 : 0.16), radius: 30, x: 0, y: 16)
    }

    // MARK: - 顶部图标

    private var iconTransition: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(fromTheme.gradient)
                    .frame(width: 44, height: 44)
                    .opacity(0.55)
                Image(systemName: from.symbol)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Color(hex: from.onAccentHex))
                    .opacity(0.9)
            }
            Image(systemName: "arrow.right")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(theme.textTertiary)
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(targetTheme.gradient)
                    .frame(width: 64, height: 64)
                Image(systemName: target.symbol)
                    .font(.system(size: 27, weight: .bold))
                    .foregroundStyle(Color(hex: target.onAccentHex))
            }
            .shadow(color: targetTheme.accent.opacity(0.35), radius: 12, x: 0, y: 6)
        }
        .padding(.top, 4)
    }

    // MARK: - 资源释放提示

    private var releaseHint: some View {
        HStack(spacing: 8) {
            Image(systemName: "bolt.slash.fill")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(theme.accent)
            Text("结束「\(from.displayName)」全部后台任务 · 计时器 / 订阅 / 灵动岛")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(theme.accent.opacity(0.09), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
