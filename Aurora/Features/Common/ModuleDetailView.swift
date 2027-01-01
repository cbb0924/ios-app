import SwiftUI

/// 导航压栈后的详情页容器，按 `DetailPayload.template` 分发到具体内容。
struct ModuleDetailView: View {
    @Environment(\.auroraTheme) private var theme
    let payload: DetailPayload

    var body: some View {
        // 外链内置浏览器需要占满整屏（不能被详情页的统一滚动容器包裹），单独走一条分支
        if payload.template == .linkWeb {
            LinkBrowserView(payload: payload)
        } else {
            standardContent
        }
    }

    /// 常规详情页：统一滚动容器 + 内容区
    private var standardContent: some View {
        ZStack {
            ModuleBackground(theme: theme)
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    Text(payload.subtitle)
                        .font(theme.font(.subheadline))
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    detailContent
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 60)
            }
        }
        .navigationTitle(payload.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .tint(theme.accent)
    }

    @ViewBuilder
    private var detailContent: some View {
        switch payload.template {
        case .focusInsight:
            FocusInsightDetail()
        case .focusTask:
            FocusTaskDetail(referenceID: payload.referenceID)
        case .calendarDay:
            CalendarDayDetail(referenceID: payload.referenceID)
        case .calendarEvent:
            CalendarEventDetail(referenceID: payload.referenceID)
        case .vaultCategory:
            VaultCategoryDetail(referenceID: payload.referenceID)
        case .vaultAccount:
            VaultAccountDetail(referenceID: payload.referenceID)
        case .aboutModule:
            AboutModuleDetail()
        case .islandIconLibrary:
            IslandIconLibraryHost()
        case .linkWeb:
            LinkBrowserView(payload: payload)
        case .changelog:
            ChangelogDetail()
        }
    }
}

/// 关于模块：展示当前模块的主题、页签、侧边栏、灵动岛等能力说明。
struct AboutModuleDetail: View {
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.auroraTheme) private var theme

    private let features: [(String, String, String)] = [
        ("paintpalette.fill", "独立主题", "每个模块拥有独立的配色、圆角、字体与页签栏样式"),
        ("square.grid.2x2.fill", "自研控件", "卡片、按钮、开关、滑块、环形进度、图表等统一封装"),
        ("sidebar.left", "模块侧边栏", "可拖动吸附的手柄 + 每个模块专属的侧边栏内容"),
        ("capsule.fill", "灵动岛与小组件", "实时活动同步到灵动岛与锁屏，桌面小组件展示摘要"),
        ("arrow.triangle.2.circlepath", "干净的生命周期", "切换模块立即终止旧模块全部计时器、任务与订阅")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            AuroraCard {
                VStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(theme.gradient)
                            .frame(width: 74, height: 74)
                        Image(systemName: env.activeModule.symbol)
                            .font(.system(size: 30, weight: .bold))
                            .foregroundStyle(Color(hex: env.activeModule.onAccentHex))
                    }
                    Text("\(env.activeModule.displayName) · \(env.activeModule.englishName)")
                        .font(.system(size: 22, weight: .bold, design: theme.fontDesign))
                        .foregroundStyle(theme.textPrimary)
                    Text(env.activeModule.tagline)
                        .font(theme.font(.subheadline))
                        .foregroundStyle(theme.textSecondary)
                    HStack(spacing: 8) {
                        TagBadge(text: "版本 1.0.0", tint: theme.accent)
                        TagBadge(text: env.theme.isDark ? "深色主题" : "浅色主题", tint: theme.accentSecondary)
                        TagBadge(text: "iOS 17+", tint: theme.warning)
                    }
                }
                .frame(maxWidth: .infinity)
            }

            AuroraCard {
                VStack(alignment: .leading, spacing: 14) {
                    SectionHeader(title: "模块能力")
                    ForEach(features.indices, id: \.self) { index in
                        featureRow(features[index])
                    }
                }
            }
        }
    }

    private func featureRow(_ feature: (String, String, String)) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: feature.0)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(theme.accent)
                .frame(width: 34, height: 34)
                .background(theme.accent.opacity(0.14), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(feature.1)
                    .font(theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(theme.textPrimary)
                Text(feature.2)
                    .font(theme.font(.caption))
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
