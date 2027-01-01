import SwiftUI

// MARK: - 主题枚举

/// 底部页签栏的样式
enum TabBarStyle {
    /// 悬浮胶囊样式（专注 / 日历 / 灵动岛）
    case floating
    /// 通栏停靠样式（账本）
    case docked
}

/// 模块主题。
///
/// 每个模块通过一份 `ModuleTheme` 定义自己完整的视觉语言：
/// 颜色、圆角、阴影、字体风格、页签栏样式等。所有自研控件都通过
/// `@Environment(\.auroraTheme)` 读取主题，从而在切换模块时"摇身一变"成另一个 App。
struct ModuleTheme {
    let id: ModuleID
    let isDark: Bool

    // 品牌色
    let accent: Color
    let accentSecondary: Color
    let onAccent: Color

    // 背景
    let backgroundTop: Color
    let backgroundBottom: Color
    let orbA: Color
    let orbB: Color
    let orbC: Color

    // 卡片
    let cardFill: Color
    let cardBorder: Color

    // 文字
    let textPrimary: Color
    let textSecondary: Color
    let textTertiary: Color

    // 功能色
    let track: Color
    let success: Color
    let warning: Color
    let danger: Color

    // 容器
    let tabBarFill: Color
    let panelFill: Color
    let cornerRadius: CGFloat
    let shadowColor: Color
    let shadowRadius: CGFloat

    // 风格
    let fontDesign: Font.Design
    let tabBarStyle: TabBarStyle

