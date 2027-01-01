import SwiftUI

/// 日历模块专属的侧边栏内容
struct CalendarSidebarContent: View {
    @EnvironmentObject private var router: ModuleRouter
    @EnvironmentObject private var sidebar: SidebarController
    @ObservedObject var runtime: CalendarRuntime

    var body: some View {
        let info = ChineseCalendarInfo.info(for: runtime.today)
        let holiday = ChinaHolidayCalendar.info(for: runtime.today)

        SidebarSection("今天") {
            SidebarInfoRow(
                symbol: "calendar",
                title: "日期",
                value: "\(CalendarDate.monthDayText(runtime.today)) \(CalendarDate.weekdayText(runtime.today))"
            )
            SidebarInfoRow(symbol: "moon.stars.fill", title: "农历", value: info.lunarText)
            if let badge = info.badgeText {
                SidebarInfoRow(symbol: "sparkles", title: "节气 / 节日", value: badge)
            }
            if let holiday {
                SidebarInfoRow(
                    symbol: holiday.isHoliday ? "sun.max.fill" : "briefcase.fill",
                    title: holiday.isHoliday ? "节假日" : "调休补班",
                    value: "\(holiday.badgeText) · \(holiday.detailText)"
                )
            }
            SidebarInfoRow(
                symbol: "calendar.day.timeline.left",
                title: "今日日程",
                value: "\(runtime.occurrences(on: runtime.today).count) 项"
            )
        }

        SidebarSection("快捷操作") {
            SidebarActionRow(
                symbol: "plus.circle.fill",
                title: "新建日程",
                subtitle: "快速添加日程并设置提醒",
                action: {
                    sidebar.close()
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                        router.selectedTab = .calendarMonth
                    }
                    NotificationCenter.default.post(name: .calendarQuickAdd, object: nil)
                }
            )
            SidebarActionRow(
                symbol: "scope",
                title: "回到今天",
                subtitle: "月视图快速定位到今天",
                action: {
                    sidebar.close()
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                        router.selectedTab = .calendarMonth
                    }
                    NotificationCenter.default.post(name: .calendarJumpToToday, object: nil)
                }
            )
            SidebarActionRow(
                symbol: "calendar.day.timeline.left",
                title: "今日详情",
                subtitle: "查看今天的完整日程与农历",
                action: {
                    sidebar.close()
                    router.push(.calendarDay(runtime.today))
                }
            )
            SidebarActionRow(
                symbol: "list.bullet.rectangle.fill",
                title: "全部日程",
                subtitle: "未来 30 天共 \(runtime.upcomingOccurrences(days: 30).count) 项安排",
                action: {
                    sidebar.close()
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                        router.selectedTab = .calendarAgenda
                    }
                }
            )
        }

        SidebarSection("即将到来") {
            let upcoming = Array(runtime.upcomingOccurrences(days: 30).prefix(3))
            if upcoming.isEmpty {
                SidebarInfoRow(symbol: "bell.slash.fill", title: "未来 30 天", value: "暂无日程")
            } else {
                ForEach(upcoming) { occurrence in
                    SidebarInfoRow(
                        symbol: occurrence.event.category.symbol,
                        title: "\(CalendarDate.monthDayText(occurrence.start)) \(occurrence.event.isAllDay ? "全天" : CalendarDate.timeText(occurrence.start))",
                        value: occurrence.event.title
                    )
                }
            }
        }

        SidebarSection("日历设置") {
            SidebarToggleRow(
                symbol: "calendar",
                title: "每周从周一开始",
                subtitle: "关闭后月历从周日开始排列",
                isOn: $runtime.weekStartsOnMonday
            )
            SidebarToggleRow(
                symbol: "moon.stars.fill",
                title: "显示农历与节气",
                subtitle: "在月历格子中显示农历、节日与节气",
                isOn: $runtime.showLunar
            )
            SidebarToggleRow(
                symbol: "bell.badge.fill",
                title: "日程提醒",
                subtitle: "关闭后取消全部日程的本地通知提醒",
                isOn: $runtime.remindersEnabled
            )
        }

        SidebarSection("运行状态") {
            SidebarInfoRow(symbol: "cpu", title: "活跃后台资源", value: "\(runtime.activeResourceCount) 项")
            SidebarInfoRow(symbol: "clock", title: "模块运行时长", value: runtime.uptimeText)
            SidebarInfoRow(symbol: "calendar", title: "日程总数", value: "\(runtime.events.count) 条")
            SidebarInfoRow(symbol: "bell.fill", title: "已预约提醒", value: "\(runtime.scheduledReminderCount) 条")
        }
    }
}
