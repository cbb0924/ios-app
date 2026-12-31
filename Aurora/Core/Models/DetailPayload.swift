import Foundation

/// 详情页模板类型：决定 `ModuleDetailView` 渲染哪种内容
enum DetailTemplate: String, Hashable {
    case focusInsight
    case focusTask
    case pulseWorkout
    case pulseHeart
    case vaultCategory
    case vaultAccount
    case aboutModule
    /// 灵动岛图标栏位管理页
    case islandIconLibrary
    /// 更新记录页
    case changelog
}

/// 导航路由值（直接作为 NavigationStack 的 path 元素）
struct DetailPayload: Hashable {
    let id: String
    let title: String
    let subtitle: String
    let template: DetailTemplate
    /// 关联业务对象的标识（任务 UUID / 训练 ID / 分类 / 账户 ID）
    let referenceID: String

    init(
        id: String,
        title: String,
        subtitle: String,
        template: DetailTemplate,
        referenceID: String = ""
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.template = template
        self.referenceID = referenceID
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

    static func pulseWorkout(_ workout: PulseWorkout) -> DetailPayload {
        DetailPayload(
            id: "pulse-workout-\(workout.id)",
            title: workout.name,
            subtitle: workout.detail,
            template: .pulseWorkout,
            referenceID: workout.id
        )
    }

    static func pulseHeart() -> DetailPayload {
        DetailPayload(
            id: "pulse-heart",
            title: "心率详情",
            subtitle: "实时心率曲线与区间分布",
            template: .pulseHeart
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
}
