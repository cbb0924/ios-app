import SwiftUI

/// 账本模块 · 账单页
///
/// 明细默认按月展示当前月（可左右切换月份，或点月份弹出月份表直接选择），
/// 也可以切到「区间」自由选择起止日期。范围下方展示该范围的支出 / 收入 / 结余，
/// 明细按天分组展示（置顶账单单独一组排在最前）。
struct VaultLedgerView: View {
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: VaultRuntime

    @State private var showAddSheet = false
    @State private var editingTransaction: VaultTransaction?
    @State private var showMonthPicker = false

    private let filterOptions = ["全部", "支出", "收入"]
    private let rangeModeOptions = ["按月", "区间"]

    var body: some View {
        let summary = runtime.rangeSummary
        ModulePage(
            eyebrow: "VAULT · 账单",
            title: "账单明细",
            subtitle: "\(runtime.ledgerRangeTitle) · 支出 \(runtime.currency(summary.expense)) · 收入 \(runtime.currency(summary.income))"
        ) {
            filterRow
            rangeCard
            summaryCard(summary)
            detailContent
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.86), value: runtime.transactions)
        .animation(.spring(response: 0.3, dampingFraction: 0.86), value: runtime.ledgerRangeMode)
        .animation(.spring(response: 0.3, dampingFraction: 0.86), value: runtime.ledgerMonth)
        .animation(.spring(response: 0.3, dampingFraction: 0.86), value: runtime.filterIndex)
        .sheet(isPresented: $showAddSheet) {
            AddTransactionSheet(runtime: runtime, defaultIncome: runtime.filterIndex == 2)
        }
        .sheet(item: $editingTransaction) { item in
            AddTransactionSheet(runtime: runtime, editing: item)
        }
        .sheet(isPresented: $showMonthPicker) {
            LedgerMonthPickerSheet(runtime: runtime)
        }
    }

    // MARK: - 顶部筛选行

    private var filterRow: some View {
        HStack(spacing: 10) {
            PillSelector(options: filterOptions, selection: $runtime.filterIndex)
            Button {
                Haptics.impact(.light)
                showAddSheet = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(theme.onAccent)
                    .frame(width: 46, height: 46)
                    .background(theme.gradient, in: Circle())
                    .shadow(color: theme.accent.opacity(0.35), radius: 8, x: 0, y: 4)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("记一笔")
        }
    }

    // MARK: - 时间范围选择

    private var rangeModeBinding: Binding<Int> {
        Binding(
            get: { runtime.ledgerRangeMode },
            set: { runtime.setLedgerRangeMode($0) }
        )
    }

    private var rangeCard: some View {
        AuroraCard(padding: 14) {
            VStack(spacing: 12) {
                PillSelector(options: rangeModeOptions, selection: rangeModeBinding)
                if runtime.ledgerRangeMode == 0 {
                    monthNavigator
                    if !runtime.isCurrentLedgerMonth {
                        resetMonthButton
                    }
                } else {
                    customRangeSection
                }
            }
        }
    }

    /// 按月模式：上一月 / 当前查看的月份（点击可选月份）/ 下一月
    private var monthNavigator: some View {
        HStack(spacing: 8) {
            stepButton(symbol: "chevron.left", label: "上个月") {
                runtime.shiftLedgerMonth(by: -1)
            }
            Button {
                Haptics.selection()
                showMonthPicker = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "calendar")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(theme.accent)
                    Text(runtime.ledgerRangeTitle)
                        .font(theme.font(.headline, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                        .monospacedDigit()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(theme.textTertiary)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 42)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("选择月份，当前 \(runtime.ledgerRangeTitle)")
            stepButton(symbol: "chevron.right", label: "下个月") {
                runtime.shiftLedgerMonth(by: 1)
            }
        }
    }

    private func stepButton(symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(theme.accent)
                .frame(width: 42, height: 42)
                .background(theme.track.opacity(0.6), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var resetMonthButton: some View {
        Button {
            runtime.resetLedgerMonth()
        } label: {
            Label("回到本月", systemImage: "arrow.uturn.backward")
                .font(theme.font(.caption, weight: .semibold))
                .foregroundStyle(theme.accent)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(theme.accent.opacity(0.12), in: Capsule())
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .transition(.opacity.combined(with: .scale(scale: 0.94)))
    }

    /// 区间模式：开始日期 / 结束日期 + 常用快捷区间
    private var customRangeSection: some View {
        VStack(spacing: 10) {
            rangeDateRow(
                title: "开始日期",
                symbol: "calendar",
                selection: startDateBinding
            )
            rangeDateRow(
                title: "结束日期",
                symbol: "calendar.badge.clock",
                selection: endDateBinding
            )
            quickRangeRow
        }
    }

    private func rangeDateRow(title: String, symbol: String, selection: Binding<Date>) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(theme.accent)
                .frame(width: 22)
            Text(title)
                .font(theme.font(.subheadline, weight: .medium))
                .foregroundStyle(theme.textPrimary)
            Spacer(minLength: 8)
            DatePicker("", selection: selection, displayedComponents: .date)
                .labelsHidden()
                .datePickerStyle(.compact)
                .tint(theme.accent)
        }
        .padding(.horizontal, 12)
        .frame(height: 46)
        .background(theme.track.opacity(0.55), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(theme.cardBorder, lineWidth: 1)
        )
    }

    private var quickRangeRow: some View {
        HStack(spacing: 8) {
            quickRangeChip("本月") { runtime.setCustomRangeThisMonth() }
            quickRangeChip("近 7 天") { runtime.setCustomRange(lastDays: 7) }
            quickRangeChip("近 30 天") { runtime.setCustomRange(lastDays: 30) }
        }
    }

    private func quickRangeChip(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(theme.font(.caption, weight: .semibold))
                .foregroundStyle(theme.accent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(theme.accent.opacity(0.1), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    /// 开始日期：修改后若晚于结束日期，自动把结束日期拉到同一天
    private var startDateBinding: Binding<Date> {
        Binding(
            get: { runtime.ledgerStartDate },
            set: { newValue in
                let calendar = Calendar.current
                let day = calendar.startOfDay(for: newValue)
                runtime.ledgerStartDate = day
                if day > calendar.startOfDay(for: runtime.ledgerEndDate) {
                    runtime.ledgerEndDate = day
                }
            }
        )
    }

    /// 结束日期：修改后若早于开始日期，自动把开始日期拉到同一天
    private var endDateBinding: Binding<Date> {
        Binding(
            get: { runtime.ledgerEndDate },
            set: { newValue in
                let calendar = Calendar.current
                let day = calendar.startOfDay(for: newValue)
                runtime.ledgerEndDate = day
                if day < calendar.startOfDay(for: runtime.ledgerStartDate) {
                    runtime.ledgerStartDate = day
                }
            }
        )
    }

    // MARK: - 范围汇总

    private func summaryCard(_ summary: VaultRangeSummary) -> some View {
        let balanceTint: Color = summary.balance < 0 ? theme.danger : theme.accent
        return AuroraCard(padding: 14) {
            HStack(spacing: 0) {
                summaryColumn(
                    title: "支出",
                    value: runtime.currency(summary.expense),
                    tint: theme.textPrimary,
                    caption: summary.expenseCount > 0 ? "\(summary.expenseCount) 笔" : "暂无"
                )
                summaryDivider
                summaryColumn(
                    title: "收入",
                    value: runtime.currency(summary.income),
                    tint: theme.success,
                    caption: summary.incomeCount > 0 ? "\(summary.incomeCount) 笔" : "暂无"
                )
                summaryDivider
                summaryColumn(
                    title: "结余",
                    value: runtime.currency(summary.balance, showSign: summary.balance > 0),
                    tint: balanceTint,
                    caption: "共 \(summary.totalCount) 笔"
                )
            }
        }
    }

    private func summaryColumn(title: String, value: String, tint: Color, caption: String) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(theme.font(.caption2, weight: .medium))
                .foregroundStyle(theme.textSecondary)
            Text(value)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(tint)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.55)
            Text(caption)
                .font(theme.font(.caption2))
                .foregroundStyle(theme.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 4)
    }

    private var summaryDivider: some View {
        Rectangle()
            .fill(theme.cardBorder)
            .frame(width: 1, height: 36)
    }

    // MARK: - 明细列表

    @ViewBuilder
    private var detailContent: some View {
        if runtime.transactions.isEmpty {
            emptyCard(
                symbol: "doc.badge.plus",
                title: "还没有账单记录",
                message: "点击右上角 + 记一笔，支出和收入都可以记录，数据只保存在本机"
            )
        } else if runtime.ledgerGroups.isEmpty {
            emptyCard(
                symbol: "calendar.badge.exclamationmark",
                title: "「\(runtime.ledgerRangeTitle)」没有记录",
                message: emptyRangeMessage
            )
        } else {
            VStack(alignment: .leading, spacing: 12) {
                Text("长按任意账单可编辑、置顶或删除")
                    .font(theme.font(.caption2))
                    .foregroundStyle(theme.textTertiary)
                ForEach(runtime.ledgerGroups) { group in
                    groupCard(group)
                }
            }
        }
    }

    private var emptyRangeMessage: String {
        switch runtime.filterIndex {
        case 1: return "这段时间还没有支出记录，换个时间范围看看，或点击右上角 + 记一笔"
        case 2: return "这段时间还没有收入记录，换个时间范围看看，或点击右上角 + 记一笔"
        default: return "这段时间还没有账单，换个时间范围看看，或点击右上角 + 记一笔"
        }
    }

    private func emptyCard(symbol: String, title: String, message: String) -> some View {
        AuroraCard(padding: 20) {
            VStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(theme.accent)
                Text(title)
                    .font(theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(theme.textPrimary)
                    .multilineTextAlignment(.center)
                Text(message)
                    .font(theme.font(.caption))
                    .foregroundStyle(theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - 日期分组卡片

    private func groupCard(_ group: VaultLedgerGroup) -> some View {
        AuroraCard(padding: 14) {
            VStack(spacing: 0) {
                groupHeader(group)
                ForEach(group.items) { item in
                    transactionRow(item)
                    if item.id != group.items.last?.id {
                        Divider().overlay(theme.cardBorder)
                    }
                }
            }
        }
    }

    private func groupHeader(_ group: VaultLedgerGroup) -> some View {
        HStack(spacing: 6) {
            Image(systemName: group.isPinnedGroup ? "pin.fill" : "calendar")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(theme.accent)
            Text(group.isPinnedGroup ? "置顶账单" : runtime.dayGroupTitle(group.date ?? Date()))
                .font(theme.font(.footnote, weight: .semibold))
                .foregroundStyle(theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 6)
            if group.expense > 0 {
                Text("-\(runtime.currency(group.expense))")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(theme.textSecondary)
                    .monospacedDigit()
            }
            if group.income > 0 {
                Text("+\(runtime.currency(group.income))")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(theme.success)
                    .monospacedDigit()
            }
        }
        .padding(.bottom, 8)
    }

    // MARK: - 单条账单

    private func transactionRow(_ item: VaultTransaction) -> some View {
        let tint = Color(hex: item.category.tintHex)
        return HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(tint.opacity(0.16))
                    .frame(width: 42, height: 42)
                Image(systemName: item.category.symbol)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(tint)
            }
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    if item.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(theme.accent)
                    }
                    Text(item.title)
                        .font(theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                        .lineLimit(1)
                }
                Text("\(item.category.title) · \(runtime.clockText(item.date))")
                    .font(theme.font(.caption2))
                    .foregroundStyle(theme.textTertiary)
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 3) {
                Text((item.isIncome ? "+" : "-") + runtime.currency(item.amount))
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(item.isIncome ? theme.success : theme.textPrimary)
                    .monospacedDigit()
                    .lineLimit(1)
                Menu {
                    transactionMenuItems(item)
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(theme.textTertiary)
                        .frame(width: 28, height: 18)
                }
            }
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .contextMenu {
            transactionMenuItems(item)
        }
    }

    @ViewBuilder
    private func transactionMenuItems(_ item: VaultTransaction) -> some View {
        Button {
            editingTransaction = item
        } label: {
            Label("编辑", systemImage: "square.and.pencil")
        }
        Button {
            runtime.toggleTransactionPin(item)
        } label: {
            Label(item.isPinned ? "取消置顶" : "置顶", systemImage: item.isPinned ? "pin.slash" : "pin")
        }
        Button(role: .destructive) {
            runtime.deleteTransaction(item)
        } label: {
            Label("删除", systemImage: "trash")
        }
    }
}

/// 记一笔 / 编辑账单弹层
struct AddTransactionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: VaultRuntime
    let editing: VaultTransaction?

    @State private var title: String
    @State private var amountText: String
    @State private var category: VaultCategory
    @State private var isIncome: Bool
    @State private var date: Date

    init(runtime: VaultRuntime, editing: VaultTransaction? = nil, defaultIncome: Bool = false) {
        self.runtime = runtime
        self.editing = editing
        _title = State(initialValue: editing?.title ?? "")
        _amountText = State(initialValue: editing.map { Self.formatAmount($0.amount) } ?? "")
        _category = State(initialValue: editing?.category ?? (defaultIncome ? .salary : .food))
        _isIncome = State(initialValue: editing?.isIncome ?? defaultIncome)
        _date = State(initialValue: editing?.date ?? Date())
    }

    private static func formatAmount(_ value: Double) -> String {
        if value == value.rounded() {
            return String(format: "%.0f", value)
        }
        return String(format: "%.2f", value)
    }

    private var parsedAmount: Double? {
        let value = Double(amountText.trimmingCharacters(in: .whitespacesAndNewlines))
        guard let value, value > 0 else { return nil }
        return value
    }

    private var categoryOptions: [VaultCategory] {
        VaultCategory.options(isIncome: isIncome)
    }

    private var typeBinding: Binding<Int> {
        Binding(
            get: { isIncome ? 1 : 0 },
            set: { newValue in
                let income = newValue == 1
                guard income != isIncome else { return }
                isIncome = income
                let options = VaultCategory.options(isIncome: income)
                if !options.contains(category) {
                    category = options.first ?? .other
                }
            }
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ModuleBackground(theme: theme)
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        PillSelector(
                            options: ["支出", "收入"],
                            selection: typeBinding
                        )

                        AuroraTextField(placeholder: isIncome ? "名称，例如：本月工资" : "名称，例如：午餐", text: $title)
                        AuroraTextField(placeholder: "金额（元）", text: $amountText, keyboard: .decimalPad)

                        HStack {
                            Image(systemName: "calendar")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(theme.accent)
                            Text("日期")
                                .font(theme.font(.subheadline, weight: .medium))
                                .foregroundStyle(theme.textPrimary)
                            Spacer()
                            DatePicker("", selection: $date, displayedComponents: .date)
                                .labelsHidden()
                                .datePickerStyle(.compact)
                                .tint(theme.accent)
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 48)
                        .background(theme.track.opacity(0.55), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(theme.cardBorder, lineWidth: 1)
                        )

                        VStack(alignment: .leading, spacing: 8) {
                            Text(isIncome ? "收入分类" : "支出分类")
                                .font(theme.font(.caption, weight: .semibold))
                                .foregroundStyle(theme.textSecondary)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 8)], spacing: 8) {
                                ForEach(categoryOptions) { item in
                                    categoryChip(item)
                                }
                            }
                        }

                        Button {
                            guard let amount = parsedAmount else { return }
                            save(amount: amount)
                        } label: {
                            Label(editing == nil ? "保存这笔记录" : "保存修改", systemImage: "checkmark.circle.fill")
                        }
                        .buttonStyle(AuroraPrimaryButtonStyle(theme: theme))
                        .disabled(parsedAmount == nil)
                        .opacity(parsedAmount == nil ? 0.5 : 1)
                        .padding(.top, 4)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 40)
                }
            }
            .navigationTitle(editing == nil ? "记一笔" : "编辑账单")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("取消") { dismiss() }
                }
            }
            .tint(theme.accent)
        }
        .presentationDetents([.large])
    }

    private func save(amount: Double) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTitle = trimmed.isEmpty ? category.title : trimmed
        if editing != nil {
            var updated = editing!
            updated.title = finalTitle
            updated.category = category
            updated.amount = amount
            updated.isIncome = isIncome
            updated.date = date
            runtime.updateTransaction(updated)
        } else {
            runtime.addTransaction(
                title: finalTitle,
                category: category,
                amount: amount,
                isIncome: isIncome,
                date: date
            )
        }
        dismiss()
    }

    private func categoryChip(_ item: VaultCategory) -> some View {
        let isSelected = item == category
        return Button {
            Haptics.selection()
            category = item
        } label: {
            VStack(spacing: 6) {
                Image(systemName: item.symbol)
                    .font(.system(size: 15, weight: .semibold))
                Text(item.title)
                    .font(theme.font(.caption2, weight: .semibold))
            }
            .foregroundStyle(isSelected ? theme.onAccent : theme.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                isSelected
                    ? AnyShapeStyle(theme.gradient)
                    : AnyShapeStyle(theme.track.opacity(0.5)),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
        }
        .buttonStyle(.plain)
    }
}
