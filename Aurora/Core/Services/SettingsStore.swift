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
    }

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

    /// 手柄不透明度（0.45...1）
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
        self.handleOpacity = min(max(storedOpacity, 0.45), 1)
        self.hapticsEnabled = defaults.object(forKey: Keys.haptics) as? Bool ?? true
        self.activeModuleID = ModuleID(rawValue: defaults.string(forKey: Keys.activeModule) ?? "") ?? .focus
        // 同步触感反馈开关到全局服务（属性观察器在初始化阶段不会触发）
        Haptics.isEnabled = hapticsEnabled
    }

    // MARK: - 操作

    /// 把手柄恢复到默认位置与外观
    func resetSidebarAppearance() {
        handleSide = .left
        handleY = 0.52
        handleSize = 54
        handleOpacity = 0.96
    }
}
