import SwiftUI

/// 账单月份选择弹层。
///
/// 顶部按年切换（上一年 / 下一年），下方 3 列 × 4 行展示 12 个月份；
/// 当前查看的月份以主题渐变高亮，当月带「本月」小标；点选月份后立即回到账单页。
struct LedgerMonthPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.auroraTheme) private var theme
    @ObservedObject var runtime: VaultRuntime

    /// 当前正在浏览的年份（初始为已选月份所在年份）
    @State private var year: Int

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 3)

    init(runtime: VaultRuntime) {
        self.runtime = runtime
        let currentYear = Calendar.current.component(.year, from: runtime.ledgerMonth)
        _year = State(initialValue: currentYear)
    }

    private var nowYear: Int {
        Calendar.current.component(.year, from: Date())
    }

    /// 正在查看的年份 + 已选月份是否就是本月
    private var isViewingCurrentMonth: Bool {
        year == nowYear && runtime.isCurrentLedgerMonth
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ModuleBackground(theme: theme)
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 16) {
                        yearHeader
                        LazyVGrid(columns: columns, spacing: 10) {
                            ForEach(1...12, id: \.self) { month in
                                monthCell(month)
                            }
                        }
                        if !isViewingCurrentMonth {
                            Button {
                                runtime.resetLedgerMonth()
                                dismiss()
                            } label: {
                                Label("回到本月", systemImage: "arrow.uturn.backward")
                            }
                            .buttonStyle(AuroraSecondaryButtonStyle(theme: theme))
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                }
            }
            .navigationTitle("选择月份")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
            .tint(theme.accent)
        }
        .presentationDetents([.height(480)])
        .presentationDragIndicator(.visible)
    }

    // MARK: - 年份切换

    private var yearHeader: some View {
        HStack(spacing: 10) {
            yearButton(symbol: "chevron.left", label: "上一年") {
                year -= 1
            }
            Text("\(String(year))年")
                .font(theme.font(.title3, weight: .bold))
                .foregroundStyle(theme.textPrimary)
                .monospacedDigit()
                .frame(maxWidth: .infinity)
            yearButton(symbol: "chevron.right", label: "下一年") {
                year += 1
            }
        }
    }

    private func yearButton(symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                action()
            }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(theme.accent)
                .frame(width: 40, height: 40)
                .background(theme.track.opacity(0.6), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    // MARK: - 月份格子

    private func monthCell(_ month: Int) -> some View {
        let calendar = Calendar.current
        let nowComps = calendar.dateComponents([.year, .month], from: Date())
        let selectedComps = calendar.dateComponents([.year, .month], from: runtime.ledgerMonth)
        let isSelected = selectedComps.year == year && selectedComps.month == month
        let isCurrent = nowComps.year == year && nowComps.month == month
        return Button {
            runtime.selectLedgerMonth(year: year, month: month)
            dismiss()
        } label: {
            VStack(spacing: 3) {
                Text("\(month)月")
                    .font(theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(isSelected ? theme.onAccent : theme.textPrimary)
                    .monospacedDigit()
                Text(isCurrent ? "本月" : " ")
                    .font(theme.font(.caption2, weight: .medium))
                    .foregroundStyle(isSelected ? theme.onAccent.opacity(0.85) : theme.accent)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 58)
            .background(
                isSelected
                    ? AnyShapeStyle(theme.gradient)
                    : AnyShapeStyle(theme.track.opacity(0.45)),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(
                        isCurrent && !isSelected ? theme.accent.opacity(0.55) : theme.cardBorder.opacity(isSelected ? 0 : 1),
                        lineWidth: 1
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(String(year))年\(month)月\(isCurrent ? "，本月" : "")\(isSelected ? "，已选中" : "")")
    }
}
