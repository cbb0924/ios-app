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

    // MARK: - 提醒设置（本地通知）

    /// 是否在专注 / 休息结束时弹一条本地通知
    @Published var notifyPhaseEnd: Bool = true {
        didSet {
            guard !isRestoring else { return }
            defaults.set(notifyPhaseEnd, forKey: ReminderKeys.notifyPhaseEnd)
            guard isTimerRunning else { return }
            if notifyPhaseEnd {
                schedulePhaseEndNotification()
            } else {
                NotificationService.cancelPhaseEnd()
            }
        }
    }

    /// 是否开启每日固定时间提醒
    @Published var dailyReminderEnabled: Bool = false {
        didSet {
            guard !isRestoring else { return }
            defaults.set(dailyReminderEnabled, forKey: ReminderKeys.dailyEnabled)
            syncDailyReminder(requestPermission: true)
        }
    }

    /// 每日提醒的小时（0...23），用户可自由调整，不写死
    @Published var dailyReminderHour: Int = 12 {
        didSet {
            guard !isRestoring else { return }
            defaults.set(dailyReminderHour, forKey: ReminderKeys.dailyHour)
            syncDailyReminder(requestPermission: dailyReminderEnabled)
        }
    }

    /// 每日提醒的分钟（0...59），用户可自由调整，不写死
    @Published var dailyReminderMinute: Int = 0 {
        didSet {
            guard !isRestoring else { return }
            defaults.set(dailyReminderMinute, forKey: ReminderKeys.dailyMinute)
            syncDailyReminder(requestPermission: dailyReminderEnabled)
        }
    }

    /// 提醒设置的存储键（存 UserDefaults，不写进模块备份，避免改动既有备份结构）
    private enum ReminderKeys {
        static let notifyPhaseEnd = "aurora.focus.notify.phaseEnd"
        static let dailyEnabled = "aurora.focus.dailyReminder.enabled"
        static let dailyHour = "aurora.focus.dailyReminder.hour"
        static let dailyMinute = "aurora.focus.dailyReminder.minute"
    }

    /// 本轮计时的截止时间：剩余时长完全由它推算，App 从后台恢复时会自动对齐
    private var timerEndDate: Date?
    /// 尚未累计进每日统计的专注秒数（满 60 秒记 1 分钟）
    private var pendingFocusSeconds = 0
    private let defaults = UserDefaults.standard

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
        // 恢复提醒设置（未设置过时：计时结束通知默认开启、每日提醒默认关闭、时间默认 12:00）
        if defaults.object(forKey: ReminderKeys.notifyPhaseEnd) != nil {
            self.notifyPhaseEnd = defaults.bool(forKey: ReminderKeys.notifyPhaseEnd)
        }
        self.dailyReminderEnabled = defaults.bool(forKey: ReminderKeys.dailyEnabled)
        if let hour = defaults.object(forKey: ReminderKeys.dailyHour) as? Int {
            self.dailyReminderHour = min(23, max(0, hour))
        }
        if let minute = defaults.object(forKey: ReminderKeys.dailyMinute) as? Int {
            self.dailyReminderMinute = min(59, max(0, minute))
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

        // 4) 恢复每日提醒：已授权的用户重新登记一次（不弹权限框，避免启动时打扰）
        syncDailyReminder(requestPermission: false)
    }

    override func teardown() -> Int {
        // 离开模块后计时器会停止，同时撤掉还没触发的「计时结束」提醒，避免误提醒
        NotificationService.cancelPhaseEnd()
        // 结束本模块发起的灵动岛活动
        return liveActivity.endImmediately() ? 1 : 0
    }

    // MARK: - 计时逻辑

    /// 每秒推进：剩余秒数按「截止时间」计算，App 挂起再回来会立刻对齐真实剩余时间。
    /// 因为灵动岛 / 锁屏上的倒计时已交给系统托管，这里不再每秒更新实时活动，更省电。
    private func tick() {
        guard isTimerRunning, let end = timerEndDate else { return }
        let remaining = max(0, Int(ceil(end.timeIntervalSinceNow)))
        guard remaining != secondsRemaining else { return }
        let elapsed = max(0, secondsRemaining - remaining)
        secondsRemaining = remaining
        if phase == .focus, elapsed > 0 {
            creditFocusSeconds(elapsed)
        }
        if remaining <= 0 {
            completePhase()
        }
    }

    /// 按实际经过的秒数累计专注时间，满 60 秒记入 1 分钟
    private func creditFocusSeconds(_ seconds: Int) {
        pendingFocusSeconds += seconds
        let minutes = pendingFocusSeconds / 60
        guard minutes > 0 else { return }
        pendingFocusSeconds %= 60
        let key = Self.dayKey(Date())
        dailyFocus[key, default: 0] += minutes
    }

    private func completePhase() {
        NotificationService.cancelPhaseEnd()
        if phase == .focus {
            completedSessions += 1
            Haptics.notify(.success)
            if autoStartRest {
                phase = .rest
                secondsRemaining = totalSeconds
                isTimerRunning = true
                beginCountdown()
                if liveActivityEnabled {
                    liveActivity.end()
                    startLiveActivity()
                }
            } else {
                phase = .rest
                isTimerRunning = false
                timerEndDate = nil
                secondsRemaining = totalSeconds
                liveActivity.end()
            }
        } else {
            Haptics.notify(.success)
            phase = .focus
            isTimerRunning = false
            timerEndDate = nil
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
        // 倒计时已交给系统托管（计时文本 + 进度条 + 本地通知），进后台只需保存数据
        persist()
    }

    // MARK: - 提醒

    /// 记录本轮截止时间，并按用户当前设置的剩余时长预约「结束提醒」
    private func beginCountdown() {
        let end = Date().addingTimeInterval(TimeInterval(max(1, secondsRemaining)))
        timerEndDate = end
        schedulePhaseEndNotification()
    }

    /// 按当前阶段预约计时结束的本地通知（触发时间来自实际剩余时长，不是写死的分钟数）
    private func schedulePhaseEndNotification() {
        guard notifyPhaseEnd, let end = timerEndDate else { return }
        if phase == .focus {
            NotificationService.schedulePhaseEnd(
                at: end,
                title: "专注完成",
                body: "这一轮专注结束啦，起来休息一下吧。"
            )
        } else {
            NotificationService.schedulePhaseEnd(
                at: end,
                title: "休息结束",
                body: "休息时间到，开始下一轮专注吧。"
            )
        }
    }

    /// 同步每日提醒：开关关闭就取消；打开则按用户设置的时间登记每天的重复提醒
    private func syncDailyReminder(requestPermission: Bool) {
        guard dailyReminderEnabled else {
            NotificationService.cancelDaily()
            return
        }
        NotificationService.scheduleDaily(
            hour: dailyReminderHour,
            minute: dailyReminderMinute,
            title: "小笼包 · 每日专注提醒",
            body: "今天也来专注一会儿吧，保持属于你的节奏。",
            requestPermission: requestPermission
        )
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
            beginCountdown()
            Haptics.impact(.light)
            if liveActivityEnabled {
                startLiveActivity()
            }
        } else {
            timerEndDate = nil
            NotificationService.cancelPhaseEnd()
            Haptics.impact(.soft)
            liveActivity.end()
        }
    }

    func resetTimer() {
        isTimerRunning = false
        timerEndDate = nil
        NotificationService.cancelPhaseEnd()
        secondsRemaining = totalSeconds
        liveActivity.end()
        Haptics.impact(.soft)
    }

    /// 跳过当前阶段
    func skipPhase() {
        phase = phase == .focus ? .rest : .focus
        isTimerRunning = false
        timerEndDate = nil
        NotificationService.cancelPhaseEnd()
        secondsRemaining = totalSeconds
        liveActivity.end()
        Haptics.impact(.light)
    }

    // MARK: - 灵动岛

    private func startLiveActivity() {
        // 倒计时起止时间交给系统托管：App 挂起后灵动岛 / 锁屏仍会继续走字
        let start = timerEndDate.map { $0.addingTimeInterval(-TimeInterval(totalSeconds)) }
        liveActivity.start(
            module: .focus,
            title: phase == .focus ? "专注进行中" : "休息一下",
            subtitle: phase == .focus ? "保持心流，远离干扰" : "放松片刻，准备下一轮",
            valueText: remainingText,
            unit: "剩余",
            progress: progress,
            symbol: phase.symbol,
            countdownStart: start,
            countdownEnd: timerEndDate
        )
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
