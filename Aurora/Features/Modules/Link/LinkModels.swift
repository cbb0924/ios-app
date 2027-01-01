import Foundation

// MARK: - 外链站点模型

/// 一条外链站点：配置页维护，首页以卡片形式展示，点击后在内置移动浏览器打开。
///
/// 所有字段都会随 `ModuleDataStore` 实时保存到本机，并支持 JSON 导出 / 导入备份。
struct ExternalLink: Identifiable, Hashable, Codable {
    /// 唯一标识
    let id: UUID
    /// 站点名称（留空时用域名代替）
    var title: String
    /// 规范化后的完整网址（一定带 http / https 协议头）
    var address: String
    /// 备注（可选，显示在卡片与配置列表里）
    var note: String
    /// 卡片图标（SF Symbol）
    var symbol: String
    /// 卡片主色（十六进制）
    var tintHex: UInt32
    /// 卡片辅助色（十六进制）
    var secondaryHex: UInt32
    /// 是否置顶到首页最前
    var isPinned: Bool
    /// 打开网页时是否显示浏览器页眉（导航栏：返回按钮 + 页面标题 + 后退 / 前进 / 刷新按钮一行）
    var showsHeader: Bool
    /// 创建时间
    var createdAt: Date
    /// 最近一次打开时间（用于「最近打开」排序）
    var lastOpenedAt: Date?

    init(
        id: UUID = UUID(),
        title: String,
        address: String,
        note: String = "",
        symbol: String = "globe",
        tintHex: UInt32 = 0x0F8C82,
        secondaryHex: UInt32 = 0x4FA8E0,
        isPinned: Bool = false,
        showsHeader: Bool = true,
        createdAt: Date = Date(),
        lastOpenedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.address = address
        self.note = note
        self.symbol = symbol
        self.tintHex = tintHex
        self.secondaryHex = secondaryHex
        self.isPinned = isPinned
        self.showsHeader = showsHeader
        self.createdAt = createdAt
        self.lastOpenedAt = lastOpenedAt
    }

    /// 解码时对新增字段做兼容处理：旧数据没有 `showsHeader` 时按默认「显示页眉」处理，
    /// 避免升级后旧站点全部解码失败。
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        address = try container.decode(String.self, forKey: .address)
        note = try container.decodeIfPresent(String.self, forKey: .note) ?? ""
        symbol = try container.decodeIfPresent(String.self, forKey: .symbol) ?? "globe"
        tintHex = try container.decodeIfPresent(UInt32.self, forKey: .tintHex) ?? 0x0F8C82
        secondaryHex = try container.decodeIfPresent(UInt32.self, forKey: .secondaryHex) ?? 0x4FA8E0
        isPinned = try container.decodeIfPresent(Bool.self, forKey: .isPinned) ?? false
        showsHeader = try container.decodeIfPresent(Bool.self, forKey: .showsHeader) ?? true
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        lastOpenedAt = try container.decodeIfPresent(Date.self, forKey: .lastOpenedAt)
    }

    /// 可打开的 URL
    var url: URL? { URL(string: address) }

    /// 卡片上展示的站点域名（去掉协议与路径）
    var hostText: String {
        if let host = url?.host, !host.isEmpty { return host }
        return address
    }

    // MARK: - 网址规范化

    /// 规范化用户输入的网址：补全协议头并校验合法性。
    ///
    /// 支持 `zhihu.com`、`www.bilibili.com/video`、`https://example.com/path`、`http://...` 等写法；
    /// 返回 `nil` 表示地址不合法（空、含空格、没有合法域名或协议不是 http/https）。
    static func normalizeAddress(_ raw: String) -> String? {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !text.contains(" ") else { return nil }
        let lowercased = text.lowercased()
        if !lowercased.hasPrefix("http://") && !lowercased.hasPrefix("https://") {
            text = "https://" + text
        }
        guard var components = URLComponents(string: text),
              let scheme = components.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = components.host,
              host.contains("."),
              !host.hasPrefix("."),
              !host.hasSuffix(".")
        else {
            return nil
        }
        components.scheme = scheme
        return components.string
    }

    /// 由网址生成默认站点名称：取域名并去掉 `www.` 前缀
    static func defaultTitle(for address: String) -> String {
        guard let host = URL(string: address)?.host, !host.isEmpty else { return "未命名站点" }
        let trimmed = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
        return trimmed.isEmpty ? "未命名站点" : trimmed
    }
}

// MARK: - 图标与配色预设

/// 外链卡片的图标与配色候选
enum LinkPresets {
    /// 可选图标（均为系统内置 SF Symbols）
    static let symbols: [String] = [
        "globe",
        "safari.fill",
        "newspaper.fill",
        "book.fill",
        "graduationcap.fill",
        "cart.fill",
        "bag.fill",
        "fork.knife",
        "play.rectangle.fill",
        "music.note",
        "gamecontroller.fill",
        "bubble.left.and.bubble.right.fill",
        "envelope.fill",
        "briefcase.fill",
        "map.fill",
        "house.fill",
        "heart.fill",
        "star.fill",
        "cloud.fill",
        "photo.fill",
        "clock.fill",
        "wrench.and.screwdriver.fill"
    ]

    /// 可选渐变配色（主色, 辅助色）
    static let palettes: [(primary: UInt32, secondary: UInt32)] = [
        (0x0F8C82, 0x4FA8E0),
        (0x2F6FED, 0x5BA8FF),
        (0x7B4DFF, 0xB37BFF),
        (0xE0567A, 0xFF9A8B),
        (0xE0832A, 0xF7B955),
        (0x1E9E6A, 0x7BD9A5),
        (0xB0468C, 0xE07BC0),
        (0x475569, 0x94A3B8)
    ]
}

// MARK: - 备份载荷

/// 外链模块备份载荷
///
/// 所有外链统一在 App 内置浏览器中打开，因此不再保存「用系统浏览器打开」的开关。
struct LinkBackup: Codable {
    var links: [ExternalLink] = []
    var showAddressOnCard: Bool = true
}

// MARK: - 快捷通知

extension Notification.Name {
    /// 侧边栏「添加外链」：通知配置页弹出新建弹层
    static let linkQuickAdd = Notification.Name("aurora.link.quickAdd")
}
