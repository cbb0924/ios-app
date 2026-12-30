import Combine
import SwiftUI
import UIKit

/// 账本分类
enum VaultCategory: String, CaseIterable, Identifiable, Hashable {
    case food
    case transport
    case shopping
    case home
    case fun
    case salary
    case invest
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .food: return "餐饮"
        case .transport: return "交通"
        case .shopping: return "购物"
        case .home: return "居家"
        case .fun: return "娱乐"
        case .salary: return "工资"
        case .invest: return "理财"
        case .other: return "其他"
        }
    }

    var symbol: String {
        switch self {
        case .food: return "fork.knife"
        case .transport: return "tram.fill"
        case .shopping: return "bag.fill"
        case .home: return "house.fill"
        case .fun: return "gamecontroller.fill"
        case .salary: return "yensign.circle.fill"
        case .invest: return "chart.line.uptrend.xyaxis"
        case .other: return "ellipsis.circle.fill"
        }
    }

    /// 分类标识色
    var tintHex: UInt32 {
        switch self {
        case .food: return 0xD9772B
        case .transport: return 0x3B82C4
        case .shopping: return 0xB05AA6
        case .home: return 0x4C8A62
        case .fun: return 0xD65C7A
        case .salary: return 0x1E7A55
        case .invest: return 0xAA7A2F
        case .other: return 0x8A8578
        }
    }
}

/// 账单记录模型
struct VaultTransaction: Identifiable, Hashable {
    let id: UUID
    var title: String
    var category: VaultCategory
    var amount: Double
    var isIncome: Bool
    var date: Date

    init(
        id: UUID = UUID(),
        title: String,
        category: VaultCategory,
        amount: Double,
        isIncome: Bool = false,
        date: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.category = category
        self.amount = amount
        self.isIncome = isIncome
        self.date = date
    }

    static var samples: [VaultTransaction] {
        let now = Date()
        return [
            VaultTransaction(title: "午餐 · 沙拉轻食", category: .food, amount: 38, date: now.addingTimeInterval(-3600 * 2)),
            VaultTransaction(title: "地铁通勤", category: .transport, amount: 6, date: now.addingTimeInterval(-3600 * 5)),
            VaultTransaction(title: "八月工资", category: .salary, amount: 18500, isIncome: true, date: now.addingTimeInterval(-3600 * 26)),
            VaultTransaction(title: "周末采购", category: .shopping, amount: 268.5, date: now.addingTimeInterval(-3600 * 30)),
            VaultTransaction(title: "电影票 ×2", category: .fun, amount: 96, date: now.addingTimeInterval(-3600 * 49)),
            VaultTransaction(title: "基金定投", category: .invest, amount: 2000, date: now.addingTimeInterval(-3600 * 52)),
            VaultTransaction(title: "水电燃气", category: .home, amount: 186.2, date: now.addingTimeInterval(-3600 * 74)),
            VaultTransaction(title: "咖啡续命", category: .food, amount: 28, date: now.addingTimeInterval(-3600 * 78))
        ]
    }
}

/// 账户模型
struct VaultAccount: Identifiable, Hashable {
    let id: String
    let name: String
    let subtitle: String
    let balance: Double
    let symbol: String
    let colorHex: UInt32
    let secondaryHex: UInt32

    static let samples: [VaultAccount] = [
        VaultAccount(id: "debit", name: "储蓄卡", subtitle: "尾号 8848", balance: 86240.5, symbol: "creditcard.fill", colorHex: 0x123B2E, secondaryHex: 0x1E5C46),
        VaultAccount(id: "wallet", name: "电子钱包", subtitle: "日常消费", balance: 3268.2, symbol: "wallet.pass.fill", colorHex: 0x7A5A22, secondaryHex: 0xB08A3E),
        VaultAccount(id: "invest", name: "理财账户", subtitle: "稳健组合", balance: 42150, symbol: "chart.pie.fill", colorHex: 0x2A3A5C, secondaryHex: 0x44598A)
    ]
}

/// 账本模块运行时。
///
/// 负责账单记录、账户资产、月度预算与同步状态。
/// 定时同步计时器、常驻异步任务与通知监听在模块关闭时全部终止。
@MainActor
final class VaultRuntime: BaseModuleRuntime {

    // MARK: - 已发布状态

    @Published var transactions: [VaultTransaction] = VaultTransaction.samples
    @Published var accounts: [VaultAccount] = VaultAccount.samples

    /// 月度预算
    @Published var monthlyBudget: Double = 8000

    /// 超支提醒
    @Published var budgetAlertEnabled: Bool = true

    /// 账单筛选：0 全部 / 1 支出 / 2 收入
    @Published var filterIndex: Int = 0

    @Published var lastSyncedAt: Date = Date()
    @Published var syncTip: String = "已自动同步全部账户"

    /// 近 6 个月支出（示例数据）
    @Published var monthlySpend: [Double] = [5200, 6100, 4800, 7200, 5600, 6420]

