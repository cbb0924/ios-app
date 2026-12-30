import SwiftUI

/// 模块级路由。
///
/// 每个模块拥有独立的页签选择与导航栈（每个页签各一条栈），
/// 侧边栏的"返回上一级"按钮通过 `goBack()` 直接操作当前页签的导航栈。
@MainActor
final class ModuleRouter: ObservableObject {

    /// 所属模块
    let moduleID: ModuleID

    /// 当前选中的页签
    @Published var selectedTab: ModuleTab

    /// 每个页签对应的导航栈
    @Published private(set) var paths: [ModuleTab: [DetailPayload]]

    init(moduleID: ModuleID) {
        self.moduleID = moduleID
        let tabs = moduleID.tabs
        self.selectedTab = tabs.first ?? .focusHome
        var initial: [ModuleTab: [DetailPayload]] = [:]
        for tab in tabs {
            initial[tab] = []
        }
        self.paths = initial
    }

    /// 当前页签的导航栈
    var currentPath: [DetailPayload] {
        paths[selectedTab] ?? []
    }

    /// 当前页面是否可以返回上一级
    var canGoBack: Bool {
        !currentPath.isEmpty
    }

    /// 页面当前所处的标题（用于提示）
    var currentTitle: String {
        currentPath.last?.title ?? moduleID.displayName
    }

    /// 生成某个页签导航栈的绑定，供 `NavigationStack(path:)` 使用
    func binding(for tab: ModuleTab) -> Binding<[DetailPayload]> {
        Binding(
            get: { self.paths[tab] ?? [] },
            set: { newValue in
                if self.paths[tab] != newValue {
                    self.paths[tab] = newValue
                }
            }
        )
    }

    /// 在当前页签压入一个详情页
    func push(_ payload: DetailPayload) {
        paths[selectedTab, default: []].append(payload)
    }

    /// 返回上一级
    /// - Returns: 是否成功返回（false 表示已在首页）
    @discardableResult
    func goBack() -> Bool {
        guard var path = paths[selectedTab], !path.isEmpty else { return false }
        path.removeLast()
        paths[selectedTab] = path
        return true
    }
}
