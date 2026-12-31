import Combine
import Foundation
import UIKit

/// 一次模块关闭时的资源释放报告，用于在切换动画与提示中展示
struct ShutdownReport: Equatable {
    var timers: Int = 0
    var tasks: Int = 0
    var subscriptions: Int = 0
    var observers: Int = 0
    var activities: Int = 0
    var duration: TimeInterval = 0

    /// 释放的后台资源总数
    var total: Int { timers + tasks + subscriptions + observers + activities }

    static let empty = ShutdownReport()
}

/// 模块运行时基类。
///
/// 每个模块都有一套完全独立的"后台进程"：计时器、常驻异步任务、Combine 订阅、
/// 通知监听、实时活动等。所有资源都必须通过本类的 `register` 方法登记，
/// 这样在切换模块时 `shutdown()` 才能把它们一次性、彻底地终止，
/// 防止旧模块的任务继续运行导致性能下降与耗电增加。
@MainActor
class BaseModuleRuntime: ObservableObject {

    // MARK: - 基本信息

    /// 所属模块
    let moduleID: ModuleID

    /// 是否正在运行
    @Published private(set) var isRunning = false

    /// 已运行时长（秒），由心跳计时器驱动
    @Published private(set) var uptime: TimeInterval = 0

    // MARK: - 资源登记

    private var timers: [Timer] = []
    private var tasks: [Task<Void, Never>] = []
    private var cancellables: Set<AnyCancellable> = []
    private var observers: [NSObjectProtocol] = []

    private var startedAt: Date?
    private var isShutDown = false

    init(moduleID: ModuleID) {
        self.moduleID = moduleID
    }

    // MARK: - 生命周期

    /// 启动运行时：开始心跳计时并调用子类 `configure()` 注册自身任务。
    func start() {
        guard !isRunning, !isShutDown else { return }
        isRunning = true
        startedAt = Date()
        uptime = 0

        // 心跳计时器：驱动"运行时长"展示，本身也作为模块的一项常驻资源登记在案
        let heartbeat = makeTimer(every: 1.0) { [weak self] in
            self?.heartbeatTick()
        }
        timers.append(heartbeat)

        configure()
    }

    /// 子类重写：在这里创建并登记自己的计时器、异步任务、订阅与监听
    func configure() {}

    /// 子类重写：在这里结束实时活动等额外资源，并返回释放的活动数量
    func teardown() -> Int { 0 }

    /// 关闭模块：终止全部计时器、异步任务、订阅、监听以及子类资源。
    /// - Returns: 本次释放的资源统计
    @discardableResult
    func shutdown() -> ShutdownReport {
        guard !isShutDown else { return .empty }
        isShutDown = true
        isRunning = false
        let startTime = CFAbsoluteTimeGetCurrent()

        // 1. 先停掉所有计时器，避免在清理过程中再次触发回调
        timers.forEach { $0.invalidate() }
        let timerCount = timers.count
        timers.removeAll()

        // 2. 取消全部常驻异步任务（循环内部会检查 Task.isCancelled 并退出）
        tasks.forEach { $0.cancel() }
        let taskCount = tasks.count
        tasks.removeAll()

        // 3. 释放 Combine 订阅
        let subscriptionCount = cancellables.count
        cancellables.removeAll()

        // 4. 移除通知监听
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        let observerCount = observers.count
        observers.removeAll()

        // 5. 让子类结束额外资源（例如灵动岛实时活动）
        let activityCount = teardown()

        let duration = CFAbsoluteTimeGetCurrent() - startTime
        return ShutdownReport(
            timers: timerCount,
            tasks: taskCount,
            subscriptions: subscriptionCount,
            observers: observerCount,
            activities: activityCount,
            duration: duration
        )
    }

    // MARK: - 资源登记方法

    /// 登记一个计时器
    func register(timer: Timer) {
        timers.append(timer)
    }

    /// 登记一个常驻异步任务
    func register(task: Task<Void, Never>) {
        tasks.append(task)
    }

    /// 登记一个 Combine 订阅
    func register(cancellable: AnyCancellable) {
        cancellables.insert(cancellable)
    }

    /// 登记一个通知监听令牌
    func register(observer: NSObjectProtocol) {
        observers.append(observer)
    }

    /// 当前占用的后台资源数量（供侧边栏"运行状态"展示）
    var activeResourceCount: Int {
        timers.count + tasks.count + cancellables.count + observers.count
    }

    /// 运行时长文本 mm:ss
    var uptimeText: String {
        let total = Int(uptime)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    // MARK: - 内部工具

    /// 创建一个主线程回调的重复计时器（默认加入 RunLoop.common，滚动时也能触发）。
    /// 注意：通过该方法创建的计时器不会自动登记，需要在子类里 `register(timer:)`。
    func makeTimer(every interval: TimeInterval, _ handler: @escaping @MainActor () -> Void) -> Timer {
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                // 模块关闭后（isRunning == false）即使有已派发的回调也直接丢弃，确保旧模块彻底停止耗电
                guard let self, self.isRunning else { return }
                handler()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        return timer
    }

    private func heartbeatTick() {
        guard isRunning, let startedAt else { return }
        uptime = Date().timeIntervalSince(startedAt)
    }
}
