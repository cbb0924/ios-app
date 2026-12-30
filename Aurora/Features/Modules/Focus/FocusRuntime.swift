import Combine
import SwiftUI
import UIKit

/// 专注任务模型
struct FocusTask: Identifiable, Hashable {
    let id: UUID
    var title: String
    var tag: String
    var estimateMinutes: Int
    var isDone: Bool

    init(id: UUID = UUID(), title: String, tag: String, estimateMinutes: Int = 25, isDone: Bool = false) {
        self.id = id
        self.title = title
        self.tag = tag
        self.estimateMinutes = estimateMinutes
        self.isDone = isDone
    }

    static let samples: [FocusTask] = [
        FocusTask(title: "整理产品需求文档", tag: "工作", estimateMinutes: 45),
        FocusTask(title: "阅读《深度工作》第三章", tag: "阅读", estimateMinutes: 30, isDone: true),
        FocusTask(title: "完成 SwiftUI 动效练习", tag: "学习", estimateMinutes: 25),
        FocusTask(title: "回复团队邮件", tag: "工作", estimateMinutes: 15, isDone: true)
    ]
}

/// 专注模块运行时。
///
/// 负责番茄钟计时、任务清单、灵动岛同步等后台工作。
/// 计时器、常驻异步任务与通知监听全部登记到 `BaseModuleRuntime`，
/// 切换模块时会被一次性终止。
@MainActor
final class FocusRuntime: BaseModuleRuntime {

    /// 番茄钟阶段
    enum Phase: String {
        case focus
        case rest

        var title: String {
            self == .focus ? "专注中" : "休息中"
        }

        var symbol: String {
            self == .focus ? "brain.head.profile" : "cup.and.saucer.fill"
        }
    }

    // MARK: - 已发布状态

    @Published var phase: Phase = .focus
    @Published var isTimerRunning = false
    @Published var secondsRemaining: Int = 25 * 60
    @Published var completedSessions: Int = 3
    @Published var focusMinutesToday: Int = 112
    @Published var tasks: [FocusTask] = FocusTask.samples
    @Published var lastInsight: String = "午后 14:00 – 16:00 是你的高效时段"

    /// 专注时长（分钟），范围 15...60
    @Published var focusDurationMinutes: Double = 25 {
        didSet {
            if !isTimerRunning && phase == .focus {
                secondsRemaining = totalSeconds
            }
        }
    }

    /// 休息时长（分钟），范围 5...15
    @Published var restDurationMinutes: Double = 5 {
        didSet {
            if !isTimerRunning && phase == .rest {
                secondsRemaining = totalSeconds
            }
        }
    }

    @Published var autoStartRest: Bool = true

    /// 是否同步到灵动岛 / 锁屏实时活动
    @Published var liveActivityEnabled: Bool = true {
        didSet {
            if !liveActivityEnabled {
                liveActivity.end()
            } else if isTimerRunning {
                startLiveActivity()
            }
        }
    }

    /// 本模块独占的灵动岛控制器
    let liveActivity = LiveActivityController()

    init() {
        super.init(moduleID: .focus)
    }

    // MARK: - 计算属性

    var totalSeconds: Int {
        Int((phase == .focus ? focusDurationMinutes : restDurationMinutes) * 60)
    }

    var progress: Double {
        guard totalSeconds > 0 else { return 0 }
        return min(1, max(0, 1 - Double(secondsRemaining) / Double(totalSeconds)))
    }

