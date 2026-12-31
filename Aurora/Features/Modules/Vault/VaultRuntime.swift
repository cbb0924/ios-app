import Combine
import SwiftUI
import UIKit

/// 账本分类
enum VaultCategory: String, CaseIterable, Identifiable, Hashable, Codable {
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

    /// 支出可选分类
    static let expenseCategories: [VaultCategory] = [.food, .transport, .shopping, .home, .fun, .other]

    /// 收入可选分类
    static let incomeCategories: [VaultCategory] = [.salary, .invest, .other]

    /// 按收支类型返回可选分类
    static func options(isIncome: Bool) -> [VaultCategory] {
        isIncome ? incomeCategories : expenseCategories
    }
}

/// 账单记录模型
struct VaultTransaction: Identifiable, Hashable, Codable {
    let id: UUID
    var title: String
    var category: VaultCategory
    var amount: Double
    var isIncome: Bool
    var date: Date
    var isPinned: Bool

    init(
        id: UUID = UUID(),
        title: String,
        category: VaultCategory,
        amount: Double,
        isIncome: Bool = false,
        date: Date = Date(),
        isPinned: Bool = false
    ) {
        self.id = id
        self.title = title
        self.category = category
        self.amount = amount
        self.isIncome = isIncome
        self.date = date
        self.isPinned = isPinned
    }
}

/// 账户模型（完全由用户自己定义）
struct VaultAccount: Identifiable, Hashable, Codable {
    let id: String
    var name: String
    var subtitle: String
    var balance: Double
    var symbol: String
    var colorHex: UInt32
    var secondaryHex: UInt32
    var isPinned: Bool

    init(
        id: String = UUID().uuidString,
        name: String,
        subtitle: String,
        balance: Double,
        symbol: String,
        colorHex: UInt32,
        secondaryHex: UInt32,
        isPinned: Bool = false
    ) {
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.balance = balance
        self.symbol = symbol
        self.colorHex = colorHex
        self.secondaryHex = secondaryHex
        self.isPinned = isPinned
    }

    /// 账户卡片的图标候选
    static let symbolOptions: [String] = [
        "creditcard.fill",
        "wallet.pass.fill",
        "chart.pie.fill",
        "banknote.fill",
        "building.columns.fill",
        "yensign.circle.fill"
    ]

    /// 账户卡片的配色候选（深色 -> 浅色渐变）
    static let colorPresets: [(primary: UInt32, secondary: UInt32)] = [
        (0x123B2E, 0x1E5C46),
        (0x7A5A22, 0xB08A3E),
        (0x2A3A5C, 0x44598A),
        (0x5B3A6B, 0x8A5FA0),
        (0x1F4E5F, 0x3C8196),
        (0x7A3B2E, 0xB05E45)
    ]
}

/// 账本模块备份载荷
struct VaultBackup: Codable {
    var transactions: [VaultTransaction] = []
    var accounts: [VaultAccount] = []
    var monthlyBudget: Double = 8000
    var budgetAlertEnabled: Bool = true
}

/// 账本模块运行时。
///
/// 负责账单记录、账户资产、月度预算与本地数据持久化。
/// 所有数据（账单 / 账户 / 预算）都由用户自己新增和维护，实时保存到本机。
/// 定时器、常驻异步任务与通知监听在模块关闭时全部终止。
@MainActor
final class VaultRuntime: BaseModuleRuntime {

    // MARK: - 已发布状态

    @Published var transactions: [VaultTransaction] = [] {
        didSet { persist() }
    }

    @Published var accounts: [VaultAccount] = [] {
        didSet { persist() }
    }

    /// 月度预算
    @Published var monthlyBudget: Double = 8000 {
        didSet { persist() }
    }

    /// 超支提醒
    @Published var budgetAlertEnabled: Bool = true {
        didSet { persist() }
    }

    /// 账单筛选：0 全部 / 1 支出 / 2 收入
    @Published var filterIndex: Int = 0

    /// 最近一次保存时间
    @Published private(set) var lastSavedAt: Date = Date()

    /// 根据真实账单生成的滚动提示
    @Published private(set) var insightTip: String = "所有数据仅保存在本机，可随时导出备份"

    private var isRestoring = true
    private var tipCounter = 0

    init() {
        super.init(moduleID: .vault)
        if let stored = ModuleDataStore.load(VaultBackup.self, module: .vault) {
            self.transactions = stored.transactions
            self.accounts = stored.accounts
            self.monthlyBudget = clamp(stored.monthlyBudget, lower: 2000, upper: 20000)
            self.budgetAlertEnabled = stored.budgetAlertEnabled
        }
        isRestoring = false
        self.insightTip = buildTip()
    }