    init() {
        super.init(moduleID: .vault)
    }

    // MARK: - 计算属性

    /// 总资产
    var totalAssets: Double {
        accounts.reduce(0) { $0 + $1.balance }
    }

    /// 本月支出合计
    var monthExpense: Double {
        let calendar = Calendar.current
        return transactions
            .filter { !$0.isIncome && calendar.isDate($0.date, equalTo: Date(), toGranularity: .month) }
            .reduce(0) { $0 + $1.amount }
    }

    /// 本月收入合计
    var monthIncome: Double {
        let calendar = Calendar.current
        return transactions
            .filter { $0.isIncome && calendar.isDate($0.date, equalTo: Date(), toGranularity: .month) }
            .reduce(0) { $0 + $1.amount }
    }

    /// 预算使用比例
    var budgetProgress: Double {
        guard monthlyBudget > 0 else { return 0 }
        return min(1, monthExpense / monthlyBudget)
    }

    /// 是否已超出预算
    var isOverBudget: Bool {
        monthExpense > monthlyBudget
    }

    /// 按筛选条件过滤后的账单
    var filteredTransactions: [VaultTransaction] {
        switch filterIndex {
        case 1: return transactions.filter { !$0.isIncome }
        case 2: return transactions.filter { $0.isIncome }
        default: return transactions
        }
    }

    /// 各分类支出排行（金额从高到低）
    var categoryRanking: [(category: VaultCategory, total: Double)] {
        var bucket: [VaultCategory: Double] = [:]
        for item in transactions where !item.isIncome {
            bucket[item.category, default: 0] += item.amount
        }
        return bucket
            .map { (category: $0.key, total: $0.value) }
            .sorted { $0.total > $1.total }
    }

    // MARK: - 生命周期

    override func configure() {
        // 1) 同步计时器：每 5 秒刷新一次同步时间
        let timer = makeTimer(every: 5.0) { [weak self] in
            self?.lastSyncedAt = Date()
        }
        register(timer: timer)

        // 2) 常驻异步任务：每 25 秒轮换一条理财小贴士
        let tipTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 25_000_000_000)
                guard !Task.isCancelled, let self else { break }
                self.rotateTip()
            }
        }
        register(task: tipTask)

        // 3) 通知监听：进入后台时记录同步时间
        let token = NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.lastSyncedAt = Date()
            }
        }
        register(observer: token)
    }

    override func teardown() -> Int {
        // 账本模块没有实时活动，额外资源为 0
        return 0
    }

    private func rotateTip() {
        let pool = [
            "已自动同步全部账户",
            "本月餐饮支出较上月下降 12%",
            "定投计划运行正常，下次扣款在 15 日",
            "预算剩余充足，可以放心安排周末活动"
        ]
        if let next = pool.randomElement(), next != syncTip {
            syncTip = next
        }
    }

    // MARK: - 操作

    func addTransaction(title: String, category: VaultCategory, amount: Double, isIncome: Bool) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let item = VaultTransaction(
            title: trimmed.isEmpty ? category.title : trimmed,
            category: category,
            amount: amount,
            isIncome: isIncome
        )
        transactions.insert(item, at: 0)
        Haptics.impact(.light)
    }

    func deleteTransaction(_ item: VaultTransaction) {
        transactions.removeAll { $0.id == item.id }
        Haptics.impact(.soft)
    }

    /// 生成分类详情页使用的筛选结果
    func transactions(in category: VaultCategory) -> [VaultTransaction] {
        transactions.filter { $0.category == category }
    }

    /// 分类支出合计
    func total(for category: VaultCategory) -> Double {
        transactions(in: category).filter { !$0.isIncome }.reduce(0) { $0 + $1.amount }
    }

    // MARK: - 格式化

    /// 货币格式化，例如 ¥1,234.50
    func currency(_ value: Double, showSign: Bool = false) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        let number = formatter.string(from: NSNumber(value: abs(value))) ?? String(format: "%.2f", abs(value))
        let sign: String
        if value < 0 {
            sign = "-"
        } else if showSign {
            sign = "+"
        } else {
            sign = ""
        }
        return "\(sign)¥\(number)"
    }

    /// 简短金额（用于卡片与小组件），例如 ¥8.6万 / ¥3,268
    func shortCurrency(_ value: Double) -> String {
        if abs(value) >= 10000 {
            return String(format: "¥%.2f万", value / 10000)
        }
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0
        let number = formatter.string(from: NSNumber(value: abs(value))) ?? String(format: "%.0f", abs(value))
        return "\(value < 0 ? "-" : "")¥\(number)"
    }

    /// 时间显示，例如 "今天 14:20"
    func timeText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = Calendar.current.isDateInToday(date) ? "'今天' HH:mm" : "MM-dd HH:mm"
        return formatter.string(from: date)
    }
}
