import SwiftUI

/// 顶部轻提示浮层：读取 `ToastCenter.current`，以胶囊形态滑入屏幕顶部。
struct ToastOverlay: View {
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.auroraTheme) private var theme

    var body: some View {
        VStack {
            if let toast = env.toast.current {
                HStack(spacing: 8) {
                    Image(systemName: toast.symbol)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(theme.accent)
                    Text(toast.message)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(theme.cardBorder, lineWidth: 1))
                .shadow(color: Color.black.opacity(0.16), radius: 14, x: 0, y: 6)
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
            Spacer(minLength: 0)
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: env.toast.current)
        .allowsHitTesting(false)
    }
}