    // MARK: - 计算属性

    /// 总资产（所有账户余额之和）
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

    /// 按筛选条件过滤并排序后的账单（置顶优先，其次按日期倒序）
    var filteredTransactions: [VaultTransaction] {
        let list: [VaultTransaction]
        switch filterIndex {
        case 1: list = transactions.filter { !$0.isIncome }
        case 2: list = transactions.filter { $0.isIncome }
        default: list = transactions
        }
        return list.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
            return lhs.date > rhs.date
        }
    }

    /// 排序后的账户列表（置顶优先，其余保持添加顺序）
    var sortedAccounts: [VaultAccount] {
        accounts.enumerated()
            .sorted { lhs, rhs in
                if lhs.element.isPinned != rhs.element.isPinned { return lhs.element.isPinned }
                return lhs.offset < rhs.offset
            }
            .map { $0.element }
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

    /// 近 6 个月支出（由真实账单计算，最早月份在前）
    var monthlySpend: [Double] {
        let calendar = Calendar.current
        let now = Date()
        return (0..<6).reversed().map { offset in
            guard let monthDate = calendar.date(byAdding: .month, value: -offset, to: now) else { return 0 }
            return transactions
                .filter { !$0.isIncome && calendar.isDate($0.date, equalTo: monthDate, toGranularity: .month) }
                .reduce(0) { $0 + $1.amount }
        }
    }

    /// 近 6 个月支出对应的月份标签
    var monthlySpendLabels: [String] {
        let calendar = Calendar.current
        let now = Date()
        return (0..<6).reversed().map { offset in
            guard let monthDate = calendar.date(byAdding: .month, value: -offset, to: now) else { return "" }
            return "\(calendar.component(.month, from: monthDate))月"
        }
    }

    /// 已记账天数（从最早一条账单算到今天）
    var recordDays: Int {
        guard let earliest = transactions.map({ $0.date }).min() else { return 0 }
        let calendar = Calendar.current
        let days = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: earliest),
            to: calendar.startOfDay(for: Date())
        ).day ?? 0
        return max(1, days + 1)
    }

    // MARK: - 生命周期

    override func configure() {
        // 1) 定时器：按真实数据轮换提示文案
        let timer = makeTimer(every: 6.0) { [weak self] in
            self?.rotateTip()
        }
        register(timer: timer)

        // 2) 常驻异步任务：定期轮换提示，保持账单洞察
        let tipTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 25_000_000_000)
                guard !Task.isCancelled, let self else { break }
                self.rotateTip()
            }
        }
        register(task: tipTask)

        // 3) 通知监听：进入后台时立即落盘保存
        let token = NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.persist()
            }
        }
        register(observer: token)
    }

    override func teardown() -> Int {
        // 账本模块没有实时活动，额外资源为 0
        return 0
    }

    // MARK: - 提示文案（基于真实数据）

    private func buildTip() -> String {
        if transactions.isEmpty && accounts.isEmpty {
            return "还没有数据，记一笔账单或添加一个账户，数据会自动保存在本机"
        }
        let calendar = Calendar.current
        let monthItems = transactions.filter {
            calendar.isDate($0.date, equalTo: Date(), toGranularity: .month) && !$0.isIncome
        }
        if monthItems.isEmpty {
            if accounts.isEmpty {
                return "共 \(transactions.count) 笔账单，本月还没有支出记录"
            }
            return "共 \(accounts.count) 个账户 · 总资产 \(shortCurrency(totalAssets))"
        }
        if let top = categoryRanking.first {
            return "本月支出最多的是「\(top.category.title)」\(currency(top.total))，共 \(transactions.count) 笔账单"
        }
        return "所有数据仅保存在本机，可随时导出备份"
    }

    private func candidateTips() -> [String] {
        var tips: [String] = []
        if !transactions.isEmpty {
            tips.append("共 \(transactions.count) 笔账单 · 本月支出 \(currency(monthExpense)) · 收入 \(currency(monthIncome))")
        }
        if !accounts.isEmpty {
            tips.append("共 \(accounts.count) 个账户 · 总资产 \(shortCurrency(totalAssets))")
        }
        if let top = categoryRanking.first {
            tips.append("支出最多的分类是「\(top.category.title)」，累计 \(currency(top.total))")
        }
        if monthlyBudget > 0 && monthExpense > 0 {
            let remain = monthlyBudget - monthExpense
            if remain >= 0 {
                tips.append("本月预算还剩 \(currency(remain))，已用 \(Int(budgetProgress * 100))%")
            } else {
                tips.append("本月已超出预算 \(currency(-remain))")
            }
        }
        if tips.isEmpty {
            tips.append("所有数据仅保存在本机，可随时导出备份")
        }
        return tips
    }

    private func rotateTip() {
        let tips = candidateTips()
        guard !tips.isEmpty else { return }
        tipCounter += 1
        insightTip = tips[tipCounter % tips.count]
    }

    // MARK: - 持久化与备份

    private func makeBackupPayload() -> VaultBackup {
        VaultBackup(
            transactions: transactions,
            accounts: accounts,
            monthlyBudget: monthlyBudget,
            budgetAlertEnabled: budgetAlertEnabled
        )
    }

    private func persist() {
        guard !isRestoring else { return }
        ModuleDataStore.save(makeBackupPayload(), module: .vault)
        lastSavedAt = Date()
    }

    /// 生成导出用的备份数据
    func makeBackupData() throws -> Data {
        try DataBackup.encode(module: .vault, payload: makeBackupPayload())
    }

    /// 从备份数据恢复（覆盖当前全部账本数据）
    func restoreBackup(_ data: Data) throws {
        let payload = try DataBackup.decode(VaultBackup.self, module: .vault, from: data)
        isRestoring = true
        transactions = payload.transactions
        accounts = payload.accounts
        monthlyBudget = clamp(payload.monthlyBudget, lower: 2000, upper: 20000)
        budgetAlertEnabled = payload.budgetAlertEnabled
        isRestoring = false
        insightTip = buildTip()
        persist()
    }

    // MARK: - 账单操作

    func addTransaction(
        title: String,
        category: VaultCategory,
        amount: Double,
        isIncome: Bool,
        date: Date = Date()
    ) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let item = VaultTransaction(
            title: trimmed.isEmpty ? category.title : trimmed,
            category: category,
            amount: amount,
            isIncome: isIncome,
            date: date
        )
        transactions.insert(item, at: 0)
        insightTip = buildTip()
        Haptics.impact(.light)
    }

    func updateTransaction(_ item: VaultTransaction) {
        guard let index = transactions.firstIndex(where: { $0.id == item.id }) else { return }
        transactions[index] = item
        insightTip = buildTip()
        Haptics.impact(.light)
    }

    func toggleTransactionPin(_ item: VaultTransaction) {
        guard let index = transactions.firstIndex(where: { $0.id == item.id }) else { return }
        transactions[index].isPinned.toggle()
        Haptics.selection()
    }

    func deleteTransaction(_ item: VaultTransaction) {
        transactions.removeAll { $0.id == item.id }
        insightTip = buildTip()
        Haptics.impact(.soft)
    }

    /// 生成分类详情页使用的筛选结果
    func transactions(in category: VaultCategory) -> [VaultTransaction] {
        transactions
            .filter { $0.category == category }
            .sorted { lhs, rhs in
                if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
                return lhs.date > rhs.date
            }
    }

    /// 分类支出合计
    func total(for category: VaultCategory) -> Double {
        transactions(in: category).filter { !$0.isIncome }.reduce(0) { $0 + $1.amount }
    }

    /// 查找账户
    func account(withID id: String) -> VaultAccount? {
        accounts.first { $0.id == id }
    }

    // MARK: - 账户操作

    func addAccount(name: String, subtitle: String, balance: Double, symbol: String, colorHex: UInt32, secondaryHex: UInt32) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedSubtitle = subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let account = VaultAccount(
            name: trimmedName.isEmpty ? "账户" : trimmedName,
            subtitle: trimmedSubtitle.isEmpty ? "自定义账户" : trimmedSubtitle,
            balance: balance,
            symbol: symbol,
            colorHex: colorHex,
            secondaryHex: secondaryHex
        )
        accounts.insert(account, at: 0)
        insightTip = buildTip()
        Haptics.impact(.light)
    }

    func updateAccount(_ account: VaultAccount) {
        guard let index = accounts.firstIndex(where: { $0.id == account.id }) else { return }
        accounts[index] = account
        insightTip = buildTip()
        Haptics.impact(.light)
    }

    func toggleAccountPin(_ account: VaultAccount) {
        guard let index = accounts.firstIndex(where: { $0.id == account.id }) else { return }
        accounts[index].isPinned.toggle()
        Haptics.selection()
    }

    func deleteAccount(_ account: VaultAccount) {
        accounts.removeAll { $0.id == account.id }
        insightTip = buildTip()
        Haptics.impact(.soft)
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
