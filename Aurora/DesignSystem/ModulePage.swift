import SwiftUI

/// 模块页面的统一滚动容器：大标题区 + 内容区，底部预留悬浮页签栏的空间。
struct ModulePage<Content: View>: View {
    @Environment(\.auroraTheme) private var theme
    private let eyebrow: String?
    private let title: String
    private let subtitle: String?
    private let content: () -> Content

    init(
        eyebrow: String? = nil,
        title: String,
        subtitle: String? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.eyebrow = eyebrow
        self.title = title
        self.subtitle = subtitle
        self.content = content
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                header
                content()
            }
            .padding(.horizontal, 20)
            .padding(.top, 6)
            .padding(.bottom, 124)
        }
        .scrollDismissesKeyboard(.interactively)
        .toolbar(.hidden, for: .navigationBar)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let eyebrow {
                Text(eyebrow)
                    .font(.system(size: 11, weight: .bold, design: theme.fontDesign))
                    .foregroundStyle(theme.accent)
                    .tracking(1.4)
            }
            Text(title)
                .font(.system(size: 32, weight: .bold, design: theme.fontDesign))
                .foregroundStyle(theme.textPrimary)
            if let subtitle {
                Text(subtitle)
                    .font(theme.font(.subheadline))
                    .foregroundStyle(theme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
    }
}
