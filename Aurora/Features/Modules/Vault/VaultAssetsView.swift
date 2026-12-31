import SwiftUI

/// 账户卡片（横向滚动的银行卡样式）
struct VaultAccountCard: View {
    @Environment(\.auroraTheme) private var theme
    let account: VaultAccount
    let balanceText: String

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: account.colorHex), Color(hex: account.secondaryHex)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Circle()
                .fill(Color.white.opacity(0.08))
                .frame(width: 130, height: 130)
                .offset(x: 140, y: -46)
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    HStack(spacing: 4) {
                        if account.isPinned {
                            Image(systemName: "pin.fill")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.white.opacity(0.8))
                        }
                        Text(account.name)
                            .font(theme.font(.subheadline, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: account.symbol)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.85))
                }
                Spacer(minLength: 8)
                Text(balanceText)
                    .font(.system(size: 24, weight: .bold, design: .serif))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(account.subtitle)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.72))
                    .padding(.top, 4)
                    .lineLimit(1)
            }
            .padding(16)
        }
        .frame(width: 228, height: 134)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: Color(hex: account.colorHex).opacity(0.35), radius: 12, x: 0, y: 8)
    }
}

/// 账本模块 · 资产页
struct VaultAssetsView: View {
    @EnvironmentObject private var router: ModuleRouter
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: VaultRuntime

    @State private var showAddAccount = false
    @State private var editingAccount: VaultAccount?

    /// 支出构成条目
    private struct CategoryShare: Identifiable {
        let id: String
        let category: VaultCategory
        let total: Double
        let ratio: Double
    }

    private var categoryShares: [CategoryShare] {
        let ranking = runtime.categoryRanking.prefix(4)
        let maxTotal = ranking.first?.total ?? 1
        return ranking.map { item in
            CategoryShare(
                id: item.category.rawValue,
                category: item.category,
                total: item.total,
                ratio: maxTotal > 0 ? item.total / maxTotal : 0
            )
        }
    }

    var body: some View {
        ModulePage(
            eyebrow: "VAULT · 账本",
            title: "资产总览",
            subtitle: runtime.accounts.isEmpty && runtime.transactions.isEmpty
                ? "记一笔或添加账户，数据只保存在本机"
                : "本地数据 · 最近保存 \(runtime.timeText(runtime.lastSavedAt))"
        ) {
            heroCard
            accountsSection
            budgetCard
            trendCard
            categoryCard
        }
        .sheet(isPresented: $showAddAccount) {
            AccountEditorSheet(runtime: runtime)
        }
        .sheet(item: $editingAccount) { account in
            AccountEditorSheet(runtime: runtime, editing: account)
        }
    }

    // MARK: - 总资产卡片

