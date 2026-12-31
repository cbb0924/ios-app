import Combine
import SwiftUI
import UIKit

/// 训练课程模型（完全由用户自己定义）
struct PulseWorkout: Identifiable, Hashable, Codable {
    let id: String
    var name: String
    var symbol: String
    var minutes: Int
    var kcal: Int
    var level: String
    var detail: String
    var isPinned: Bool

    init(
        id: String = UUID().uuidString,
        name: String,
        symbol: String = "figure.run",
        minutes: Int = 20,
        kcal: Int = 150,
        level: String = "中强度",
        detail: String = "",
        isPinned: Bool = false
    ) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.minutes = minutes
        self.kcal = kcal
        self.level = level
        self.detail = detail
        self.isPinned = isPinned
    }

    /// 训练步骤（根据总时长动态生成）
    var steps: [String] {
        if minutes <= 12 {
            return [
                "热身激活 · 2 分钟",
                "核心训练 · \(max(1, minutes - 4)) 分钟",
                "放松拉伸 · 2 分钟"
            ]
        }
        return [
            "热身激活 · 3 分钟",
            "核心训练 · \(max(5, minutes - 8)) 分钟",
            "强度冲刺 · 3 分钟",
            "放松拉伸 · 2 分钟"
        ]
    }

    /// 课程图标候选
    static let symbolOptions: [String] = [
        "figure.run",
        "flame.fill",
        "figure.mind.and.body",
        "figure.outdoor.cycle",
        "dumbbell.fill",
        "figure.cooldown",
        "figure.strengthtraining.traditional",
        "heart.fill"
    ]

    /// 强度候选
    static let levelOptions: [String] = ["低强度", "中强度", "高强度"]
}

/// 训练完成记录
struct PulseRecord: Identifiable, Hashable, Codable {
    let id: UUID
    var workoutName: String
    var minutes: Int
    var kcal: Int
    var date: Date

    init(id: UUID = UUID(), workoutName: String, minutes: Int, kcal: Int, date: Date = Date()) {
        self.id = id
        self.workoutName = workoutName
        self.minutes = minutes
        self.kcal = kcal
        self.date = date
    }
}

/// 律动模块备份载荷
struct PulseBackup: Codable {
    var workouts: [PulseWorkout] = []
    var records: [PulseRecord] = []
    var targetHeartRate: Double = 148
    var liveActivityEnabled: Bool = true
}

/// 律动模块运行时。
///
/// 负责实时心率模拟、运动统计、训练计时与灵动岛实时活动。
/// 训练课程与训练记录全部由用户自定义，实时保存到本机；
/// 今日消耗 / 训练时长 / 次数都由真实的训练完成记录汇总而来。
/// 心率计时器与通知监听都会在模块关闭时被终止。
@MainActor
final class PulseRuntime: BaseModuleRuntime {

    // MARK: - 已发布状态

    /// 实时心率（模拟传感器读数）
    @Published var heartRate: Int = 72
    @Published var samples: [Double] = []

    /// 目标心率区间上限
    @Published var targetHeartRate: Double = 148 {
        didSet { persist() }
    }

    /// 用户自定义的训练课程
    @Published var workouts: [PulseWorkout] = [] {
        didSet { persist() }
    }

    /// 已完成训练记录
    @Published var records: [PulseRecord] = [] {
        didSet { persist() }
    }

    /// 是否同步到灵动岛
    @Published var liveActivityEnabled: Bool = true {
        didSet {
            if !liveActivityEnabled {
                liveActivity.end()
            } else if let workout = activeWorkout {
                startWorkoutActivity(workout)
            }
            persist()
        }
    }

    @Published var activeWorkout: PulseWorkout?
    @Published var workoutElapsed: Int = 0
    @Published var workoutProgress: Double = 0

    /// 训练完成提示（模块根视图监听并弹出 Toast 后清空）
    @Published var completionMessage: String?

    let liveActivity = LiveActivityController()

    private var tickCounter = 0
    private var isRestoring = true

    init() {
        super.init(moduleID: .pulse)
        if let stored = ModuleDataStore.load(PulseBackup.self, module: .pulse) {
            self.workouts = stored.workouts
            self.records = stored.records
            self.targetHeartRate = clamp(stored.targetHeartRate, lower: 110, upper: 170)
            self.liveActivityEnabled = stored.liveActivityEnabled
        }
        isRestoring = false
    }

    // MARK: - 计算属性