    var remainingText: String {
        let seconds = max(0, secondsRemaining)
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    var pendingTasks: [FocusTask] {
        tasks.filter { !$0.isDone }
    }

    var doneTasks: [FocusTask] {
        tasks.filter { $0.isDone }
    }

    var todayGoalProgress: Double {
        min(1, Double(focusMinutesToday) / 180.0)
    }

    // MARK: - 生命周期

    override func configure() {
        // 1) 每秒推进番茄钟
        let timer = makeTimer(every: 1.0) { [weak self] in
            self?.tick()
        }
        register(timer: timer)

        // 2) 常驻异步任务：每 12 秒刷新一次洞察文案（切换模块时会被取消）
        let insightTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 12_000_000_000)
                guard !Task.isCancelled, let self else { break }
                self.refreshInsight()
            }
        }
        register(task: insightTask)

        // 3) 通知监听：进入后台时记录时间（模块销毁时必须移除，否则会泄漏）
        let token = NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.handleEnterBackground()
            }
        }
        register(observer: token)
    }

    override func teardown() -> Int {
        // 结束本模块发起的灵动岛活动
        return liveActivity.endImmediately() ? 1 : 0
    }

    // MARK: - 计时逻辑

    private func tick() {
        guard isTimerRunning else { return }
        if secondsRemaining > 0 {
            secondsRemaining -= 1
            if phase == .focus, secondsRemaining % 60 == 0 {
                focusMinutesToday += 1
            }
            if liveActivity.isActive, secondsRemaining % 5 == 0 {
                updateLiveActivity()
            }
        }
        if secondsRemaining <= 0 {
            completePhase()
        }
    }

    private func completePhase() {
        if phase == .focus {
            completedSessions += 1
            Haptics.notify(.success)
            if autoStartRest {
                phase = .rest
                secondsRemaining = totalSeconds
                isTimerRunning = true
                if liveActivityEnabled {
                    liveActivity.end()
                    startLiveActivity()
                }
            } else {
                phase = .rest
                isTimerRunning = false
                secondsRemaining = totalSeconds
                liveActivity.end()
            }
        } else {
            Haptics.notify(.success)
            phase = .focus
            isTimerRunning = false
            secondsRemaining = totalSeconds
            liveActivity.end()
        }
    }

    private func refreshInsight() {
        let pool = [
            "午后 14:00 – 16:00 是你的高效时段",
            "连续专注 25 分钟后短暂休息，效率更高",
            "上午完成 2 个番茄，比昨天多 1 个",
            "把手机放远一点，你平均能多专注 8 分钟"
        ]
        if let next = pool.randomElement(), next != lastInsight {
            lastInsight = next
        }
    }

    private func handleEnterBackground() {
        // 演示用：真实项目可在这里落盘未保存的数据
        if isTimerRunning && liveActivityEnabled {
            updateLiveActivity()
        }
    }

    // MARK: - 操作

    func toggleTimer() {
        isTimerRunning.toggle()
        if isTimerRunning {
            Haptics.impact(.light)
            if liveActivityEnabled {
                startLiveActivity()
            }
        } else {
            Haptics.impact(.soft)
            liveActivity.end()
        }
    }

    func resetTimer() {
        isTimerRunning = false
        secondsRemaining = totalSeconds
        liveActivity.end()
        Haptics.impact(.soft)
    }

    /// 跳过当前阶段
    func skipPhase() {
        phase = phase == .focus ? .rest : .focus
        isTimerRunning = false
        secondsRemaining = totalSeconds
        liveActivity.end()
        Haptics.impact(.light)
    }

    // MARK: - 灵动岛

    private func startLiveActivity() {
        liveActivity.start(
            module: .focus,
            title: phase == .focus ? "专注进行中" : "休息一下",
            subtitle: phase == .focus ? "保持心流，远离干扰" : "放松片刻，准备下一轮",
            valueText: remainingText,
            unit: "剩余",
            progress: progress,
            symbol: phase.symbol
        )
    }

    private func updateLiveActivity() {
        liveActivity.update(valueText: remainingText, progress: progress)
    }

    // MARK: - 任务清单

    func addTask(title: String, tag: String, estimateMinutes: Int) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let finalTag = tag.trimmingCharacters(in: .whitespacesAndNewlines)
        let task = FocusTask(
            title: trimmed,
            tag: finalTag.isEmpty ? "随手记" : finalTag,
            estimateMinutes: max(5, estimateMinutes)
        )
        tasks.insert(task, at: 0)
        Haptics.impact(.light)
    }

    func toggleTask(_ task: FocusTask) {
        guard let index = tasks.firstIndex(where: { $0.id == task.id }) else { return }
        tasks[index].isDone.toggle()
        Haptics.selection()
    }

    func deleteTask(_ task: FocusTask) {
        tasks.removeAll { $0.id == task.id }
        Haptics.impact(.soft)
    }
}
