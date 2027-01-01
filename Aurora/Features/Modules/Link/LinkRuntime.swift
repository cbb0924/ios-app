import Combine
import Foundation
import UIKit

/// 外链模块运行时。
///
/// 负责站点的增删改、置顶与排序、最近打开记录、偏好设置与本地持久化；
/// 网页内容的加载由 `LinkBrowserView` 里的 `WKWebView` 负责，
/// 不占用运行时后台资源。模块关闭时 `BaseModuleRuntime` 会终止心跳计时器与后台落盘监听。
@MainActor
final class LinkRuntime: BaseModuleRuntime {

    // MARK: - 已发布状态

    /// 全部站点（每次修改后自动持久化）
    @Published var links: [ExternalLink] = [] {
        didSet { persist() }
    }

    /// 是否用系统 Safari 打开（默认在 App 内用内置浏览器打开）
    @Published var openInSystemBrowser: Bool = false {
        didSet { persist() }
    }

    /// 首页卡片是否显示站点域名
    @Published var showAddressOnCard: Bool = true {
        didSet { persist() }
    }

    /// 最近一次保存时间
    @Published private(set) var lastSavedAt: Date = Date()

    private var isRestoring = true

    init() {
        super.init(moduleID: .link)
        if let stored = ModuleDataStore.load(LinkBackup.self, module: .link) {
            self.links = stored.links
            self.openInSystemBrowser = stored.openInSystemBrowser
            self.showAddressOnCard = stored.showAddressOnCard
        }
        isRestoring = false
    }

    // MARK: - 生命周期

    override func configure() {
        // 进入后台时立即落盘，避免被系统终止导致最近一次编辑丢失
        let token = NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.persist()
            }
        }
        register(observer: token)
    }

    override func teardown() -> Int {
        // 外链模块没有实时活动，额外资源为 0
        return 0
    }

    // MARK: - 派生数据

    /// 展示顺序：置顶站点在前，其余保持用户排列顺序
    var orderedLinks: [ExternalLink] {
        links.filter { $0.isPinned } + links.filter { !$0.isPinned }
    }

    /// 置顶站点数量
    var pinnedCount: Int {
        links.filter { $0.isPinned }.count
    }

    /// 最近打开过的站点（按打开时间倒序）
    func recentlyOpened(limit: Int = 3) -> [ExternalLink] {
        links
            .filter { $0.lastOpenedAt != nil }
            .sorted { ($0.lastOpenedAt ?? .distantPast) > ($1.lastOpenedAt ?? .distantPast) }
            .prefix(limit)
            .map { $0 }
    }

    /// 目标站点能否在同一置顶分组内上移 / 下移（offset 为 -1 / +1）
    func canMove(_ link: ExternalLink, by offset: Int) -> Bool {
        let ordered = orderedLinks
        guard let index = ordered.firstIndex(where: { $0.id == link.id }) else { return false }
        let target = index + offset
        guard ordered.indices.contains(target) else { return false }
        return ordered[target].isPinned == link.isPinned
    }

    // MARK: - 增删改

    /// 新增站点
    /// - Returns: 成功时返回新建的站点；网址不合法时返回 `nil`
    @discardableResult
    func addLink(
        title: String,
        address: String,
        note: String = "",
        symbol: String = "globe",
        tintHex: UInt32 = 0x0F8C82,
        secondaryHex: UInt32 = 0x4FA8E0,
        isPinned: Bool = false
    ) -> ExternalLink? {
        guard let normalized = ExternalLink.normalizeAddress(address) else { return nil }
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let link = ExternalLink(
            title: trimmedTitle.isEmpty ? ExternalLink.defaultTitle(for: normalized) : trimmedTitle,
            address: normalized,
            note: trimmedNote,
            symbol: symbol,
            tintHex: tintHex,
            secondaryHex: secondaryHex,
            isPinned: isPinned
        )
        links.insert(link, at: 0)
        Haptics.impact(.light)
        return link
    }

    /// 更新已有站点
    func updateLink(_ link: ExternalLink) {
        guard let index = links.firstIndex(where: { $0.id == link.id }) else { return }
        links[index] = link
        Haptics.impact(.light)
    }

    /// 删除站点
    func deleteLink(_ link: ExternalLink) {
        links.removeAll { $0.id == link.id }
        Haptics.impact(.soft)
    }

    /// 切换置顶状态
    func togglePin(_ link: ExternalLink) {
        guard let index = links.firstIndex(where: { $0.id == link.id }) else { return }
        links[index].isPinned.toggle()
        Haptics.selection()
    }

    /// 调整站点顺序（offset 为 -1 上移、+1 下移），只在同一置顶分组内移动
    func moveLink(_ link: ExternalLink, by offset: Int) {
        var ordered = orderedLinks
        guard let index = ordered.firstIndex(where: { $0.id == link.id }) else { return }
        let target = index + offset
        guard ordered.indices.contains(target), ordered[target].isPinned == link.isPinned else { return }
        ordered.swapAt(index, target)
        links = ordered
        Haptics.selection()
    }

    /// 记录一次打开时间（用于「最近打开」排序）
    func recordOpen(_ link: ExternalLink) {
        guard let index = links.firstIndex(where: { $0.id == link.id }) else { return }
        links[index].lastOpenedAt = Date()
    }

    // MARK: - 持久化与备份

    private func makeBackupPayload() -> LinkBackup {
        LinkBackup(
            links: links,
            openInSystemBrowser: openInSystemBrowser,
            showAddressOnCard: showAddressOnCard
        )
    }

    private func persist() {
        guard !isRestoring else { return }
        ModuleDataStore.save(makeBackupPayload(), module: .link)
        lastSavedAt = Date()
    }

    /// 生成导出用的备份数据
    func makeBackupData() throws -> Data {
        try DataBackup.encode(module: .link, payload: makeBackupPayload())
    }

    /// 从备份数据恢复（覆盖当前全部外链数据）
    func restoreBackup(_ data: Data) throws {
        let payload = try DataBackup.decode(LinkBackup.self, module: .link, from: data)
        isRestoring = true
        links = payload.links
        openInSystemBrowser = payload.openInSystemBrowser
        showAddressOnCard = payload.showAddressOnCard
        isRestoring = false
        persist()
    }

    // MARK: - 时间文案

    /// 最近打开时间的友好显示，例如「今天 14:20」「昨天 09:15」「12-30 20:10」
    func openedText(_ date: Date?) -> String {
        guard let date else { return "尚未打开" }
        let calendar = Calendar.current
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        if calendar.isDateInToday(date) {
            formatter.dateFormat = "'今天' HH:mm"
        } else if calendar.isDateInYesterday(date) {
            formatter.dateFormat = "'昨天' HH:mm"
        } else {
            formatter.dateFormat = "MM-dd HH:mm"
        }
        return formatter.string(from: date)
    }
}