    private var heroCard: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: theme.cornerRadius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x143D2F), Color(hex: 0x0A241C)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Circle()
                .fill(Color(hex: 0xE8C980, alpha: 0.22))
                .frame(width: 170, height: 170)
                .blur(radius: 24)
                .offset(x: 210, y: -70)
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("总资产（元）")
                        .font(theme.font(.caption, weight: .medium))
                        .foregroundStyle(Color(hex: 0xE8C980))
                    Spacer()
                    Image(systemName: "banknote.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color(hex: 0xE8C980))
                }
                Text(runtime.currency(runtime.totalAssets))
                    .font(.system(size: 36, weight: .bold, design: .serif))
                    .foregroundStyle(Color(hex: 0xF8ECCF))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                HStack(spacing: 20) {
                    miniStat(title: "本月收入", value: runtime.currency(runtime.monthIncome, showSign: true), tint: Color(hex: 0x8FE0B8))
                    miniStat(title: "本月支出", value: runtime.currency(runtime.monthExpense, showSign: true), tint: Color(hex: 0xF3B5A8))
                    Spacer(minLength: 0)
                }
            }
            .padding(18)
        }
        .clipShape(RoundedRectangle(cornerRadius: theme.cornerRadius, style: .continuous))
        .shadow(color: Color(hex: 0x0A241C).opacity(0.35), radius: 18, x: 0, y: 10)
    }

    private func miniStat(title: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.6))
            Text(value)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(tint)
                .monospacedDigit()
        }
    }

    // MARK: - 账户列表

    private var accountsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                title: "我的账户",
                subtitle: runtime.accounts.isEmpty ? "添加账户后自动汇总总资产" : "共 \(runtime.accounts.count) 个账户 · 长按可编辑 / 置顶 / 删除",
                actionTitle: runtime.accounts.isEmpty ? nil : "添加",
                action: {
                    Haptics.impact(.light)
                    showAddAccount = true
                }
            )
            if runtime.accounts.isEmpty {
                AuroraCard(padding: 16) {
                    VStack(spacing: 10) {
                        Image(systemName: "creditcard")
                            .font(.system(size: 26, weight: .semibold))
                            .foregroundStyle(theme.accent)
                        Text("还没有账户")
                            .font(theme.font(.subheadline, weight: .semibold))
                            .foregroundStyle(theme.textPrimary)
                        Text("添加一个银行卡、钱包或理财账户来记录余额，所有账户都由你自己定义")
                            .font(theme.font(.caption))
                            .foregroundStyle(theme.textSecondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        Button {
                            Haptics.impact(.light)
                            showAddAccount = true
                        } label: {
                            Label("添加账户", systemImage: "plus.circle.fill")
                        }
                        .buttonStyle(AuroraSecondaryButtonStyle(theme: theme))
                    }
                    .frame(maxWidth: .infinity)
                }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(runtime.sortedAccounts) { account in
                            Button {
                                Haptics.selection()
                                router.push(.vaultAccount(account))
                            } label: {
                                VaultAccountCard(account: account, balanceText: runtime.shortCurrency(account.balance))
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button {
                                    editingAccount = account
                                } label: {
                                    Label("编辑", systemImage: "square.and.pencil")
                                }
                                Button {
                                    runtime.toggleAccountPin(account)
                                } label: {
                                    Label(account.isPinned ? "取消置顶" : "置顶", systemImage: account.isPinned ? "pin.slash" : "pin")
                                }
                                Button(role: .destructive) {
                                    runtime.deleteAccount(account)
                                } label: {
                                    Label("删除", systemImage: "trash")
                                }
                            }
                        }
                        addAccountCard
                    }
                    .padding(.vertical, 6)
                }
            }
        }
    }

    private var addAccountCard: some View {
        Button {
            Haptics.impact(.light)
            showAddAccount = true
        } label: {
            VStack(spacing: 8) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 26, weight: .semibold))
                Text("添加账户")
                    .font(theme.font(.caption, weight: .semibold))
            }
            .foregroundStyle(theme.accent)
            .frame(width: 104, height: 134)
            .background(theme.accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(theme.accent.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("添加账户")
    }

    // MARK: - 预算

    private var budgetCard: some View {
        AuroraCard(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("本月预算")
                        .font(theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                    Spacer()
                    Text(runtime.isOverBudget ? "已超支" : "已用 \(Int(runtime.budgetProgress * 100))%")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(runtime.isOverBudget ? theme.danger : theme.accent)
                        .monospacedDigit()
                }
                ProgressBar(
                    value: runtime.budgetProgress,
                    height: 10,
                    colors: runtime.isOverBudget ? [theme.danger, theme.danger] : [theme.accent, theme.accentSecondary],
                    track: theme.track
                )
                HStack {
                    Text("支出 \(runtime.currency(runtime.monthExpense))")
                        .font(theme.font(.caption))
                        .foregroundStyle(theme.textSecondary)
                    Spacer()
                    Text("预算 \(runtime.currency(runtime.monthlyBudget))")
                        .font(theme.font(.caption))
                        .foregroundStyle(theme.textTertiary)
                }
            }
        }
    }

    // MARK: - 支出趋势

    private var trendCard: some View {
        AuroraCard {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeader(title: "近 6 个月支出", subtitle: "单位：元")
                BarChartView(
                    values: runtime.monthlySpend,
                    labels: runtime.monthlySpendLabels,
                    highlightIndex: max(0, runtime.monthlySpend.count - 1)
                )
            }
        }
    }

    // MARK: - 支出构成

    private var categoryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "支出构成", subtitle: "按分类查看全部记录")
            if categoryShares.isEmpty {
                AuroraCard(padding: 18) {
                    Text("还没有支出记录，记一笔后这里会显示各分类的占比")
                        .font(theme.font(.subheadline))
                        .foregroundStyle(theme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .multilineTextAlignment(.center)
                }
            } else {
                AuroraCard(padding: 16) {
                    VStack(spacing: 12) {
                        ForEach(categoryShares) { share in
                            Button {
                                Haptics.selection()
                                router.push(.vaultCategory(share.category))
                            } label: {
                                categoryRow(share)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func categoryRow(_ share: CategoryShare) -> some View {
        let tint = Color(hex: share.category.tintHex)
        return HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(tint.opacity(0.16))
                    .frame(width: 34, height: 34)
                Image(systemName: share.category.symbol)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tint)
            }
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(share.category.title)
                        .font(theme.font(.subheadline, weight: .medium))
                        .foregroundStyle(theme.textPrimary)
                    Spacer()
                    Text(runtime.currency(share.total))
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(theme.textPrimary)
                        .monospacedDigit()
                }
                ProgressBar(
                    value: share.ratio,
                    height: 6,
                    colors: [tint, tint.opacity(0.55)],
                    track: theme.track
                )
            }
        }
        .contentShape(Rectangle())
    }
}

