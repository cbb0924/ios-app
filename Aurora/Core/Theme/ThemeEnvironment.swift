import SwiftUI

/// 主题环境键：让任意层级的自研控件都能拿到当前模块主题。
private struct AuroraThemeKey: EnvironmentKey {
    static let defaultValue: ModuleTheme = .focus
}

extension EnvironmentValues {
    var auroraTheme: ModuleTheme {
        get { self[AuroraThemeKey.self] }
        set { self[AuroraThemeKey.self] = newValue }
    }
}

/// 模块背景：渐变底色 + 三团柔光光斑。
/// 每个模块的光斑颜色都来自自己的主题，切换模块时背景气质随之改变。
struct ModuleBackground: View {
    let theme: ModuleTheme

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [theme.backgroundTop, theme.backgroundBottom],
                startPoint: .top,
                endPoint: .bottom
            )
            GeometryReader { proxy in
                let w = proxy.size.width
                let h = proxy.size.height
                Circle()
                    .fill(theme.orbA)
                    .frame(width: w * 0.95, height: w * 0.95)
                    .blur(radius: 90)
                    .offset(x: -w * 0.4, y: -h * 0.12)
                Circle()
                    .fill(theme.orbB)
                    .frame(width: w * 0.8, height: w * 0.8)
                    .blur(radius: 100)
                    .offset(x: w * 0.55, y: h * 0.32)
                Circle()
                    .fill(theme.orbC)
                    .frame(width: w * 0.7, height: w * 0.7)
                    .blur(radius: 110)
                    .offset(x: -w * 0.2, y: h * 0.72)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}
