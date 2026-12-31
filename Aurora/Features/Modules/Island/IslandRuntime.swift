import Combine
import Foundation
import SwiftUI

/// 灵动岛模块 / 组件工坊的备份载荷
struct IslandBackup: Codable {
    var components: [IslandComponent] = []
    var activeComponentID: UUID? = nil
    var liveActivityEnabled: Bool = true
}

/// 灵动岛组件模块运行时。
///
/// 负责管理用户自定义的组件列表、当前生效组件、实时活动同步与本地持久化。
/// 每秒刷新一次时钟供预览使用；所有计时器与实时活动都登记在 `BaseModuleRuntime`，
/// 切换模块时会被立即终止，不残留后台耗电任务。
@MainActor
final class IslandRuntime: BaseModuleRuntime {

    // MARK: - 已发布状态

    /// 全部自定义组件
    @Published var components: [IslandComponent] = [] {
        didSet {
            guard !isRestoring else { return }
            persist()
        }
    }

    /// 当前在灵动岛上生效的组件 ID（nil 表示未生效）
    @Published var activeComponentID: UUID? {
        didSet {
            guard !isRestoring else { return }
            syncLiveActivity()
            persist()
        }
    }

    /// 是否在灵动岛 / 锁屏显示实时活动
    @Published var liveActivityEnabled: Bool = true {
        didSet {
            guard !isRestoring else { return }
            syncLiveActivity()
            persist()
        }
    }

    /// 当前时间（由 1 秒心跳驱动，用于日期 / 时钟 / 倒计时的实时预览）
    @Published private(set) var now: Date = Date()

    /// 本模块独占的灵动岛实时活动控制器
    let islandLive = IslandLiveActivityController()

    // MARK: - 私有状态

    private var isRestoring = true
    private var lastLiveFingerprint = ""
    private var liveTickCounter = 0

    // MARK: - 初始化

    init() {
        super.init(moduleID: .island)
        if let stored = ModuleDataStore.load(IslandBackup.self, module: .island) {
            self.components = stored.components
            self.activeComponentID = stored.activeComponentID
            self.liveActivityEnabled = stored.liveActivityEnabled
        } else {
            // 首次进入时放入示例组件，可自由编辑、复制或删除
            self.components = IslandComponent.templates
            self.activeComponentID = IslandComponent.templates.first?.id
        }
        // 修正可能指向不存在组件的生效 ID，避免状态不一致
        if let active = activeComponentID, !components.contains(where: { $0.id == active }) {
            self.activeComponentID = components.first?.id
        }
        isRestoring = false
    }

    // MARK: - 计算属性

    /// 置顶优先的组件列表（其余保持添加顺序）
    var sortedComponents: [IslandComponent] {
        components.enumerated()
            .sorted { lhs, rhs in
                if lhs.element.isPinned != rhs.element.isPinned { return lhs.element.isPinned }
                return lhs.offset < rhs.offset
            }
            .map { $0.element }
    }

    /// 当前生效的组件
    var activeComponent: IslandComponent? {
        guard let activeComponentID else { return nil }
        return components.first { $0.id == activeComponentID }
    }

    /// 置顶组件数量
    var pinnedCount: Int {
        components.filter { $0.isPinned }.count
    }

    /// 实时活动当前是否真正在运行（受系统权限影响）
    var isLiveActive: Bool { islandLive.isActive }

    // MARK: - 生命周期

    override func configure() {
        // 每秒刷新时钟，驱动预览、时钟与倒计时
        let timer = makeTimer(every: 1.0) { [weak self] in
            self?.tick()
        }
        register(timer: timer)

        // 模块启动时恢复上次生效的组件（若开启了实时活动）
        syncLiveActivity()
    }

    override func teardown() -> Int {
        // 关闭模块时立即结束灵动岛活动
        lastLiveFingerprint = ""
        return islandLive.endImmediately() ? 1 : 0
    }

    // MARK: - 心跳

    private func tick() {
        now = Date()
        liveTickCounter += 1
        // 每 5 秒检查一次文案是否变化，仅在需要时更新实时活动，避免无意义刷新
        guard liveTickCounter % 5 == 0 else { return }
        guard liveActivityEnabled, islandLive.isActive, let comp = activeComponent else { return }
        let fingerprint = comp.liveFingerprint(at: now)
        if fingerprint != lastLiveFingerprint {
            lastLiveFingerprint = fingerprint
            islandLive.update(spec: comp, date: now)
        }
    }

