import Combine
import SwiftUI

/// 模块切换过渡信息（用于全屏切换动画展示资源释放情况）
struct ModuleSwitchInfo: Equatable {
    enum Phase: Equatable {
        /// 正在关闭旧模块
        case shuttingDown
        /// 正在启动新模块
        case launching
    }

    var from: ModuleID
    var to: ModuleID
    var report: ShutdownReport
    var phase: Phase
}

/// 应用全局环境：持有设置、提示、当前模块、路由与运行时，并负责模块切换时的资源回收。
@MainActor
final class AppEnvironment: ObservableObject {

    // MARK: - 全局服务

    /// 持久化设置
    let settings: SettingsStore

    /// 顶部轻提示
    let toast = ToastCenter()

    // MARK: - 当前模块

    /// 当前激活的模块
    @Published private(set) var activeModule: ModuleID

    /// 当前模块的路由（切换模块时会整体替换）
    @Published private(set) var router: ModuleRouter

    /// 当前模块的运行时（切换模块时会销毁重建）
    @Published private(set) var runtime: BaseModuleRuntime

    // MARK: - 切换与弹层状态

    /// 模块切换过渡信息（非 nil 表示正在切换）
    @Published var switchInfo: ModuleSwitchInfo?

    /// 待确认切换的目标模块（展示确认弹窗）
    @Published var pendingSwitch: ModuleID?

    /// 是否正在展示"侧边栏设置"弹层
    @Published var sidebarSettingsPresented = false

    private var switchTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()

    // MARK: - 计算属性

    /// 当前模块主题
    var theme: ModuleTheme { activeModule.theme }

    /// 是否处于模块切换过程中
    var isSwitching: Bool { switchInfo != nil }

    /// 切换到目标模块的确认标题
    var switchConfirmTitle: String {
        guard let target = pendingSwitch else { return "切换模块" }
        return "切换到「\(target.displayName) \(target.englishName)」？"
    }

    /// 切换到目标模块的确认说明
    var switchConfirmMessage: String {
        "将结束当前「\(activeModule.displayName)」的全部后台任务（计时器、异步任务、订阅、通知监听与灵动岛活动），并进入全新的界面与运行环境。"
    }

    // MARK: - 初始化

    init(settings: SettingsStore? = nil) {
        let store = settings ?? SettingsStore()
        self.settings = store
        // 启动阶段同步确定初始模块与初始页签（默认模块 / 默认页签在首帧前就生效，不会先闪一下其它模块）
        let start = store.launchModuleID
        self.activeModule = start
        self.router = ModuleRouter(moduleID: start, initialTab: store.defaultTab(for: start))
        let initialRuntime = ModuleFactory.makeRuntime(start)
        self.runtime = initialRuntime

        // 转发子对象的变更通知，保证设置 / 提示变化时界面能够刷新
        store.objectWillChange
            .merge(with: toast.objectWillChange)
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)

        // 清理上次异常退出遗留的实时活动
        LiveActivityController.endAllStaleActivities()

        // 启动初始模块运行时
        initialRuntime.start()
    }

    // MARK: - 绑定辅助

    /// 把 `SettingsStore` 的属性包装成 Binding，方便自研控件直接绑定
    func binding<T>(_ keyPath: ReferenceWritableKeyPath<SettingsStore, T>) -> Binding<T> {
        Binding(
            get: { self.settings[keyPath: keyPath] },
            set: { self.settings[keyPath: keyPath] = $0 }
        )
    }

    // MARK: - 模块切换

    /// 请求切换模块（弹出确认弹窗）
    func requestSwitch(to module: ModuleID) {
        guard module != activeModule, !isSwitching else { return }
        pendingSwitch = module
    }

    /// 确认切换
    func confirmPendingSwitch() {
        guard let target = pendingSwitch else { return }
        pendingSwitch = nil
        performSwitch(to: target)
    }

    /// 执行模块切换：
    /// 1. 立即调用旧模块 `shutdown()`，终止其全部计时器、任务、订阅、监听与实时活动；
    /// 2. 播放过渡动画，同时把旧模块的视图树与运行时释放；
    /// 3. 装载新模块的路由与运行时并启动。
    func performSwitch(to module: ModuleID) {
        guard module != activeModule, !isSwitching else { return }
        let from = activeModule
        Haptics.impact(.medium)
        toast.clear()

        // 1. 立刻停掉旧模块的一切后台工作
        let report = runtime.shutdown()
        switchInfo = ModuleSwitchInfo(from: from, to: module, report: report, phase: .shuttingDown)

        // 2. 过渡动画 → 替换模块 → 启动新运行时
        switchTask?.cancel()
        switchTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 560_000_000)
            guard let self, !Task.isCancelled else { return }

            self.activeModule = module
            self.settings.activeModuleID = module
            // 进入新模块时直接落在该模块的默认页签上，避免先显示第一个页签再跳转
            self.router = ModuleRouter(moduleID: module, initialTab: self.settings.defaultTab(for: module))
            let next = ModuleFactory.makeRuntime(module)
            self.runtime = next
            next.start()
            self.switchInfo = ModuleSwitchInfo(from: from, to: module, report: report, phase: .launching)

            try? await Task.sleep(nanoseconds: 420_000_000)
            guard !Task.isCancelled else { return }
            self.switchInfo = nil
            self.toast.show(
                "已切换到「\(module.displayName)」· 释放 \(report.total) 项后台资源",
                symbol: "arrow.triangle.2.circlepath.circle.fill"
            )
        }
    }

    // MARK: - 深链

    /// 处理小组件 / 灵动岛点击跳转，例如 `aurora://module/calendar`
    func handleDeepLink(_ url: URL) {
        guard url.scheme == "aurora", url.host == "module" else { return }
        let raw = url.lastPathComponent
        guard let module = ModuleID.resolve(raw), module != activeModule else { return }
        performSwitch(to: module)
    }
}
