import Foundation

/// 模块运行时工厂：根据模块标识创建对应的运行时实例。
@MainActor
enum ModuleFactory {
    static func makeRuntime(_ moduleID: ModuleID) -> BaseModuleRuntime {
        switch moduleID {
        case .focus:
            return FocusRuntime()
        case .calendar:
            return CalendarRuntime()
        case .vault:
            return VaultRuntime()
        case .island:
            return IslandRuntime()
        case .link:
            return LinkRuntime()
        }
    }
}
