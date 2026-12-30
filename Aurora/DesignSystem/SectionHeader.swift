import SwiftUI

/// 区块标题：主标题 + 可选副标题 + 可选右侧操作按钮。
struct SectionHeader: View {
    @Environment(\.auroraTheme) private var theme
    let title: String
    var subtitle: String? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 18, weight: .bold, design: theme.fontDesign))
                    .foregroundStyle(theme.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .font(theme.font(.caption))
                        .foregroundStyle(theme.textSecondary)
                }
            }
            Spacer(minLength: 8)
            if let actionTitle, let action {
                Button(action: action) {
                    HStack(spacing: 2) {
                        Text(actionTitle)
                            .font(theme.font(.caption, weight: .semibold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .foregroundStyle(theme.accent)
                }
                .buttonStyle(.plain)
            }
        }
    }
}
