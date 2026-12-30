import SwiftUI

/// 侧边栏面板主体。
///
/// 布局严格分为三段：
/// - 顶部固定：模块名称 + 关闭按钮（X）
/// - 中间滚动：各模块自定义的配置内容
/// - 底部固定：侧边栏设置 / 收起 / 返回上一级
struct SidebarPanel<Content: View>: View {
    @Environment(\.auroraTheme) private var theme
    let moduleID: ModuleID
    let onClose: () -> Void
    let onSettings: () -> Void
    let onCollapse: () -> Void
    let onBack: () -> Void
    private let content: () -> Content

    init(
        moduleID: ModuleID,
        onClose: @escaping () -> Void,
        onSettings: @escaping () -> Void,
        onCollapse: @escaping () -> Void,
        onBack: @escaping () -> Void,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.moduleID = moduleID
        self.onClose = onClose
        self.onSettings = onSettings
        self.onCollapse = onCollapse
        self.onBack = onBack
        self.content = content
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            divider
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    content()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 14)
            }
            divider
            footer
        }
        .background(panelBackground)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .strokeBorder(Color.white.opacity(theme.isDark ? 0.12 : 0.75), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(theme.isDark ? 0.55 : 0.18), radius: 30, x: 0, y: 14)
    }

    // MARK: - 顶部（固定）

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(theme.gradient)
                    .frame(width: 38, height: 38)
                Image(systemName: moduleID.symbol)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Color(hex: moduleID.onAccentHex))
            }
            VStack(alignment: .leading, spacing: 1) {
                Text("\(moduleID.displayName) · \(moduleID.englishName)")
                    .font(.system(size: 17, weight: .bold, design: theme.fontDesign))
                    .foregroundStyle(theme.textPrimary)
                    .lineLimit(1)
                Text("模块侧边栏")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(theme.textSecondary)
            }
            Spacer(minLength: 6)
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(theme.textSecondary)
                    .frame(width: 32, height: 32)
                    .background(theme.track, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关闭侧边栏")
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 12)
    }

    // MARK: - 底部（固定）

    private var footer: some View {
        HStack(spacing: 8) {
            footerButton(title: "侧边栏设置", symbol: "gearshape.fill", action: onSettings)
            footerButton(title: "收起", symbol: "chevron.down.circle.fill", action: onCollapse)
            footerButton(title: "返回上一级", symbol: "arrow.uturn.backward.circle.fill", action: onBack)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
    }

    private func footerButton(title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 17, weight: .semibold))
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .foregroundStyle(theme.textPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                (theme.isDark ? Color.white.opacity(0.07) : Color.white.opacity(0.78)),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(theme.cardBorder, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - 装饰

    private var divider: some View {
        Rectangle()
            .fill(theme.cardBorder.opacity(0.85))
            .frame(height: 1)
    }

    private var panelBackground: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial)
            theme.panelFill.opacity(theme.isDark ? 0.82 : 0.86)
        }
    }
}
