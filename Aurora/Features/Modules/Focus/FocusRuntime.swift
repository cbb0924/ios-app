import Combine
import SwiftUI
import UIKit

/// 专注任务模型（完全由用户自己定义）
struct FocusTask: Identifiable, Hashable, Codable {
    let id: UUID
    var title: String
    var tag: String
    var estimateMinutes: Int
    var isDone: Bool
    var isPinned: Bool

    init(
        id: UUID = UUID(),
        title: String,
        tag: String,
        estimateMinutes: Int = 25,
        isDone: Bool = false,
        isPinned: Bool = false
    ) {
        self.id = id
        self.title = title
        self.tag = tag
        self.estimateMinutes = estimateMinutes
        self.isDone = isDone
        self.isPinned = isPinned
    }
}

/// 专注模块备份载荷
struct FocusBackup: Codable {
    var tasks: [FocusTask] = []
    var completedSessions: Int = 0
    var dailyFocus: [String: Int] = [:]
    var focusDurationMinutes: Double = 25
    var restDurationMinutes: Double = 5
    var autoStartRest: Bool = true
    var liveActivityEnabled: Bool = true
}

/// 专注模块运行时。
///
/// 负责番茄钟计时、任务清单、专注记录与本地数据持久化。
/// 所有任务与专注统计都来自用户自己的记录，实时保存到本机。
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

    /// 累计完成的番茄数
    @Published var completedSessions: Int = 0 {
        didSet { persist() }
    }

    /// 每日专注分钟数（key 为 yyyy-MM-dd）
    @Published var dailyFocus: [String: Int] = [:] {
        didSet { persist() }
    }

    /// 今日任务清单
    @Published var tasks: [FocusTask] = [] {
        didSet { persist() }
    }

    /// 专注时长（分钟），范围 15...60
    @Published var focusDurationMinutes: Double = 25 {
        didSet {
            if !isTimerRunning && phase == .focus {
                secondsRemaining = totalSeconds
            }
            persist()
        }
    }

    /// 休息时长（分钟），范围 5...15
    @Published var restDurationMinutes: Double = 5 {
        didSet {
            if !isTimerRunning && phase == .rest {
                secondsRemaining = totalSeconds
            }
            persist()
        }
    }

    @Published var autoStartRest: Bool = true {
        didSet { persist() }
    }

    /// 是否同步到灵动岛 / 锁屏实时活动
    @Published var liveActivityEnabled: Bool = true {
        didSet {
            if !liveActivityEnabled {
                liveActivity.end()
            } else if isTimerRunning {
                startLiveActivity()
            }
            persist()
        }
    }

    /// 本模块独占的灵动岛控制器
    let liveActivity = LiveActivityController()

    private var isRestoring = true

    init() {
        super.init(moduleID: .focus)
        if let stored = ModuleDataStore.load(FocusBackup.self, module: .focus) {
            self.tasks = stored.tasks
            self.completedSessions = max(0, stored.completedSessions)
            self.dailyFocus = stored.dailyFocus
            self.focusDurationMinutes = clamp(stored.focusDurationMinutes, lower: 15, upper: 60)
            self.restDurationMinutes = clamp(stored.restDurationMinutes, lower: 5, upper: 15)
            self.autoStartRest = stored.autoStartRest
            self.liveActivityEnabled = stored.liveActivityEnabled
            self.secondsRemaining = Int(clamp(stored.focusDurationMinutes, lower: 15, upper: 60) * 60)
        }
        isRestoring = false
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

    /// 今日已专注分钟数
    var focusMinutesToday: Int {
        dailyFocus[Self.dayKey(Date())] ?? 0
    }

    /// 累计专注分钟数
    var totalFocusMinutes: Int {
        dailyFocus.values.reduce(0, +)
    }

    /// 近 7 天专注时长（分钟）与星期标签，最早的一天在前
    var weeklyFocus: (values: [Double], labels: [String]) {
        let calendar = Calendar.current
        let symbols = ["日", "一", "二", "三", "四", "五", "六"]
        var values: [Double] = []
        var labels: [String] = []
        for offset in (0..<7).reversed() {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: Date()) else { continue }
            values.append(Double(dailyFocus[Self.dayKey(date)] ?? 0))
            let weekday = calendar.component(.weekday, from: date)
            labels.append(symbols[max(0, min(6, weekday - 1))])
        }
        return (values: values, labels: labels)
    }

    /// 进行中（未完成）的任务：置顶优先，保持添加顺序
    var pendingTasks: [FocusTask] {
        sorted(tasks.filter { !$0.isDone })
    }

    /// 已完成的任务：置顶优先，保持添加顺序
    var doneTasks: [FocusTask] {
        sorted(tasks.filter { $0.isDone })
    }

    var todayGoalProgress: Double {
        min(1, Double(focusMinutesToday) / 180.0)
    }

    /// 根据真实数据生成的专注洞察
    var lastInsight: String {
        if tasks.isEmpty && focusMinutesToday == 0 && completedSessions == 0 {
            return "还没有专注记录。添加一个任务或开始第一次专注，这里会根据你的真实数据生成洞察。"
        }
        if focusMinutesToday == 0 {
            return "今天还没有开始专注，选一个任务开始第一个番茄吧。"
        }
        let remaining = max(0, 180 - focusMinutesToday)
        if remaining == 0 {
            return "今日已专注 \(focusMinutesToday) 分钟，目标达成，保持这个节奏。"
        }
        if pendingTasks.isEmpty {
            return "今日已专注 \(focusMinutesToday) 分钟，再专注 \(remaining) 分钟即可达成今日目标。"
        }
        return "今日已专注 \(focusMinutesToday) 分钟，距 180 分钟目标还差 \(remaining) 分钟；还有 \(pendingTasks.count) 项待完成任务。"
    }

    private func sorted(_ list: [FocusTask]) -> [FocusTask] {
        list.enumerated()
            .sorted { lhs, rhs in
                if lhs.element.isPinned != rhs.element.isPinned { return lhs.element.isPinned }
                return lhs.offset < rhs.offset
            }
            .map { $0.element }
    }

    // MARK: - 生命周期

    override func configure() {
        // 1) 每秒推进番茄钟
        let timer = makeTimer(every: 1.0) { [weak self] in
            self?.tick()
        }
        register(timer: timer)

        // 2) 常驻异步任务：定期清理过旧的每日专注记录
        let cleanupTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 12_000_000_000)
                guard !Task.isCancelled, let self else { break }
                self.pruneOldFocusDays()
            }
        }
        register(task: cleanupTask)

        // 3) 通知监听：进入后台时保存数据并更新实时活动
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
                let key = Self.dayKey(Date())
                dailyFocus[key, default: 0] += 1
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

    private func pruneOldFocusDays() {
        guard dailyFocus.count > 60 else { return }
        let formatter = Self.dayFormatter()
        let calendar = Calendar.current
        guard let cutoff = calendar.date(byAdding: .day, value: -60, to: Date()) else { return }
        let kept = dailyFocus.filter { key, _ in
            guard let date = formatter.date(from: key) else { return false }
            return date >= cutoff
        }
        if kept.count != dailyFocus.count {
            dailyFocus = kept
        }
    }

    private func handleEnterBackground() {
        persist()
        if isTimerRunning && liveActivityEnabled {
            updateLiveActivity()
        }
    }

    // MARK: - 持久化与备份

    private func makeBackupPayload() -> FocusBackup {
        FocusBackup(
            tasks: tasks,
            completedSessions: completedSessions,
            dailyFocus: dailyFocus,
            focusDurationMinutes: focusDurationMinutes,
            restDurationMinutes: restDurationMinutes,
            autoStartRest: autoStartRest,
            liveActivityEnabled: liveActivityEnabled
        )
    }

    private func persist() {
        guard !isRestoring else { return }
        ModuleDataStore.save(makeBackupPayload(), module: .focus)
    }

    /// 生成导出用的备份数据
    func makeBackupData() throws -> Data {
        try DataBackup.encode(module: .focus, payload: makeBackupPayload())
    }

    /// 从备份数据恢复（覆盖当前全部专注数据）
    func restoreBackup(_ data: Data) throws {
        let payload = try DataBackup.decode(FocusBackup.self, module: .focus, from: data)
        isRestoring = true
        tasks = payload.tasks
        completedSessions = max(0, payload.completedSessions)
        dailyFocus = payload.dailyFocus
        focusDurationMinutes = clamp(payload.focusDurationMinutes, lower: 15, upper: 60)
        restDurationMinutes = clamp(payload.restDurationMinutes, lower: 5, upper: 15)
        autoStartRest = payload.autoStartRest
        liveActivityEnabled = payload.liveActivityEnabled
        isRestoring = false
        if !isTimerRunning {
            secondsRemaining = totalSeconds
        }
        persist()
    }

    // MARK: - 计时控制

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

    func updateTask(_ task: FocusTask) {
        guard let index = tasks.firstIndex(where: { $0.id == task.id }) else { return }
        tasks[index] = task
        Haptics.impact(.light)
    }

    func toggleTask(_ task: FocusTask) {
        guard let index = tasks.firstIndex(where: { $0.id == task.id }) else { return }
        tasks[index].isDone.toggle()
        Haptics.selection()
    }

    func toggleTaskPin(_ task: FocusTask) {
        guard let index = tasks.firstIndex(where: { $0.id == task.id }) else { return }
        tasks[index].isPinned.toggle()
        Haptics.selection()
    }

    func deleteTask(_ task: FocusTask) {
        tasks.removeAll { $0.id == task.id }
        Haptics.impact(.soft)
    }

    // MARK: - 日期工具

    static func dayKey(_ date: Date) -> String {
        dayFormatter().string(from: date)
    }

    private static func dayFormatter() -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }
}
