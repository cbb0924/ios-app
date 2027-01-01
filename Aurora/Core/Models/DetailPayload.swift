import Foundation

/// 详情页模板类型：决定 `ModuleDetailView` 渲染哪种内容
enum DetailTemplate: String, Hashable {
    case focusInsight
    case focusTask
    case calendarDay
    case calendarEvent
    case vaultCategory
    case vaultAccount
    case aboutModule
    /// 灵动岛图标栏位管理页
    case islandIconLibrary
    /// 外链内置浏览器页
    case linkWeb
    /// 更新记录页
    case changelog
}

/// 导航路由值（直接作为 NavigationStack 的 path 元素）
struct DetailPayload: Hashable {
    let id: String
    let title: String
    let subtitle: String
    let template: DetailTemplate
    /// 关联业务对象的标识（任务 UUID / 日历日期键或日程 ID / 分类 / 账户 ID）
    let referenceID: String
    /// 目标页面是否显示顶部页眉（目前仅外链浏览器页使用：站点关闭页眉时隐藏导航栏）
    let showsHeader: Bool

    init(
        id: String,
        title: String,
        subtitle: String,
        template: DetailTemplate,
        referenceID: String = "",
        showsHeader: Bool = true
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.template = template
        self.referenceID = referenceID
        self.showsHeader = showsHeader
    }
}

// MARK: - 常用页面工厂

extension DetailPayload {
    static func focusInsight() -> DetailPayload {
        DetailPayload(
            id: "focus-insight",
            title: "专注洞察",
            subtitle: "最近 7 天的专注趋势与建议",
            template: .focusInsight
        )
    }

    static func focusTask(_ task: FocusTask) -> DetailPayload {
        DetailPayload(
            id: "focus-task-\(task.id.uuidString)",
            title: "任务详情",
            subtitle: task.title,
            template: .focusTask,
            referenceID: task.id.uuidString
        )
    }

    /// 日历某一天的日程详情页
    static func calendarDay(_ date: Date) -> DetailPayload {
        let info = ChineseCalendarInfo.info(for: date)
        return DetailPayload(
            id: "calendar-day-\(CalendarDate.key(date))",
            title: "\(CalendarDate.monthDayText(date)) 日程",
            subtitle: "\(CalendarDate.weekdayText(date)) · 农历\(info.lunarText)",
            template: .calendarDay,
            referenceID: CalendarDate.key(date)
        )
    }

    /// 单条日程详情页
    static func calendarEvent(_ event: CalendarEvent) -> DetailPayload {
        DetailPayload(
            id: "calendar-event-\(event.id.uuidString)",
            title: "日程详情",
            subtitle: event.title,
            template: .calendarEvent,
            referenceID: event.id.uuidString
        )
    }

    static func vaultCategory(_ category: VaultCategory) -> DetailPayload {
        DetailPayload(
            id: "vault-category-\(category.rawValue)",
            title: "\(category.title)支出",
            subtitle: "查看该分类下的全部记录",
            template: .vaultCategory,
            referenceID: category.rawValue
        )
    }

    static func vaultAccount(_ account: VaultAccount) -> DetailPayload {
        DetailPayload(
            id: "vault-account-\(account.id)",
            title: account.name,
            subtitle: account.subtitle,
            template: .vaultAccount,
            referenceID: account.id
        )
    }

    static func about(_ module: ModuleID) -> DetailPayload {
        DetailPayload(
            id: "about-\(module.rawValue)",
            title: "关于 \(module.displayName)",
            subtitle: "\(module.englishName) · \(module.tagline)",
            template: .aboutModule
        )
    }

    /// 更新记录页（各模块「我的 → 更新记录」进入）
    static func changelog() -> DetailPayload {
        DetailPayload(
            id: "changelog",
            title: "更新记录",
            subtitle: "小笼包的每一次更新改动都会记录在这里，点击条目可展开或收起详细说明。",
            template: .changelog
        )
    }

    /// 灵动岛图标栏位管理页（「我的 → 图标栏位」进入）
    static func islandIconLibrary() -> DetailPayload {
        DetailPayload(
            id: "island-icon-library",
            title: "图标栏位",
            subtitle: "管理灵动岛的内置默认图标与自定义图标：默认图标不可删除，被组件使用的图标也无法删除。",
            template: .islandIconLibrary
        )
    }

    /// 外链内置浏览器页（点击首页外链卡片进入，`referenceID` 存放要打开的网址，
    /// `showsHeader` 跟随站点设置决定是否显示顶部页眉）
    static func linkWeb(_ link: ExternalLink) -> DetailPayload {
        DetailPayload(
            id: "link-web-\(UUID().uuidString)",
            title: link.title,
            subtitle: link.address,
            template: .linkWeb,
            referenceID: link.address,
            showsHeader: link.showsHeader
        )
    }
}
