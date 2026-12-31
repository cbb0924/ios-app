import Foundation
import SwiftUI

/// 侧边栏手柄停靠的边缘
enum SidebarSide: String {
    case left
    case right
}

/// 全局设置存储。
///
/// 所有属性写入时都会同步到 `UserDefaults`，重启应用后依然生效。
/// 目前包含：侧边栏开关 / 手柄位置与外观 / 触感反馈 / 上次使用的模块。
@MainActor
final class SettingsStore: ObservableObject {

    // MARK: - 存储键

    private enum Keys {
        static let sidebarEnabled = "aurora.sidebar.enabled"
        static let handleSide = "aurora.sidebar.handleSide"
        static let handleY = "aurora.sidebar.handleY"
        static let handleSize = "aurora.sidebar.handleSize"
        static let handleOpacity = "aurora.sidebar.handleOpacity"
        static let haptics = "aurora.haptics"
        static let activeModule = "aurora.activeModule"
        /// 默认启动模块（未设置表示跟随上次停留的模块）
        static let defaultModule = "aurora.defaultModule"
        /// 每个模块默认页签的键前缀，完整键为前缀 + 模块 rawValue
        static let defaultTabPrefix = "aurora.defaultTab."
    }

    /// 手柄允许的最小透明度（10%），再低就几乎看不见了
    static let minHandleOpacity: Double = 0.1

    // MARK: - 属性

    /// 是否在所有页面显示侧边栏（可在"我的"页签或侧边栏设置中开关）
    @Published var sidebarEnabled: Bool {
        didSet { defaults.set(sidebarEnabled, forKey: Keys.sidebarEnabled) }
    }

    /// 手柄当前停靠的边缘
    @Published var handleSide: SidebarSide {
        didSet { defaults.set(handleSide.rawValue, forKey: Keys.handleSide) }
    }

    /// 手柄在竖直方向的位置比例（0...1）
    @Published var handleY: Double {
        didSet { defaults.set(handleY, forKey: Keys.handleY) }
    }

    /// 手柄尺寸（44...64）
    @Published var handleSize: Double {
        didSet { defaults.set(handleSize, forKey: Keys.handleSize) }
    }

    /// 手柄不透明度（0.1...1），可调到很低以避免遮挡页面内容
    @Published var handleOpacity: Double {
        didSet { defaults.set(handleOpacity, forKey: Keys.handleOpacity) }
    }

    /// 是否启用触感反馈
    @Published var hapticsEnabled: Bool {
        didSet {
            defaults.set(hapticsEnabled, forKey: Keys.haptics)
            Haptics.isEnabled = hapticsEnabled
        }
    }

    /// 上次停留的模块，下次启动时直接恢复
    @Published var activeModuleID: ModuleID {
        didSet { defaults.set(activeModuleID.rawValue, forKey: Keys.activeModule) }
    }

    /// 默认启动模块；为 nil 表示跟随上次停留的模块
    @Published var defaultModuleID: ModuleID? {
        didSet {
            if let module = defaultModuleID {
                defaults.set(module.rawValue, forKey: Keys.defaultModule)
            } else {
                defaults.removeObject(forKey: Keys.defaultModule)
            }
        }
    }

    /// 每个模块进入时默认停留的页签（未记录的模块取该模块的第一个页签）
    @Published private(set) var defaultTabs: [ModuleID: ModuleTab] {
        didSet { persistDefaultTabs() }
    }

    private let defaults: UserDefaults

    // MARK: - 初始化

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.sidebarEnabled = defaults.object(forKey: Keys.sidebarEnabled) as? Bool ?? true
        self.handleSide = SidebarSide(rawValue: defaults.string(forKey: Keys.handleSide) ?? "") ?? .left
        let storedY = defaults.object(forKey: Keys.handleY) as? Double ?? 0.52
        self.handleY = min(max(storedY, 0), 1)
        let storedSize = defaults.object(forKey: Keys.handleSize) as? Double ?? 54
        self.handleSize = min(max(storedSize, 44), 64)
        let storedOpacity = defaults.object(forKey: Keys.handleOpacity) as? Double ?? 0.96
        self.handleOpacity = min(max(storedOpacity, Self.minHandleOpacity), 1)
        self.hapticsEnabled = defaults.object(forKey: Keys.haptics) as? Bool ?? true
        self.activeModuleID = ModuleID(rawValue: defaults.string(forKey: Keys.activeModule) ?? "") ?? .focus
        self.defaultModuleID = ModuleID(rawValue: defaults.string(forKey: Keys.defaultModule) ?? "")
        // 读取每个模块已保存的默认页签，并校验其确实属于该模块
        var storedTabs: [ModuleID: ModuleTab] = [:]
        for module in ModuleID.allCases {
            let raw = defaults.string(forKey: Keys.defaultTabPrefix + module.rawValue) ?? ""
            if let tab = ModuleTab(rawValue: raw), module.tabs.contains(tab) {
                storedTabs[module] = tab
            }
        }
        self.defaultTabs = storedTabs
        // 同步触感反馈开关到全局服务（属性观察器在初始化阶段不会触发）
        Haptics.isEnabled = hapticsEnabled
    }

    // MARK: - 操作

    /// 启动时应该进入的模块：设置了默认模块就直接进入默认模块，否则恢复上次停留的模块。
    /// 该值在 App 启动时同步读取，保证首帧就是目标模块，不会先显示其它模块再闪切。
    var launchModuleID: ModuleID {
        defaultModuleID ?? activeModuleID
    }

    /// 某个模块进入时默认显示的页签
    func defaultTab(for module: ModuleID) -> ModuleTab {
        if let stored = defaultTabs[module], module.tabs.contains(stored) {
            return stored
        }
        return module.tabs.first ?? .focusHome
    }

    /// 设置某个模块的默认页签（仅接受属于该模块的页签）
    func setDefaultTab(_ tab: ModuleTab, for module: ModuleID) {
        guard module.tabs.contains(tab) else { return }
        defaultTabs[module] = tab
    }

    /// 把手柄恢复到默认位置与外观
    func resetSidebarAppearance() {
        handleSide = .left
        handleY = 0.52
        handleSize = 54
        handleOpacity = 0.96
    }

    /// 将默认页签表写入 UserDefaults
    private func persistDefaultTabs() {
        for module in ModuleID.allCases {
            let key = Keys.defaultTabPrefix + module.rawValue
            if let tab = defaultTabs[module] {
                defaults.set(tab.rawValue, forKey: key)
            } else {
                defaults.removeObject(forKey: key)
            }
        }
    }
}
