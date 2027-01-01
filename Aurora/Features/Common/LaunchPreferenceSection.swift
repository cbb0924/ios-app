import SwiftUI

/// 各模块"我的"页签共用的启动设置区。
///
/// 包含两项设置：
/// 1. **默认模块**：决定每次打开 App 时直接进入哪个模块（"跟随上次" 或指定 专注 / 日历 / 账本 / 灵动岛）；
/// 2. **当前模块默认页签**：决定每次进入当前模块时默认停留在哪个页签。
///
/// 两项设置都保存在 `SettingsStore` 中，并在 `AppEnvironment` 初始化阶段同步读取，
/// 因此启动时首帧即为目标模块与目标页签，不会出现"先显示默认再闪切"的情况。
struct LaunchPreferenceSection: View {
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.auroraTheme) private var theme

    /// 默认模块选项文案：首项为"跟随上次"，其余依次对应 `ModuleID.allCases`
    private let moduleOptions: [String] = ["跟随上次"] + ModuleID.allCases.map { $0.displayName }

    /// 当前所在模块
    private var currentModule: ModuleID { env.activeModule }

    /// 默认模块选择器绑定：0 = 跟随上次，1... = 对应模块
    private var moduleSelection: Binding<Int> {
        Binding(
            get: {
                guard let module = env.settings.defaultModuleID,
                      let index = ModuleID.allCases.firstIndex(of: module) else {
                    return 0
                }
                return index + 1
            },
            set: { newValue in
                let target: ModuleID? = newValue == 0 ? nil : ModuleID.allCases[newValue - 1]
                env.settings.defaultModuleID = target
                if let target {
                    env.toast.show("下次启动将直接进入「\(target.displayName)」", symbol: "house.fill")
                } else {
                    env.toast.show("启动时将恢复上次停留的模块", symbol: "clock.arrow.circlepath")
                }
            }
        )
    }

    /// 当前模块默认页签选择器绑定
    private var tabSelection: Binding<Int> {
        Binding(
            get: {
                let tabs = currentModule.tabs
                let current = env.settings.defaultTab(for: currentModule)
                return tabs.firstIndex(of: current) ?? 0
            },
            set: { newValue in
                let tabs = currentModule.tabs
                guard tabs.indices.contains(newValue) else { return }
                env.settings.setDefaultTab(tabs[newValue], for: currentModule)
                env.toast.show("进入「\(currentModule.displayName)」时默认显示「\(tabs[newValue].title)」", symbol: "rectangle.stack.fill")
            }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(
                title: "启动与默认页签",
                subtitle: "决定每次打开 App 先进入哪个模块，以及进入模块后默认停留在哪个页签"
            )
            AuroraCard(padding: 16) {
                VStack(alignment: .leading, spacing: 14) {
                    rowTitle(
                        symbol: "house.fill",
                        title: "默认模块",
                        detail: defaultModuleDetail
                    )
                    PillSelector(options: moduleOptions, selection: moduleSelection)

                    Divider().overlay(theme.cardBorder)

                    rowTitle(
                        symbol: "rectangle.stack.fill",
                        title: "「\(currentModule.displayName)」默认页签",
                        detail: defaultTabDetail
                    )
                    PillSelector(
                        options: currentModule.tabs.map { $0.title },
                        selection: tabSelection
                    )
                }
            }
        }
    }

    // MARK: - 说明文案

    /// 默认模块设置说明
    private var defaultModuleDetail: String {
        if let module = env.settings.defaultModuleID {
            return "每次启动直接进入「\(module.displayName)」，首帧即为目标模块"
        }
        return "当前跟随上次停留的模块；也可以在上方指定一个固定默认模块"
    }

    /// 默认页签设置说明
    private var defaultTabDetail: String {
        let tab = env.settings.defaultTab(for: currentModule)
        return "进入「\(currentModule.displayName)」时默认显示「\(tab.title)」页签"
    }

    // MARK: - 组件

    /// 设置项标题行：图标 + 标题 + 说明
    private func rowTitle(symbol: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(theme.accent)
                .frame(width: 30, height: 30)
                .background(theme.accent.opacity(0.14), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(theme.textPrimary)
                Text(detail)
                    .font(theme.font(.caption))
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