    /// 根据当前生效组件与开关状态同步实时活动
    private func syncLiveActivity() {
        guard !isRestoring else { return }
        if liveActivityEnabled, let comp = activeComponent {
            let date = Date()
            lastLiveFingerprint = comp.liveFingerprint(at: date)
            islandLive.start(spec: comp, date: date)
        } else {
            islandLive.end()
        }
    }

    // MARK: - 组件操作

    /// 新增一个组件（放到列表最前）
    func add(_ component: IslandComponent) {
        var item = component
        item.id = UUID()
        item.createdAt = Date()
        let trimmed = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
        item.name = trimmed.isEmpty ? "未命名组件" : trimmed
        components.insert(item, at: 0)
        Haptics.impact(.light)
    }

    /// 编辑一个已有组件
    func update(_ component: IslandComponent) {
        guard let index = components.firstIndex(where: { $0.id == component.id }) else { return }
        var item = component
        let trimmed = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
        item.name = trimmed.isEmpty ? "未命名组件" : trimmed
        components[index] = item
        // 正在生效时实时刷新灵动岛内容
        if activeComponentID == item.id, liveActivityEnabled {
            let date = Date()
            lastLiveFingerprint = item.liveFingerprint(at: date)
            islandLive.update(spec: item, date: date)
        }
        Haptics.impact(.light)
    }

    /// 删除组件；若删除的是当前生效组件则同时结束灵动岛活动
    func delete(_ component: IslandComponent) {
        if activeComponentID == component.id {
            activeComponentID = nil
        }
        components.removeAll { $0.id == component.id }
        Haptics.impact(.soft)
    }

    /// 置顶 / 取消置顶
    func togglePin(_ component: IslandComponent) {
        guard let index = components.firstIndex(where: { $0.id == component.id }) else { return }
        components[index].isPinned.toggle()
        Haptics.selection()
    }

    /// 复制一个组件（生成新的 ID，名称追加「副本」）
    func duplicate(_ component: IslandComponent) {
        var copy = component
        copy.id = UUID()
        copy.name = component.name + " 副本"
        copy.isPinned = false
        copy.createdAt = Date()
        components.insert(copy, at: 0)
        Haptics.impact(.light)
    }

    /// 设为灵动岛生效组件
    func activate(_ component: IslandComponent) {
        if activeComponentID == component.id {
            // 已在生效中：手动重启一次，确保实时活动处于最新状态
            if liveActivityEnabled {
                let date = Date()
                lastLiveFingerprint = component.liveFingerprint(at: date)
                islandLive.start(spec: component, date: date)
            }
        } else {
            activeComponentID = component.id
        }
        Haptics.notify(.success)
    }

    /// 结束灵动岛生效
    func deactivate() {
        if activeComponentID != nil {
            activeComponentID = nil
        } else {
            islandLive.end()
        }
        Haptics.impact(.soft)
    }

    // MARK: - 持久化与备份

    private func makeBackupPayload() -> IslandBackup {
        IslandBackup(
            components: components,
            activeComponentID: activeComponentID,
            liveActivityEnabled: liveActivityEnabled
        )
    }

    private func persist() {
        guard !isRestoring else { return }
        ModuleDataStore.save(makeBackupPayload(), module: .island)
    }

    /// 生成导出用的备份数据
    func makeBackupData() throws -> Data {
        try DataBackup.encode(module: .island, payload: makeBackupPayload())
    }

    /// 从备份数据恢复（覆盖当前全部组件配置）
    func restoreBackup(_ data: Data) throws {
        let payload = try DataBackup.decode(IslandBackup.self, module: .island, from: data)
        isRestoring = true
        components = payload.components
        let savedActive = payload.activeComponentID
        if let savedActive, payload.components.contains(where: { $0.id == savedActive }) {
            activeComponentID = savedActive
        } else {
            activeComponentID = payload.components.first?.id
        }
        liveActivityEnabled = payload.liveActivityEnabled
        isRestoring = false
        syncLiveActivity()
        persist()
    }
}
