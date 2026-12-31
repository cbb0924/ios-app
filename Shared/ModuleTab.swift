import Foundation

/// 底部页签标识。每个模块只使用属于自己的那几个页签。
enum ModuleTab: String, Identifiable, Hashable, CaseIterable {
    // 专注模块
    case focusHome
    case focusTasks
    case focusMe
    // 律动模块
    case pulseDashboard
    case pulseWorkouts
    case pulseMe
    // 账本模块
    case vaultAssets
    case vaultLedger
    case vaultMe
    // 灵动岛组件模块
    case islandStudio
    case islandPreview
    case islandMe

    var id: String { rawValue }

    /// 页签标题
    var title: String {
        switch self {
        case .focusHome: return "概览"
        case .focusTasks: return "任务"
        case .focusMe: return "我的"
        case .pulseDashboard: return "仪表"
        case .pulseWorkouts: return "训练"
        case .pulseMe: return "我的"
        case .vaultAssets: return "资产"
        case .vaultLedger: return "账单"
        case .vaultMe: return "我的"
        case .islandStudio: return "工坊"
        case .islandPreview: return "预览"
        case .islandMe: return "我的"
        }
    }

    /// 页签图标
    var symbol: String {
        switch self {
        case .focusHome: return "sun.max.fill"
        case .focusTasks: return "checklist"
        case .focusMe: return "person.fill"
        case .pulseDashboard: return "waveform.path.ecg"
        case .pulseWorkouts: return "figure.run"
        case .pulseMe: return "person.fill"
        case .vaultAssets: return "creditcard.fill"
        case .vaultLedger: return "doc.text.fill"
        case .vaultMe: return "person.fill"
        case .islandStudio: return "square.grid.2x2.fill"
        case .islandPreview: return "eye.fill"
        case .islandMe: return "person.fill"
        }
    }
}
