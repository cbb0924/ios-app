import Combine
import SwiftUI
import UIKit

/// 训练课程模型
struct PulseWorkout: Identifiable, Hashable {
    let id: String
    let name: String
    let symbol: String
    let minutes: Int
    let kcal: Int
    let level: String
    let detail: String

    /// 训练步骤（根据总时长动态生成）
    var steps: [String] {
        [
            "热身激活 · 3 分钟",
            "核心训练 · \(max(5, minutes - 8)) 分钟",
            "强度冲刺 · 3 分钟",
            "放松拉伸 · 2 分钟"
        ]
    }

    static let samples: [PulseWorkout] = [
        PulseWorkout(id: "hiit", name: "燃脂 HIIT", symbol: "flame.fill", minutes: 18, kcal: 240, level: "高强度", detail: "4 组循环 · 每组 40 秒全力输出"),
        PulseWorkout(id: "run", name: "城市夜跑", symbol: "figure.run", minutes: 32, kcal: 310, level: "中强度", detail: "配速 5'40\" · 约 5.2 公里"),
        PulseWorkout(id: "yoga", name: "舒缓瑜伽", symbol: "figure.mind.and.body", minutes: 25, kcal: 110, level: "低强度", detail: "呼吸引导 · 全身拉伸放松"),
        PulseWorkout(id: "ride", name: "动感单车", symbol: "figure.outdoor.cycle", minutes: 28, kcal: 280, level: "中强度", detail: "间歇冲刺 · 6 段阻力变化")
    ]
}

/// 律动模块运行时。
///
/// 负责模拟实时心率、运动圆环、训练计时与灵动岛实时活动。
/// 心率计时器、恢复建议异步任务与通知监听都会在模块关闭时被终止。
@MainActor
final class PulseRuntime: BaseModuleRuntime {

    // MARK: - 已发布状态

    @Published var heartRate: Int = 72
    @Published var samples: [Double] = [66, 68, 71, 69, 73, 75, 72, 70, 74, 77, 75, 72, 71, 73, 76, 74, 72, 70, 69, 72, 75, 78, 76, 73, 71, 72, 74, 76, 73, 71]
    @Published var restingHeartRate: Int = 58
    @Published var steps: Int = 6842
    @Published var activeCalories: Int = 386
    @Published var standHours: Int = 7
    @Published var moveGoal: Double = 0.62
    @Published var exerciseGoal: Double = 0.48
    @Published var standGoal: Double = 0.58

    /// 目标心率区间上限
    @Published var targetHeartRate: Double = 148
    @Published var recoveryTip: String = "训练后 5 分钟心率回落至 100 以下，恢复状况良好"

    /// 是否同步到灵动岛
    @Published var liveActivityEnabled: Bool = true {
        didSet {
            if !liveActivityEnabled {
                liveActivity.end()
            } else if let workout = activeWorkout {
                startWorkoutActivity(workout)
            }
        }
    }

    @Published var activeWorkout: PulseWorkout?
    @Published var workoutElapsed: Int = 0
    @Published var workoutProgress: Double = 0

    /// 训练完成提示（模块根视图监听并弹出 Toast 后清空）
    @Published var completionMessage: String?

    let liveActivity = LiveActivityController()

    private var tickCounter = 0

    init() {
        super.init(moduleID: .pulse)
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

    /// 当前心率所处区间描述
    var heartZoneText: String {
        switch heartRate {
        case ..<65: return "静息区间"
        case 65..<100: return "日常活动"
        case 100..<140: return "燃脂区间"
        default: return "心肺强化"
        }
    }

    // MARK: - 生命周期

    override func configure() {
        // 1) 心率采样计时器
        let timer = makeTimer(every: 1.0) { [weak self] in
            self?.tick()
        }
        register(timer: timer)

        // 2) 常驻异步任务：每 20 秒更新一次恢复建议
        let tipTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 20_000_000_000)
                guard !Task.isCancelled, let self else { break }
                self.refreshRecoveryTip()
            }
        }
        register(task: tipTask)

        // 3) 通知监听：进入后台时结束纯心率灵动岛活动，节省电量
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

        // 训练进行中：推进计时、步数与热量
        workoutElapsed += 1
        workoutProgress = min(1, Double(workoutElapsed) / Double(workout.minutes * 60))
        steps += 2
        activeCalories += 1
        moveGoal = min(1, moveGoal + 0.0006)
        exerciseGoal = min(1, exerciseGoal + 0.0007)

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

    private func refreshRecoveryTip() {
        let pool = [
            "训练后 5 分钟心率回落至 100 以下，恢复状况良好",
            "今日静息心率略低于平均值，身体状态不错",
            "连续 3 天完成训练目标，保持节奏",
            "建议在训练前后各补充 300ml 水分"
        ]
        if let next = pool.randomElement(), next != recoveryTip {
            recoveryTip = next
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
}