    var elapsedText: String {
        let seconds = max(0, workoutElapsed)
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    var remainingWorkoutText: String {
        guard let workout = activeWorkout else { return "00:00" }
        let remain = max(0, workout.minutes * 60 - workoutElapsed)
        return String(format: "%02d:%02d", remain / 60, remain % 60)
    }

    var averageHeartRate: Int {
        let recent = samples.suffix(10)
        guard !recent.isEmpty else { return heartRate }
        return Int(recent.reduce(0, +) / Double(recent.count))
    }

    /// 静息心率（取最近采样中的最低值）
    var restingHeartRate: Int {
        let recent = samples.suffix(30)
        guard let lowest = recent.min() else { return heartRate }
        return Int(lowest.rounded())
    }

    /// 当前心率所处区间描述
    var heartZoneText: String {
        switch heartRate {
        case ..<65: return "静息区间"
        case 65..<100: return "日常活动"
        case 100..<140: return "燃脂区间"
        default: return "心肺强化"
        }
    }

    /// 排序后的训练课程（置顶优先，其余保持添加顺序）
    var sortedWorkouts: [PulseWorkout] {
        workouts.enumerated()
            .sorted { lhs, rhs in
                if lhs.element.isPinned != rhs.element.isPinned { return lhs.element.isPinned }
                return lhs.offset < rhs.offset
            }
            .map { $0.element }
    }

    // MARK: - 今日统计（全部来自真实训练完成记录）

    var todayRecords: [PulseRecord] {
        records.filter { Calendar.current.isDateInToday($0.date) }
    }

    var todayCalories: Int {
        todayRecords.reduce(0) { $0 + $1.kcal }
    }

    var todayMinutes: Int {
        todayRecords.reduce(0) { $0 + $1.minutes }
    }

    var todaySessions: Int {
        todayRecords.count
    }

    var totalCalories: Int {
        records.reduce(0) { $0 + $1.kcal }
    }

    var totalMinutes: Int {
        records.reduce(0) { $0 + $1.minutes }
    }

    /// 活动圆环：消耗目标 500 千卡
    var moveGoal: Double {
        min(1, Double(todayCalories) / 500)
    }

    /// 训练圆环：每日 60 分钟
    var exerciseGoal: Double {
        min(1, Double(todayMinutes) / 60)
    }

    /// 站立 / 次数圆环：每日 3 次训练
    var standGoal: Double {
        min(1, Double(todaySessions) / 3)
    }

    /// 根据真实训练数据生成的恢复建议
    var recoveryTip: String {
        if todaySessions == 0 {
            if workouts.isEmpty {
                return "还没有训练课程。添加一套自定义课程，开始你的第一次训练吧。"
            }
            return "今天还没有训练记录，选择一套课程开始训练吧。"
        }
        if todayMinutes < 30 {
            return "今日已完成 \(todaySessions) 次训练、共 \(todayMinutes) 分钟，可以再增加一点活动量。"
        }
        if todayMinutes < 60 {
            return "今日已完成 \(todaySessions) 次训练、共 \(todayMinutes) 分钟，消耗 \(todayCalories) 千卡，保持节奏。"
        }
        return "今日已训练 \(todayMinutes) 分钟，消耗 \(todayCalories) 千卡，注意补水和拉伸放松。"
    }

    // MARK: - 生命周期

    override func configure() {
        // 1) 心率采样计时器
        let timer = makeTimer(every: 1.0) { [weak self] in
            self?.tick()
        }
        register(timer: timer)

        // 2) 通知监听：进入后台时结束纯心率灵动岛活动，节省电量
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
        return liveActivity.endImmediately() ? 1 : 0
    }

    // MARK: - 实时数据模拟

    private func tick() {
        tickCounter += 1

        // 心率随机游走：训练中整体偏高
        let drift = Int.random(in: -3...4) + (activeWorkout != nil ? 6 : 0)
        heartRate = min(176, max(54, heartRate + drift))
        samples.append(Double(heartRate))
        if samples.count > 60 {
            samples.removeFirst(samples.count - 60)
        }

        guard let workout = activeWorkout else {
            // 非训练状态：每 2 秒同步一次纯心率灵动岛
            if liveActivity.isActive, tickCounter % 2 == 0 {
                liveActivity.update(
                    valueText: "\(heartRate)",
                    subtitle: "心率区间 · \(heartZoneText)",
                    progress: min(1, Double(heartRate) / 180),
                    unit: "BPM"
                )
            }
            return
        }

        // 训练进行中：推进计时与进度
        workoutElapsed += 1
        workoutProgress = min(1, Double(workoutElapsed) / Double(max(1, workout.minutes * 60)))

        if workoutElapsed % 4 == 0 {
            liveActivity.update(
                valueText: elapsedText,
                subtitle: "心率 \(heartRate) BPM · \(workout.level)",
                progress: workoutProgress,
                unit: "已用时"
            )
        }

        if workoutElapsed >= workout.minutes * 60 {
            finishWorkout(workout)
        }
    }

    private func handleEnterBackground() {
        // 训练中的活动保留（用户可能在锁屏查看），纯心率展示则主动结束以省电
        if activeWorkout == nil, liveActivity.isActive {
            liveActivity.end()
        }
    }

    // MARK: - 训练控制

    func startWorkout(_ workout: PulseWorkout) {
        activeWorkout = workout
        workoutElapsed = 0
        workoutProgress = 0
        Haptics.impact(.medium)
        if liveActivityEnabled {
            startWorkoutActivity(workout)
        }
    }

    func stopWorkout() {
        guard activeWorkout != nil else { return }
        activeWorkout = nil
        workoutElapsed = 0
        workoutProgress = 0
        liveActivity.end()
        Haptics.impact(.light)
    }

    private func finishWorkout(_ workout: PulseWorkout) {
        let record = PulseRecord(
            workoutName: workout.name,
            minutes: max(1, workout.minutes),
            kcal: max(0, workout.kcal)
        )
        records.insert(record, at: 0)
        completionMessage = "「\(workout.name)」训练完成，已记录到今日活动"
        activeWorkout = nil
        workoutElapsed = 0
        workoutProgress = 0
        liveActivity.end()
        Haptics.notify(.success)
    }

    // MARK: - 灵动岛

    private func startWorkoutActivity(_ workout: PulseWorkout) {
        liveActivity.end()
        liveActivity.start(
            module: .pulse,
            title: workout.name,
            subtitle: "训练进行中 · 心率 \(heartRate) BPM",
            valueText: elapsedText,
            unit: "已用时",
            progress: workoutProgress,
            symbol: workout.symbol
        )
    }

    /// 展开 / 结束纯心率实时活动
    func toggleHeartActivity() {
        guard liveActivityEnabled else { return }
        Haptics.impact(.light)
        if liveActivity.isActive {
            liveActivity.end()
        } else {
            liveActivity.start(
                module: .pulse,
                title: "实时心率",
                subtitle: "静息 \(restingHeartRate) BPM · 目标 \(Int(targetHeartRate)) BPM",
                valueText: "\(heartRate)",
                unit: "BPM",
                progress: min(1, Double(heartRate) / 180),
                symbol: "heart.fill"
            )
        }
    }

    // MARK: - 课程操作

    func addWorkout(name: String, symbol: String, minutes: Int, kcal: Int, level: String, detail: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let workout = PulseWorkout(
            name: trimmed,
            symbol: symbol,
            minutes: max(1, minutes),
            kcal: max(0, kcal),
            level: level,
            detail: detail
        )
        workouts.insert(workout, at: 0)
        Haptics.impact(.light)
    }

    func updateWorkout(_ workout: PulseWorkout) {
        guard let index = workouts.firstIndex(where: { $0.id == workout.id }) else { return }
        workouts[index] = workout
        if activeWorkout?.id == workout.id {
            activeWorkout = workout
        }
        Haptics.impact(.light)
    }

    func toggleWorkoutPin(_ workout: PulseWorkout) {
        guard let index = workouts.firstIndex(where: { $0.id == workout.id }) else { return }
        workouts[index].isPinned.toggle()
        Haptics.selection()
    }

    func deleteWorkout(_ workout: PulseWorkout) {
        if activeWorkout?.id == workout.id {
            stopWorkout()
        }
        workouts.removeAll { $0.id == workout.id }
        Haptics.impact(.soft)
    }

    // MARK: - 持久化与备份

    private func makeBackupPayload() -> PulseBackup {
        PulseBackup(
            workouts: workouts,
            records: records,
            targetHeartRate: targetHeartRate,
            liveActivityEnabled: liveActivityEnabled
        )
    }

    private func persist() {
        guard !isRestoring else { return }
        ModuleDataStore.save(makeBackupPayload(), module: .pulse)
    }

    /// 生成导出用的备份数据
    func makeBackupData() throws -> Data {
        try DataBackup.encode(module: .pulse, payload: makeBackupPayload())
    }

    /// 从备份数据恢复（覆盖当前全部律动数据）
    func restoreBackup(_ data: Data) throws {
        let payload = try DataBackup.decode(PulseBackup.self, module: .pulse, from: data)
        isRestoring = true
        workouts = payload.workouts
        records = payload.records
        targetHeartRate = clamp(payload.targetHeartRate, lower: 110, upper: 170)
        liveActivityEnabled = payload.liveActivityEnabled
        isRestoring = false
        persist()
    }
}