    /// 主渐变（主色 -> 辅助色）
    var gradient: LinearGradient {
        LinearGradient(colors: [accent, accentSecondary], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// 按主题字体风格生成系统字体
    func font(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> Font {
        .system(style, design: fontDesign, weight: weight)
    }
}

// MARK: - 三套模块主题

extension ModuleTheme {

    /// 专注 Focus：浅色、轻盈、圆润的靛紫风格
    static let focus = ModuleTheme(
        id: .focus,
        isDark: false,
        accent: Color(hex: 0x5B5BF6),
        accentSecondary: Color(hex: 0x9B7BFF),
        onAccent: .white,
        backgroundTop: Color(hex: 0xF7F8FE),
        backgroundBottom: Color(hex: 0xECF0FC),
        orbA: Color(hex: 0xB9B5FF, alpha: 0.55),
        orbB: Color(hex: 0xA8F0DC, alpha: 0.5),
        orbC: Color(hex: 0xFFD9C2, alpha: 0.45),
        cardFill: .white,
        cardBorder: Color(hex: 0xE7E9F8),
        textPrimary: Color(hex: 0x171A2E),
        textSecondary: Color(hex: 0x5C6380),
        textTertiary: Color(hex: 0x9BA1BA),
        track: Color(hex: 0xE8EAF6),
        success: Color(hex: 0x2BB673),
        warning: Color(hex: 0xF5A524),
        danger: Color(hex: 0xEF4B5B),
        tabBarFill: .white,
        panelFill: .white,
        cornerRadius: 24,
        shadowColor: Color(hex: 0x5B5BF6, alpha: 0.14),
        shadowRadius: 18,
        fontDesign: .rounded,
        tabBarStyle: .floating
    )

    /// 日历 Calendar：墨蓝夜空底的暖橙风格，适合查看月度日程与提醒
    static let calendar = ModuleTheme(
        id: .calendar,
        isDark: true,
        accent: Color(hex: 0xFFB454),
        accentSecondary: Color(hex: 0x6FA8FF),
        onAccent: Color(hex: 0x141C2E),
        backgroundTop: Color(hex: 0x0B1222),
        backgroundBottom: Color(hex: 0x18233C),
        orbA: Color(hex: 0xFFB454, alpha: 0.16),
        orbB: Color(hex: 0x6FA8FF, alpha: 0.16),
        orbC: Color(hex: 0x5FD39B, alpha: 0.10),
        cardFill: Color(hex: 0x15203A),
        cardBorder: Color.white.opacity(0.08),
        textPrimary: Color(hex: 0xF4F7FF),
        textSecondary: Color(hex: 0xA7B6D4),
        textTertiary: Color(hex: 0x7183A6),
        track: Color.white.opacity(0.09),
        success: Color(hex: 0x5FD39B),
        warning: Color(hex: 0xFFB454),
        danger: Color(hex: 0xFF6B7D),
        tabBarFill: Color(hex: 0x121C34),
        panelFill: Color(hex: 0x111B32),
        cornerRadius: 22,
        shadowColor: Color.black.opacity(0.45),
        shadowRadius: 16,
        fontDesign: .rounded,
        tabBarStyle: .floating
    )

    /// 账本 Vault：暖米色纸张质感、衬线字体的鎏金风格
    static let vault = ModuleTheme(
        id: .vault,
        isDark: false,
        accent: Color(hex: 0xAA7A2F),
        accentSecondary: Color(hex: 0x7E5D25),
        onAccent: .white,
        backgroundTop: Color(hex: 0xFBF7EF),
        backgroundBottom: Color(hex: 0xF2EADA),
        orbA: Color(hex: 0xE9D7AE, alpha: 0.6),
        orbB: Color(hex: 0xC8E6D5, alpha: 0.45),
        orbC: Color(hex: 0xF3D9C8, alpha: 0.4),
        cardFill: Color(hex: 0xFFFDF8),
        cardBorder: Color(hex: 0xE9DCC2),
        textPrimary: Color(hex: 0x261F15),
        textSecondary: Color(hex: 0x6F6351),
        textTertiary: Color(hex: 0xA99B84),
        track: Color(hex: 0xEBE0CB),
        success: Color(hex: 0x1E7A55),
        warning: Color(hex: 0xD9952B),
        danger: Color(hex: 0xC2453D),
        tabBarFill: Color(hex: 0xFFFDF8),
        panelFill: Color(hex: 0xFFFDF8),
        cornerRadius: 18,
        shadowColor: Color(hex: 0x8C6A2B, alpha: 0.12),
        shadowRadius: 14,
        fontDesign: .serif,
        tabBarStyle: .docked
    )

    /// 灵动岛 Island：奶油粉绿、柔和可爱的组件工坊风格
    static let island = ModuleTheme(
        id: .island,
        isDark: false,
        accent: Color(hex: 0xF2608E),
        accentSecondary: Color(hex: 0x36C3AA),
        onAccent: .white,
        backgroundTop: Color(hex: 0xFFFAF0),
        backgroundBottom: Color(hex: 0xFFEEF2),
        orbA: Color(hex: 0xFFD3A8, alpha: 0.5),
        orbB: Color(hex: 0xB7F0E4, alpha: 0.5),
        orbC: Color(hex: 0xFFC3D8, alpha: 0.45),
        cardFill: Color(hex: 0xFFFFFC),
        cardBorder: Color(hex: 0xF7E3E6),
        textPrimary: Color(hex: 0x2B2230),
        textSecondary: Color(hex: 0x6E6173),
        textTertiary: Color(hex: 0xA79AA8),
        track: Color(hex: 0xF6E7EA),
        success: Color(hex: 0x2BB673),
        warning: Color(hex: 0xF5A524),
        danger: Color(hex: 0xEF4B5B),
        tabBarFill: Color(hex: 0xFFFFFC),
        panelFill: Color(hex: 0xFFFFFC),
        cornerRadius: 24,
        shadowColor: Color(hex: 0xF2608E, alpha: 0.14),
        shadowRadius: 18,
        fontDesign: .rounded,
        tabBarStyle: .floating
    )

    /// 根据模块标识取主题
    static func theme(for module: ModuleID) -> ModuleTheme {
        switch module {
        case .focus: return .focus
        case .calendar: return .calendar
        case .vault: return .vault
        case .island: return .island
        }
    }
}

extension ModuleID {
    /// 当前模块对应的主题
    var theme: ModuleTheme { ModuleTheme.theme(for: self) }
}
