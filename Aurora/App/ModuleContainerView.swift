import SwiftUI

/// 模块容器：根据当前激活的模块渲染对应的根视图。
///
/// `.id(env.activeModule)` 保证模块切换时整棵视图树被销毁重建，
/// 旧模块的视图状态、状态对象、手势与 Combine 订阅随之全部释放。
struct ModuleContainerView: View {
    @EnvironmentObject private var env: AppEnvironment

    var body: some View {
        Group {
            switch env.activeModule {
            case .focus:
                if let runtime = env.runtime as? FocusRuntime {
                    FocusModuleView(runtime: runtime)
                }
            case .calendar:
                if let runtime = env.runtime as? CalendarRuntime {
                    CalendarModuleView(runtime: runtime)
                }
            case .vault:
                if let runtime = env.runtime as? VaultRuntime {
                    VaultModuleView(runtime: runtime)
                }
            case .island:
                if let runtime = env.runtime as? IslandRuntime {
                    IslandModuleView(runtime: runtime)
                }
            case .link:
                if let runtime = env.runtime as? LinkRuntime {
                    LinkModuleView(runtime: runtime)
                }
            }
        }
        .environmentObject(env.router)
        .id(env.activeModule)
    }
}
