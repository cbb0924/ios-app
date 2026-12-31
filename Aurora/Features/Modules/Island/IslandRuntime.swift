import Combine
import Foundation
import SwiftUI
import UIKit

/// 灵动岛模块 / 组件工坊的备份载荷
struct IslandBackup: Codable {
    var components: [IslandComponent] = []
    var activeComponentID: UUID? = nil
    var liveActivityEnabled: Bool = true
    /// 灵动岛图标显示尺寸（pt）；可选以兼容旧备份
    var iconSize: Double? = nil
}

/// 灵动岛组件模块运行时。
///
/// 负责管理用户自定义的组件列表、当前生效组件、实时活动同步与本地持久化。
/// 所有计时器与实时活动都登记在 `BaseModuleRuntime`，切换模块时会被立即终止，不残留后台耗电任务。
/// 为控制耗电与卡顿：时钟按秒只驱动界面预览（不发布全局状态），
/// 网速 / 内存每 10 秒采样一次、实时活动每 30 秒同步一次。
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

    /// 灵动岛内图标的显示尺寸（pt），可在「我的 → 灵动岛偏好」中用滑条调节
    @Published var iconSize: Double = Double(IslandIconMetrics.defaultSize) {
        didSet {
            guard !isRestoring else { return }
            refreshLiveActivityIfNeeded()
            persist()
        }
    }

    /// 粗粒度当前时间（每分钟更新一次），供工坊网格等低频界面使用，
    /// 避免每秒发布状态导致整页 SwiftUI 重绘、影响滚动流畅度
    @Published private(set) var minuteNow: Date = Date()

    /// 当前系统实时读数（网速 / 内存）
    @Published private(set) var metrics: IslandSystemMetrics = IslandSystemMetrics()

    /// 用户上传的自定义图标（槽位名 → 完整尺寸 PNG 数据），供 App 内界面展示
    @Published private(set) var customIcons: [String: Data] = [:]

    /// 用户新增的自定义图标记录（「我的 → 图标栏位」维护的图标列表）
    @Published private(set) var customIconRecords: [IslandCustomIconRecord] = []

    /// 本模块独占的灵动岛实时活动控制器
    let islandLive = IslandLiveActivityController()

    // MARK: - 私有状态

    /// 实时活动用的小尺寸图标缩略图（槽位名 → 32px PNG 数据）
    private var customIconThumbnails: [String: Data] = [:]

    /// 网速 / 内存采样器
    private var metricsSampler = IslandMetricsSampler()

    /// 状态恢复 / 初始化过程中不触发持久化与实时活动同步
    private var isRestoring = true

    /// 上一次同步给实时活动的文案指纹
    private var lastLiveFingerprint = ""

    /// 实时活动节拍计数（每秒 +1）
    private var liveTickCounter = 0

    /// 网速 / 内存采样节拍计数（每秒 +1）
    private var metricsTickCounter = 0

    /// 采样间隔（秒）：每 10 秒一次，开销极小、不影响耗电
    private static let metricsSampleInterval = 10

    /// 普通组件的实时活动检查间隔（秒）
    private static let liveCadence = 5

    /// 网速 / 内存组件的实时活动同步间隔（秒）：读数本身每 10 秒才变，30 秒同步一次足够
    private static let metricsLiveCadence = 30

    /// 公历日历（复用，避免重复创建）
    private static let gregorian = Calendar(identifier: .gregorian)

    // MARK: - 初始化

    init() {
        super.init(moduleID: .island)
        if let stored = ModuleDataStore.load(IslandBackup.self, module: .island) {
            self.components = stored.components
            self.activeComponentID = stored.activeComponentID
            self.liveActivityEnabled = stored.liveActivityEnabled
            self.iconSize = stored.iconSize ?? Double(IslandIconMetrics.defaultSize)
        } else {
            // 首次进入时放入示例组件，可自由编辑、复制或删除
            self.components = IslandComponent.templates
            self.activeComponentID = IslandComponent.templates.first?.id
        }
        // 修正可能指向不存在组件的生效 ID，避免状态不一致
        if let active = activeComponentID, !components.contains(where: { $0.id == active }) {
            self.activeComponentID = components.first?.id
        }
        // 读取本地上传的自定义图标与自定义图标记录
        let storedIcons = IslandCustomIconStore.loadAll()
        self.customIcons = storedIcons.full
        self.customIconThumbnails = storedIcons.thumbnails
        // 只保留仍有图片文件的记录，避免出现空白图标
        self.customIconRecords = IslandCustomIconStore.loadRecords().filter { storedIcons.full[$0.id] != nil }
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
        // 每秒心跳：驱动粗粒度时间、系统读数采样与实时活动同步（不发布每秒变化的全局状态）
        let timer = makeTimer(every: 1.0) { [weak self] in
            self?.tick()
        }
        register(timer: timer)

        // 进入模块时先采样一次：内存读数立即可用，网速需要两次采样后得到速率
        metrics = metricsSampler.sample(at: Date())
        // 模块启动时恢复上次生效的组件（若开启了实时活动）
        syncLiveActivity()
    }

    override func teardown() -> Int {
        // 关闭模块时立即结束灵动岛活动，并取消后台刷新任务
        lastLiveFingerprint = ""
        IslandBackgroundRefresh.cancel()
        return islandLive.endImmediately() ? 1 : 0
    }

    // MARK: - 心跳

    private func tick() {
        let date = Date()

        // 1. 粗粒度时间：每分钟发布一次，供工坊网格等低频界面刷新
        if !Self.gregorian.isDate(date, equalTo: minuteNow, toGranularity: .minute) {
            minuteNow = date
        }

        // 2. 网速 / 内存采样：进入模块 2 秒后先取一次速率，之后每 10 秒一次
        metricsTickCounter += 1
        if metricsTickCounter == 2 || metricsTickCounter % Self.metricsSampleInterval == 0 {
            let sampled = metricsSampler.sample(at: date)
            if sampled != metrics {
                metrics = sampled
            }
        }

        // 3. 实时活动同步：仅在内容变化时更新，且按组件类型使用不同节奏
        liveTickCounter += 1
        guard liveActivityEnabled, islandLive.isActive, let comp = activeComponent else { return }
        let cadence = comp.kind.usesSystemMetrics ? Self.metricsLiveCadence : Self.liveCadence
        guard liveTickCounter % cadence == 0 else { return }
        let fingerprint = comp.liveFingerprint(at: date, metrics: metrics)
        guard fingerprint != lastLiveFingerprint else { return }
        lastLiveFingerprint = fingerprint
        islandLive.update(spec: comp, date: date, metrics: metrics, customIcons: liveIconPayload(for: comp), iconSize: iconSize)
    }

    /// 根据当前生效组件与开关状态同步实时活动
    private func syncLiveActivity() {
        guard !isRestoring else { return }
        if liveActivityEnabled, let comp = activeComponent {
            let date = Date()
            lastLiveFingerprint = comp.liveFingerprint(at: date, metrics: metrics)
            islandLive.start(spec: comp, date: date, metrics: metrics, customIcons: liveIconPayload(for: comp), iconSize: iconSize)
            // 网速 / 内存组件登记系统后台刷新任务，退到后台后由系统择机唤醒更新
            if comp.kind.usesSystemMetrics {
                IslandBackgroundRefresh.schedule()
            } else {
                IslandBackgroundRefresh.cancel()
            }
        } else {
            islandLive.end()
            IslandBackgroundRefresh.cancel()
        }
    }

    /// 立即把当前生效组件的最新配置 / 读数 / 图标同步到实时活动（仅在活动进行中时生效）
    private func refreshLiveActivityIfNeeded() {
        guard liveActivityEnabled, let comp = activeComponent else { return }
        let date = Date()
        lastLiveFingerprint = comp.liveFingerprint(at: date, metrics: metrics)
        islandLive.update(spec: comp, date: date, metrics: metrics, customIcons: liveIconPayload(for: comp), iconSize: iconSize)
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
        if activeComponentID == item.id {
            refreshLiveActivityIfNeeded()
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
            refreshLiveActivityIfNeeded()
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

    // MARK: - 自定义图标

    /// 编辑器中可选的完整图标列表：12 个内置默认图标 + 用户新增的自定义图标
    var iconOptions: [IslandIconOption] {
        let customs = customIconRecords.map {
            IslandIconOption(id: $0.id, title: $0.name, symbol: "photo.fill")
        }
        return IslandIconCatalog.options + customs
    }

    /// 用户新增的自定义图标数量
    var customIconCount: Int { customIconRecords.count }

    /// 某个图标被多少个组件使用（主图标与副图标都算）
    func usageCount(forIcon iconID: String) -> Int {
        components.filter { $0.leadingIcon == iconID || $0.trailingIcon == iconID }.count
    }

    /// 某个自定义图标的记录
    func customIconRecord(for id: String) -> IslandCustomIconRecord? {
        customIconRecords.first { $0.id == id }
    }

    /// 新增一个自定义图标（不会改动内置默认图标，独立保存为一个新槽位）
    /// - Returns: 新增成功的记录；保存失败返回 nil
    @discardableResult
    func addCustomIcon(name: String, image: UIImage) -> IslandCustomIconRecord? {
        let slot = IslandCustomIconStore.makeSlotID()
        guard let saved = IslandCustomIconStore.save(slot: slot, image: image) else {
            Haptics.notify(.error)
            return nil
        }
        customIcons[slot] = saved.full
        if let thumbnail = saved.thumbnail {
            customIconThumbnails[slot] = thumbnail
        } else {
            customIconThumbnails[slot] = nil
        }
        let record = IslandCustomIconRecord(id: slot, name: Self.normalizedIconName(name), createdAt: Date())
        customIconRecords.append(record)
        IslandCustomIconStore.saveRecords(customIconRecords)
        Haptics.notify(.success)
        return record
    }

    /// 重命名自定义图标
    func renameCustomIcon(id: String, name: String) {
        guard let index = customIconRecords.firstIndex(where: { $0.id == id }) else { return }
        customIconRecords[index].name = Self.normalizedIconName(name)
        IslandCustomIconStore.saveRecords(customIconRecords)
        Haptics.selection()
    }

    /// 更换自定义图标的图片（保留槽位与名称，所有引用它的组件会同步更新）
    @discardableResult
    func replaceCustomIcon(id: String, image: UIImage) -> Bool {
        guard customIconRecords.contains(where: { $0.id == id }) else { return false }
        guard let saved = IslandCustomIconStore.save(slot: id, image: image) else {
            Haptics.notify(.error)
            return false
        }
        customIcons[id] = saved.full
        customIconThumbnails[id] = saved.thumbnail
        refreshLiveActivityIfNeeded()
        Haptics.notify(.success)
        return true
    }

    /// 删除自定义图标；内置默认图标与正在被组件使用的图标不允许删除
    /// - Returns: 是否真正删除
    @discardableResult
    func deleteCustomIcon(id: String) -> Bool {
        guard !IslandIconCatalog.isDefault(id) else { return false }
        guard customIconRecords.contains(where: { $0.id == id }) else { return false }
        guard usageCount(forIcon: id) == 0 else { return false }
        IslandCustomIconStore.remove(slot: id)
        customIcons[id] = nil
        customIconThumbnails[id] = nil
        customIconRecords.removeAll { $0.id == id }
        IslandCustomIconStore.saveRecords(customIconRecords)
        refreshLiveActivityIfNeeded()
        Haptics.impact(.soft)
        return true
    }

    /// 移除某个默认槽位上遗留的本地上传图片，恢复为内置符号 / 资源目录图片
    func removeCustomIcon(slot: String) {
        IslandCustomIconStore.remove(slot: slot)
        customIcons[slot] = nil
        customIconThumbnails[slot] = nil
        refreshLiveActivityIfNeeded()
        Haptics.impact(.light)
    }

    /// 规范化图标名称：去掉首尾空白，空名称回退为「我的图标」，最长 12 个字
    private static func normalizedIconName(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "我的图标" }
        return String(trimmed.prefix(12))
    }

    /// 实时活动状态携带的自定义图标：只带当前组件用到的槽位，且使用小尺寸缩略图
    private func liveIconPayload(for component: IslandComponent) -> [String: Data] {
        var payload: [String: Data] = [:]
        let slots = component.kind == .icons ? [component.leadingIcon, component.trailingIcon] : [component.leadingIcon]
        for slot in slots where payload[slot] == nil {
            if let data = customIconThumbnails[slot] ?? customIcons[slot] {
                payload[slot] = data
            }
        }
        return payload
    }

    // MARK: - 持久化与备份

    private func makeBackupPayload() -> IslandBackup {
        IslandBackup(
            components: components,
            activeComponentID: activeComponentID,
            liveActivityEnabled: liveActivityEnabled,
            iconSize: iconSize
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
        iconSize = payload.iconSize ?? Double(IslandIconMetrics.defaultSize)
        isRestoring = false
        syncLiveActivity()
        persist()
    }
}
