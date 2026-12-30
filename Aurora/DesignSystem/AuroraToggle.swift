import SwiftUI

/// 自研开关：胶囊轨道 + 弹性滑块，开启时轨道填充主题渐变。
struct AuroraToggle: View {
    @Environment(\.auroraTheme) private var theme
    @Binding var isOn: Bool
    /// 紧凑模式（用于侧边栏等空间较小的场景）
    var compact: Bool = false

    private var width: CGFloat { compact ? 46 : 52 }
    private var height: CGFloat { compact ? 28 : 32 }
    private var knob: CGFloat { height - 6 }

    var body: some View {
        Button {
            Haptics.selection()
            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                isOn.toggle()
            }
        } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule()
                    .fill(
                        isOn
                            ? AnyShapeStyle(LinearGradient(colors: [theme.accent, theme.accentSecondary], startPoint: .leading, endPoint: .trailing))
                            : AnyShapeStyle(theme.track)
                    )
                    .frame(width: width, height: height)
                Circle()
                    .fill(Color.white)
                    .frame(width: knob, height: knob)
                    .shadow(color: Color.black.opacity(0.18), radius: 3, x: 0, y: 1)
                    .padding(3)
            }
            .frame(width: width, height: height)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("开关")
        .accessibilityValue(isOn ? "已开启" : "已关闭")
    }
}
