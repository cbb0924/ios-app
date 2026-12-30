import SwiftUI

/// 各模块"我的"页签共用的模块切换区。
/// 点击非当前模块会弹出确认框，确认后立即结束旧模块的全部任务并切换到新模块。
struct ModuleSwitcherSection: View {
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.auroraTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(
                title: "模块切换",
                subtitle: "每个模块都是独立的界面与运行环境，切换时会终止上一个模块的全部任务"
            )
            VStack(spacing: 10) {
                ForEach(ModuleID.allCases) { module in
                    moduleRow(module)
                }
            }
        }
    }

    private func moduleRow(_ module: ModuleID) -> some View {
        let isCurrent = module == env.activeModule
        return Button {
            guard !isCurrent else { return }
            Haptics.impact(.light)
            env.requestSwitch(to: module)
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: module.accentHex), Color(hex: module.secondaryHex)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 46, height: 46)
                    Image(systemName: module.symbol)
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(Color(hex: module.onAccentHex))
                }
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(module.displayName)
                            .font(theme.font(.headline, weight: .semibold))
                            .foregroundStyle(theme.textPrimary)
                        Text(module.englishName)
                            .font(theme.font(.caption, weight: .medium))
                            .foregroundStyle(theme.textTertiary)
                    }
                    Text(module.tagline)
                        .font(theme.font(.caption))
                        .foregroundStyle(theme.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                if isCurrent {
                    Text("当前")
                        .font(theme.font(.caption, weight: .semibold))
                        .foregroundStyle(theme.accent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(theme.accent.opacity(0.14), in: Capsule())
                } else {
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(theme.textTertiary)
                }
            }
            .padding(12)
            .background(
                isCurrent ? theme.accent.opacity(0.08) : theme.cardFill,
                in: RoundedRectangle(cornerRadius: max(theme.cornerRadius - 4, 12), style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: max(theme.cornerRadius - 4, 12), style: .continuous)
                    .strokeBorder(isCurrent ? theme.accent.opacity(0.35) : theme.cardBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}