/// 添加 / 编辑账户弹层
struct AccountEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: VaultRuntime
    let editing: VaultAccount?

    @State private var name: String
    @State private var subtitle: String
    @State private var balanceText: String
    @State private var symbol: String
    @State private var colorIndex: Int

    init(runtime: VaultRuntime, editing: VaultAccount? = nil) {
        self.runtime = runtime
        self.editing = editing
        _name = State(initialValue: editing?.name ?? "")
        _subtitle = State(initialValue: editing?.subtitle ?? "")
        _balanceText = State(initialValue: editing.map { Self.formatBalance($0.balance) } ?? "")
        _symbol = State(initialValue: editing?.symbol ?? VaultAccount.symbolOptions[0])
        let presetIndex = VaultAccount.colorPresets.firstIndex { preset in
            preset.primary == editing?.colorHex
        } ?? 0
        _colorIndex = State(initialValue: presetIndex)
    }

    private static func formatBalance(_ value: Double) -> String {
        if value == value.rounded() {
            return String(format: "%.0f", value)
        }
        return String(format: "%.2f", value)
    }

    private var parsedBalance: Double? {
        let text = balanceText.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return nil }
        return Double(text)
    }

    private var selectedPreset: (primary: UInt32, secondary: UInt32) {
        VaultAccount.colorPresets[clamp(colorIndex, lower: 0, upper: VaultAccount.colorPresets.count - 1)]
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ModuleBackground(theme: theme)
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        // 实时预览卡片
                        VaultAccountCard(
                            account: VaultAccount(
                                id: editing?.id ?? "preview",
                                name: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "账户名称" : name,
                                subtitle: subtitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "账户说明" : subtitle,
                                balance: parsedBalance ?? 0,
                                symbol: symbol,
                                colorHex: selectedPreset.primary,
                                secondaryHex: selectedPreset.secondary,
                                isPinned: editing?.isPinned ?? false
                            ),
                            balanceText: runtime.shortCurrency(parsedBalance ?? 0)
                        )
                        .frame(maxWidth: .infinity)

                        AuroraTextField(placeholder: "账户名称，例如：储蓄卡", text: $name)
                        AuroraTextField(placeholder: "账户说明，例如：日常消费", text: $subtitle)
                        AuroraTextField(placeholder: "余额（元）", text: $balanceText, keyboard: .numbersAndPunctuation)

                        VStack(alignment: .leading, spacing: 8) {
                            Text("账户图标")
                                .font(theme.font(.caption, weight: .semibold))
                                .foregroundStyle(theme.textSecondary)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 56), spacing: 8)], spacing: 8) {
                                ForEach(VaultAccount.symbolOptions, id: \.self) { item in
                                    symbolChip(item)
                                }
                            }
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("卡片配色")
                                .font(theme.font(.caption, weight: .semibold))
                                .foregroundStyle(theme.textSecondary)
                            HStack(spacing: 10) {
                                ForEach(VaultAccount.colorPresets.indices, id: \.self) { index in
                                    colorChip(index)
                                }
                            }
                        }

                        Button {
                            guard let balance = parsedBalance else { return }
                            save(balance: balance)
                        } label: {
                            Label(editing == nil ? "保存账户" : "保存修改", systemImage: "checkmark.circle.fill")
                        }
                        .buttonStyle(AuroraPrimaryButtonStyle(theme: theme))
                        .disabled(parsedBalance == nil)
                        .opacity(parsedBalance == nil ? 0.5 : 1)
                        .padding(.top, 4)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 40)
                }
            }
            .navigationTitle(editing == nil ? "添加账户" : "编辑账户")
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

    private func symbolChip(_ item: String) -> some View {
        let isSelected = item == symbol
        return Button {
            Haptics.selection()
            symbol = item
        } label: {
            Image(systemName: item)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(isSelected ? theme.onAccent : theme.textSecondary)
                .frame(maxWidth: .infinity)
                .frame(height: 42)
                .background(
                    isSelected ? AnyShapeStyle(theme.gradient) : AnyShapeStyle(theme.track.opacity(0.5)),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
        }
        .buttonStyle(.plain)
    }

    private func colorChip(_ index: Int) -> some View {
        let preset = VaultAccount.colorPresets[index]
        let isSelected = index == colorIndex
        return Button {
            Haptics.selection()
            colorIndex = index
        } label: {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color(hex: preset.primary), Color(hex: preset.secondary)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 36, height: 36)
                .overlay(
                    Circle()
                        .strokeBorder(isSelected ? theme.accent : Color.clear, lineWidth: 2.5)
                )
                .overlay(alignment: .bottomTrailing) {
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(theme.accent)
                            .background(Circle().fill(theme.cardFill).frame(width: 14, height: 14))
                    }
                }
        }
        .buttonStyle(.plain)
    }

    private func save(balance: Double) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedSubtitle = subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if editing != nil {
            var updated = editing!
            updated.name = trimmedName.isEmpty ? "账户" : trimmedName
            updated.subtitle = trimmedSubtitle.isEmpty ? "自定义账户" : trimmedSubtitle
            updated.balance = balance
            updated.symbol = symbol
            updated.colorHex = selectedPreset.primary
            updated.secondaryHex = selectedPreset.secondary
            runtime.updateAccount(updated)
        } else {
            runtime.addAccount(
                name: trimmedName,
                subtitle: trimmedSubtitle,
                balance: balance,
                symbol: symbol,
                colorHex: selectedPreset.primary,
                secondaryHex: selectedPreset.secondary
            )
        }
        dismiss()
    }
}
