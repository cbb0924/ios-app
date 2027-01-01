import Foundation

/// 应用内的模块标识。
///
/// 每个模块都相当于一个"独立的小 App"：拥有自己的主题、页签、侧边栏内容、
/// 后台运行时以及灵动岛/桌面小组件样式。模块之间完全隔离，切换时会销毁旧模块的全部任务。
enum ModuleID: String, CaseIterable, Identifiable, Codable {
    case focus
    case calendar
    case vault
    case island
    case link

    var id: String { rawValue }

    /// 从持久化字符串还原模块标识。
    /// 旧版本保存的 `"pulse"`（律动模块）已下线，统一迁移到「日历」模块。
    static func resolve(_ raw: String) -> ModuleID? {
        if let module = ModuleID(rawValue: raw) { return module }
        if raw == "pulse" { return .calendar }
        return nil
    }

    /// 中文名称
    var displayName: String {
        switch self {
        case .focus: return "专注"
        case .calendar: return "日历"
        case .vault: return "账本"
        case .island: return "灵动岛"
        case .link: return "外链"
        }
    }

    /// 英文名称
    var englishName: String {
        switch self {
        case .focus: return "Focus"
        case .calendar: return "Calendar"
        case .vault: return "Vault"
        case .island: return "Island"
        case .link: return "Links"
        }
    }

    /// 一句话描述
    var tagline: String {
        switch self {
        case .focus: return "轻盈极简的专注空间"
        case .calendar: return "清晰顺手的日程与农历日历"
        case .vault: return "温润典雅的个人账本"
        case .island: return "自由定制的灵动岛组件工坊"
        case .link: return "把常用网站收进首页的移动浏览器"
        }
    }

    /// 模块主图标（SF Symbol）
    var symbol: String {
        switch self {
        case .focus: return "timer"
        case .calendar: return "calendar"
        case .vault: return "banknote.fill"
        case .island: return "capsule.portrait.fill"
        case .link: return "link"
        }
    }

    /// 模块主色（十六进制），供 App 与小组件、灵动岛共享
    var accentHex: UInt32 {
        switch self {
        case .focus: return 0x5B5BF6
        case .calendar: return 0xCE6A26
        case .vault: return 0xAA7A2F
        case .island: return 0xF2608E
        case .link: return 0x0F8C82
        }
    }

    /// 模块辅助色（十六进制）
    var secondaryHex: UInt32 {
        switch self {
        case .focus: return 0x9B7BFF
        case .calendar: return 0x5E8FD9
        case .vault: return 0x7E5D25
        case .island: return 0x36C3AA
        case .link: return 0x4FA8E0
        }
    }

    /// 主色之上的前景色（保证渐变按钮上的文字可读）
    var onAccentHex: UInt32 {
        switch self {
        case .focus: return 0xFFFFFF
        case .calendar: return 0xFFFFFF
        case .vault: return 0xFFFFFF
        case .island: return 0xFFFFFF
        case .link: return 0xFFFFFF
        }
    }

    /// 模块是否采用深色外观（所有模块均使用浅色外观）
    var isDark: Bool { false }

    /// 该模块的底部页签集合
    var tabs: [ModuleTab] {
        switch self {
        case .focus: return [.focusHome, .focusTasks, .focusMe]
        case .calendar: return [.calendarMonth, .calendarAgenda, .calendarMe]
        case .vault: return [.vaultAssets, .vaultLedger, .vaultMe]
        case .island: return [.islandStudio, .islandPreview, .islandMe]
        case .link: return [.linkHome, .linkConfig, .linkMe]
        }
    }
}
