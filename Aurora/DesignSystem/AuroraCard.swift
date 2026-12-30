import SwiftUI

/// 自研卡片容器：按当前主题自动适配填充色、描边、圆角与阴影。
struct AuroraCard<Content: View>: View {
    @Environment(\.auroraTheme) private var theme
    private let padding: CGFloat
    private let content: () -> Content

    init(padding: CGFloat = 18, @ViewBuilder content: @escaping () -> Content) {
        self.padding = padding
        self.content = content
    }

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.cardFill, in: RoundedRectangle(cornerRadius: theme.cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: theme.cornerRadius, style: .continuous)
                    .strokeBorder(theme.cardBorder, lineWidth: 1)
            )
            .shadow(color: theme.shadowColor, radius: theme.shadowRadius, x: 0, y: 8)
    }
}

/// 紧凑卡片容器：用于列表项等次级内容
struct AuroraSubCard<Content: View>: View {
    @Environment(\.auroraTheme) private var theme
    private let content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        content()
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.cardFill, in: RoundedRectangle(cornerRadius: max(theme.cornerRadius - 6, 12), style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: max(theme.cornerRadius - 6, 12), style: .continuous)
                    .strokeBorder(theme.cardBorder, lineWidth: 1)
            )
    }
}
