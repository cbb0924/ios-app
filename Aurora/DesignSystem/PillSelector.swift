import SwiftUI

/// 自研胶囊分段选择器
struct PillSelector: View {
    @Environment(\.auroraTheme) private var theme
    let options: [String]
    @Binding var selection: Int

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options.indices, id: \.self) { index in
                pillButton(title: options[index], index: index)
            }
        }
        .padding(4)
        .background(theme.track.opacity(0.75), in: Capsule())
    }

    private func pillButton(title: String, index: Int) -> some View {
        let isSelected = selection == index
        return Button {
            Haptics.selection()
            withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                selection = index
            }
        } label: {
            Text(title)
                .font(theme.font(.subheadline, weight: .semibold))
                .foregroundStyle(isSelected ? theme.onAccent : theme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background {
                    if isSelected {
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [theme.accent, theme.accentSecondary],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                    }
                }
        }
        .buttonStyle(.plain)
    }
}

/// 自研输入框
struct AuroraTextField: View {
    @Environment(\.auroraTheme) private var theme
    let placeholder: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .default
    /// 自动大写策略（输入网址时传 `.never`）
    var autocapitalization: TextInputAutocapitalization = .sentences
    /// 是否关闭自动纠错（输入网址时传 `true`）
    var autocorrectionDisabled: Bool = false

    var body: some View {
        TextField(placeholder, text: $text)
            .keyboardType(keyboard)
            .textInputAutocapitalization(autocapitalization)
            .autocorrectionDisabled(autocorrectionDisabled)
            .font(theme.font(.body))
            .foregroundStyle(theme.textPrimary)
            .padding(.horizontal, 14)
            .frame(height: 48)
            .background(theme.track.opacity(0.55), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(theme.cardBorder, lineWidth: 1)
            )
    }
}
