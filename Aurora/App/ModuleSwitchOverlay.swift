import SwiftUI

/// 模块切换过渡层：展示旧模块资源释放情况与新模块启动过程。
struct ModuleSwitchOverlay: View {
    let info: ModuleSwitchInfo

    @State private var spin = false

    private var targetTheme: ModuleTheme { info.to.theme }

    private var statusTitle: String {
        switch info.phase {
        case .shuttingDown:
            return "正在关闭「\(info.from.displayName)」"
        case .launching:
            return "正在进入「\(info.to.displayName)」"
        }
    }

    private var statusSubtitle: String {
        switch info.phase {
        case .shuttingDown:
            return "终止全部计时器、异步任务、订阅与灵动岛活动，释放内存与电量"
        case .launching:
            return "\(info.to.englishName) · \(info.to.tagline)"
        }
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [targetTheme.backgroundTop, targetTheme.backgroundBottom],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            Circle()
                .fill(targetTheme.accent.opacity(0.3))
                .frame(width: 330, height: 330)
                .blur(radius: 90)
                .opacity(0.75)

            VStack(spacing: 22) {
                ringView

                VStack(spacing: 6) {
                    Text(statusTitle)
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(targetTheme.textPrimary)
                        .multilineTextAlignment(.center)
                    Text(statusSubtitle)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(targetTheme.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if info.phase == .shuttingDown {
                    resourceChips
                    Text("共释放 \(info.report.total) 项后台资源")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(targetTheme.accent)
                } else {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                        Text("已释放 \(info.report.total) 项后台资源，新模块已接管运行")
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(targetTheme.accent)
                }
            }
            .padding(32)
        }
        .onAppear {
            spin = true
        }
    }

    // MARK: - 旋转圆环与模块图标

    private var ringView: some View {
        ZStack {
            Circle()
                .stroke(targetTheme.accent.opacity(0.16), lineWidth: 6)
                .frame(width: 116, height: 116)
            Circle()
                .trim(from: 0, to: 0.28)
                .stroke(
                    AngularGradient(
                        colors: [targetTheme.accent, targetTheme.accentSecondary, targetTheme.accent],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: 6, lineCap: .round)
                )
                .frame(width: 116, height: 116)
                .rotationEffect(.degrees(spin ? 360 : 0))
                .animation(.linear(duration: 1.05).repeatForever(autoreverses: false), value: spin)
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(targetTheme.gradient)
                .frame(width: 66, height: 66)
            Image(systemName: info.to.symbol)
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(Color(hex: info.to.onAccentHex))
        }
    }

    // MARK: - 资源释放明细

    private var resourceChips: some View {
        HStack(spacing: 8) {
            chip(title: "计时器", count: info.report.timers)
            chip(title: "任务", count: info.report.tasks)
            chip(title: "订阅", count: info.report.subscriptions)
            chip(title: "监听", count: info.report.observers)
            if info.report.activities > 0 {
                chip(title: "灵动岛", count: info.report.activities)
            }
        }
    }

    private func chip(title: String, count: Int) -> some View {
        VStack(spacing: 2) {
            Text("\(count)")
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(targetTheme.textPrimary)
                .monospacedDigit()
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(targetTheme.textSecondary)
        }
        .frame(minWidth: 52)
        .padding(.vertical, 8)
        .padding(.horizontal, 8)
        .background(
            (targetTheme.isDark ? Color.white.opacity(0.07) : Color.white.opacity(0.72)),
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(targetTheme.cardBorder, lineWidth: 1)
        )
    }
}
