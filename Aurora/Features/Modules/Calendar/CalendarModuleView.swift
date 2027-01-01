import SwiftUI

/// 日历模块根视图：三页签（日历 / 日程 / 我的）+ 悬浮页签栏 + 模块专属侧边栏。
struct CalendarModuleView: View {
    @EnvironmentObject private var env: AppEnvironment
    @ObservedObject var runtime: CalendarRuntime

    private let theme = ModuleTheme.calendar

    var body: some View {
        ZStack(alignment: .bottom) {
            ModuleBackground(theme: theme)

            ZStack {
                ModuleTabHost(tab: .calendarMonth) {
                    CalendarMonthView(runtime: runtime)
                }
                ModuleTabHost(tab: .calendarAgenda) {
                    CalendarAgendaView(runtime: runtime)
                }
                ModuleTabHost(tab: .calendarMe) {
                    CalendarMeView(runtime: runtime)
                }
            }

            AuroraTabBar()
                .padding(.horizontal, 20)
                .padding(.bottom, 6)
        }
        .overlay {
            SidebarOverlay(moduleID: .calendar) {
                CalendarSidebarContent(runtime: runtime)
            }
        }
        .environment(\.auroraTheme, theme)
        .tint(theme.accent)
        .onChange(of: runtime.toastMessage) { _, message in
            guard let message else { return }
            env.toast.show(message, symbol: "calendar.badge.checkmark")
            runtime.toastMessage = nil
        }
    }
}
