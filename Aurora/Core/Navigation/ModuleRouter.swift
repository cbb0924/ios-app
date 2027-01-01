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

    /// 侧边栏「返回上一级」的自定义拦截（返回 true 表示已处理，不再弹出导航栈）
    private var backHandler: (@MainActor () -> Bool)?
    /// 当前已安装拦截器的归属令牌，用于避免旧页面退场时误清新页面安装的拦截器
    private var backHandlerToken: UUID?

    /// 创建模块路由
    /// - Parameters:
    ///   - moduleID: 所属模块
    ///   - initialTab: 进入时默认停留的页签（传入 nil 或不属于该模块的页签时取模块第一个页签）
    init(moduleID: ModuleID, initialTab: ModuleTab? = nil) {
        self.moduleID = moduleID
        let tabs = moduleID.tabs
        if let initialTab, tabs.contains(initialTab) {
            self.selectedTab = initialTab
        } else {
            self.selectedTab = tabs.first ?? .focusHome
        }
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

    /// 清空当前页签的导航栈，回到页签根页面
    func popToRoot() {
        guard !(paths[selectedTab] ?? []).isEmpty else { return }
        paths[selectedTab] = []
    }

    /// 安装自定义「返回上一级」处理（例如外链内置浏览器优先回退网页历史）
    /// - Returns: 归属令牌，移除时传回 `removeBackHandler(_:)`
    @discardableResult
    func installBackHandler(_ handler: @escaping @MainActor () -> Bool) -> UUID {
        let token = UUID()
        backHandler = handler
        backHandlerToken = token
        return token
    }

    /// 移除指定令牌对应的「返回上一级」处理（令牌不匹配时不做任何事）
    func removeBackHandler(_ token: UUID) {
        guard backHandlerToken == token else { return }
        backHandler = nil
        backHandlerToken = nil
    }

    /// 统一处理侧边栏「返回上一级」：先询问自定义拦截，再弹出导航栈
    /// - Returns: 是否成功返回
    @discardableResult
    func handleBack() -> Bool {
        if let backHandler, backHandler() { return true }
        return goBack()
    }
}
