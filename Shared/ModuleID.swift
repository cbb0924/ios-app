import Foundation

/// 应用内的模块标识。
///
/// 每个模块都相当于一个"独立的小 App"：拥有自己的主题、页签、侧边栏内容、
/// 后台运行时以及灵动岛/桌面小组件样式。模块之间完全隔离，切换时会销毁旧模块的全部任务。
enum ModuleID: String, CaseIterable, Identifiable, Codable {
    case focus
    case pulse
    case vault
    case island

    var id: String { rawValue }

    /// 中文名称
    var displayName: String {
        switch self {
        case .focus: return "专注"
        case .pulse: return "律动"
        case .vault: return "账本"
        case .island: return "灵动岛"
        }
    }

    /// 英文名称
    var englishName: String {
        switch self {
        case .focus: return "Focus"
        case .pulse: return "Pulse"
        case .vault: return "Vault"
        case .island: return "Island"
        }
    }

    /// 一句话描述
    var tagline: String {
        switch self {
        case .focus: return "轻盈极简的专注空间"
        case .pulse: return "暗夜霓虹的运动仪表"
        case .vault: return "温润典雅的个人账本"
        case .island: return "自由定制的灵动岛组件工坊"
        }
    }

    /// 模块主图标（SF Symbol）
    var symbol: String {
        switch self {
        case .focus: return "timer"
        case .pulse: return "bolt.heart.fill"
        case .vault: return "banknote.fill"
        case .island: return "capsule.portrait.fill"
        }
    }

    /// 模块主色（十六进制），供 App 与小组件、灵动岛共享
    var accentHex: UInt32 {
        switch self {
        case .focus: return 0x5B5BF6
        case .pulse: return 0xB6FF3B
        case .vault: return 0xAA7A2F
        case .island: return 0xF2608E
        }
    }

    /// 模块辅助色（十六进制）
    var secondaryHex: UInt32 {
        switch self {
        case .focus: return 0x9B7BFF
        case .pulse: return 0x2EE6C5
        case .vault: return 0x7E5D25
        case .island: return 0x36C3AA
        }
    }

    /// 主色之上的前景色（保证渐变按钮上的文字可读）
    var onAccentHex: UInt32 {
        switch self {
        case .focus: return 0xFFFFFF
        case .pulse: return 0x06110A
        case .vault: return 0xFFFFFF
        case .island: return 0xFFFFFF
        }
    }

    /// 模块是否采用深色外观
    var isDark: Bool { self == .pulse }

    /// 该模块的底部页签集合
    var tabs: [ModuleTab] {
        switch self {
        case .focus: return [.focusHome, .focusTasks, .focusMe]
        case .pulse: return [.pulseDashboard, .pulseWorkouts, .pulseMe]
        case .vault: return [.vaultAssets, .vaultLedger, .vaultMe]
        case .island: return [.islandStudio, .islandPreview, .islandMe]
        }
    }
}
